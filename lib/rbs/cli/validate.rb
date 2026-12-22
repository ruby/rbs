# frozen_string_literal: true

module RBS
  class CLI
    class Validate
      class Errors
        def initialize(limit:)
          @limit = limit
          @errors = []
        end

        def add(error)
          @errors << error
          finish if @limit == 1
        end

        def try(&block)
          catch(:finish) do |tag|
            @tag = tag
            yield
            finish()
          end
        end

        def finish
          unless @errors.empty?
            @errors.each do |error|
              RBS.logger.error(build_message(error))
            end
            throw @tag, 1
          end

          0
        end

        private

        def build_message(error)
          highlight = RBS.logger_output ? RBS.logger_output.tty? : true
          error.detailed_message(highlight: highlight)
        end
      end

      def initialize(args:, options:)
        loader = options.loader()
        @env = Environment.from_loader(loader).resolve_type_names
        @builder = DefinitionBuilder.new(env: @env)
        @validator = Validator.new(env: @env)
        limit = nil #: Integer?
        OptionParser.new do |opts|
          opts.banner = <<EOU
Usage: rbs validate

Validate RBS files. It ensures the type names in RBS files are present and the type applications have correct arity.

Inline RBS declarations in Ruby files given by `--inline` are validated too.
Ruby syntax errors and Ruby code that cannot be imported as inline declarations are reported as warnings.

Examples:

  $ rbs validate
  $ rbs --inline lib validate
EOU

          opts.on("--silent", "This option has been deprecated and does nothing.") do
            RBS.print_warning { "`--silent` option is deprecated because it's silent by default. You can use --log-level option of rbs command to display more information." }
          end
          opts.on("--[no-]exit-error-on-syntax-error", "exit(1) if syntax error is detected") {|bool|
            RBS.print_warning { "`--exit-error-on-syntax-error` option is deprecated because it's validated during parsing.." }
          }
          opts.on("--fail-fast", "Exit immediately as soon as a validation error is found.") do |arg|
            limit = 1
          end
        end.parse!(args)

        @errors = Errors.new(limit: limit)
      end

      def run
        report_inline_diagnostics

        @errors.try do
          validate_class_module_definition
          validate_class_module_alias_definition
          validate_interface
          validate_constant
          validate_global
          validate_type_alias
        end
      end

      private

      def report_inline_diagnostics
        @env.each_ruby_source do |source|
          source.prism_result.errors.each do |error|
            location = error.location
            RBS.logger.warn "#{source.buffer.name}:#{location.start_line}:#{location.start_column}: Ruby syntax error: #{error.message}"
          end

          source.diagnostics.each do |diagnostic|
            RBS.logger.warn "#{diagnostic.location}: #{diagnostic.message} (#{diagnostic.class.name})"
          end
        end
      end

      def validate_class_module_definition
        @env.class_decls.each do |name, entry|
          RBS.logger.info "Validating class/module definition: `#{name}`..."
          @builder.build_instance(name).each_type do |type|
            @validator.validate_type type, context: nil
          rescue BaseError => error
            @errors.add(error)
          end
          @builder.build_singleton(name).each_type do |type|
            @validator.validate_type type, context: nil
          rescue BaseError => error
            @errors.add(error)
          end

          case entry
          when Environment::ClassEntry
            entry.each_decl do |decl|
              if super_class = decl.super_class
                super_class.args.each do |arg|
                  @validator.validate_type(arg, context: nil)
                end
              end
            end
          when Environment::ModuleEntry
            entry.each_decl do |decl|
              decl.self_types.each do |self_type|
                # Singleton self types don't have type arguments
                next unless self_type.is_a?(AST::Declarations::Module::Self)

                self_type.args.each do |arg|
                  @validator.validate_type(arg, context: nil)
                end

                self_params =
                  if self_type.name.class?
                    @env.module_entry(self_type.name, normalized: true)&.type_params
                  else
                    @env.interface_decls[self_type.name]&.decl&.type_params
                  end

                if self_params
                  InvalidTypeApplicationError.check!(type_name: self_type.name, params: self_params, args: self_type.args, location: self_type.location)
                end
              end
            end
          end

          d = entry.primary_decl

          @validator.validate_type_params(
            d.type_params,
            type_name: name,
            location: d.is_a?(AST::Declarations::Base) ? d.location&.aref(:type_params) : nil
          )

          d.type_params.each do |param|
            if ub = param.upper_bound_type
              @validator.validate_type(ub, context: nil)
            end

            if lb = param.lower_bound_type
              @validator.validate_type(lb, context: nil)
            end

            if dt = param.default_type
              @validator.validate_type(dt, context: nil)
            end
          end

          TypeParamDefaultReferenceError.check!(d.type_params)

          entry.each_decl do |decl|
            case decl
            when AST::Declarations::Base
              decl.each_member do |member|
                case member
                when AST::Members::MethodDefinition
                  @validator.validate_method_definition(member, type_name: name)
                when AST::Members::Mixin
                  InvalidTypeApplicationError.check!(type_name: member.name, params: mixin_type_params(member.name), args: member.args, location: member.location)
                when AST::Members::Var
                  @validator.validate_variable(member)
                end
              end
            when AST::Ruby::Declarations::Base
              decl.members.each do |member|
                case member
                when AST::Ruby::Members::DefMember
                  @validator.validate_method_definition(member, type_name: name)
                when AST::Ruby::Members::MixinMember
                  InvalidTypeApplicationError.check!(type_name: member.module_name, params: mixin_type_params(member.module_name), args: member.type_args, location: member.location)
                when AST::Ruby::Declarations::SingletonClassDecl
                  member.members.each do |singleton_member|
                    case singleton_member
                    when AST::Ruby::Members::DefMember
                      @validator.validate_method_definition(singleton_member, type_name: name)
                    end
                  end
                end
              end
            else
              raise "Unknown declaration: #{decl.class}"
            end
          end
        rescue BaseError => error
          @errors.add(error)
        end
      end

      def mixin_type_params(name)
        if name.class?
          module_decl = @env.module_entry(name, normalized: true) or raise
          module_decl.type_params
        else
          interface_decl = @env.interface_decls.fetch(name)
          interface_decl.decl.type_params
        end
      end

      def validate_class_module_alias_definition
        @env.class_alias_decls.each do |name, entry|
          RBS.logger.info "Validating class/module alias definition: `#{name}`..."
          @validator.validate_class_alias(entry: entry)
        rescue BaseError => error
          @errors.add error
        end
      end

      def validate_interface
        @env.interface_decls.each do |name, decl|
          RBS.logger.info "Validating interface: `#{name}`..."
          @builder.build_interface(name).each_type do |type|
            @validator.validate_type type, context: nil
          end

          @validator.validate_type_params(
            decl.decl.type_params,
            type_name: name,
            location: decl.decl.location&.aref(:type_params)
          )

          decl.decl.type_params.each do |param|
            if ub = param.upper_bound_type
              @validator.validate_type(ub, context: nil)
            end

            if lb = param.lower_bound_type
              @validator.validate_type(lb, context: nil)
            end

            if dt = param.default_type
              @validator.validate_type(dt, context: nil)
            end
          end

          TypeParamDefaultReferenceError.check!(decl.decl.type_params)

          decl.decl.members.each do |member|
            case member
            when AST::Members::MethodDefinition
              @validator.validate_method_definition(member, type_name: name)
            end
          end
        rescue BaseError => error
          @errors.add(error)
        end
      end

      def validate_constant
        @env.constant_decls.each do |name, const|
          RBS.logger.info "Validating constant: `#{name}`..."
          @validator.validate_type const.decl.type, context: const.context
          @builder.ensure_namespace!(name.namespace, location: const.decl.location)
        rescue BaseError => error
          @errors.add(error)
        end
      end

      def validate_global
        @env.global_decls.each do |name, global|
          RBS.logger.info "Validating global: `#{name}`..."
          @validator.validate_type global.decl.type, context: nil
        rescue BaseError => error
          @errors.add(error)
        end
      end

      def validate_type_alias
        @env.type_alias_decls.each do |name, decl|
          RBS.logger.info "Validating alias: `#{name}`..."
          @builder.expand_alias1(name).tap do |type|
            @validator.validate_type type, context: nil
          end

          @validator.validate_type_alias(entry: decl)

          @validator.validate_type_params(
            decl.decl.type_params,
            type_name: name,
            location: decl.decl.location&.aref(:type_params)
          )

          decl.decl.type_params.each do |param|
            if ub = param.upper_bound_type
              @validator.validate_type(ub, context: nil)
            end

            if lb = param.lower_bound_type
              @validator.validate_type(lb, context: nil)
            end

            if dt = param.default_type
              @validator.validate_type(dt, context: nil)
            end
          end

          TypeParamDefaultReferenceError.check!(decl.decl.type_params)
        rescue BaseError => error
          @errors.add(error)
        end
      end
    end
  end
end
