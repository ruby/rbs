# frozen_string_literal: true

module RBS
  module Test
    class Tester
      attr_reader :env
      attr_reader :targets
      attr_reader :instance_testers
      attr_reader :singleton_testers

      def initialize(env:)
        @env = env
        @targets = []
        @instance_testers = {}
        @singleton_testers = {}
      end

      def factory
        @factory ||= Factory.new
      end

      def builder
        @builder ||= DefinitionBuilder.new(env: env)
      end

      def skip_method?(type_name, method)
        if method.implemented_in == type_name
          if method.annotations.any? {|a| a.string == "rbs:test:skip" }
            :skip
          else
            false
          end
        else
          if method.annotations.any? {|a| a.string == "rbs:test:target" }
            false
          else
            :implemented_in
          end
        end
      end

      def install!(klass, sample_size:, unchecked_classes:)
        RBS.logger.info { "Installing runtime type checker in #{klass}..." }

        type_name = factory.type_name(klass.name).absolute!

        builder.build_instance(type_name).tap do |definition|
          instance_key = new_key(type_name, "InstanceChecker")
          tester, set = instance_testers[klass] ||= [
            MethodCallTester.new(klass, builder, definition, kind: :instance, sample_size: sample_size, unchecked_classes: unchecked_classes),
            Set[]
          ]
          Observer.register(instance_key, tester)

          definition.methods.each do |name, method|
            if reason = skip_method?(type_name, method)
              unless reason == :implemented_in
                RBS.logger.info { "Skipping ##{name} because of `#{reason}`..." }
              end
            else
              if Hook.unhookable_instance_method?(klass, name)
                RBS.logger.info { "Skipping ##{name} because `rbs test` calls it to run hooks..." }
              elsif !set.include?(name) && (
                  name == :initialize ||
                  klass.instance_methods(false).include?(name) ||
                  klass.private_instance_methods(false).include?(name))
                RBS.logger.info { "Setting up method hook in ##{name}..." }
                Hook.hook_instance_method klass, name, key: instance_key
                set << name
              end
            end
          end
        end

        builder.build_singleton(type_name).tap do |definition|
          singleton_key = new_key(type_name, "SingletonChecker")
          tester, set = singleton_testers[klass] ||= [
            MethodCallTester.new(klass.singleton_class, builder, definition, kind: :singleton, sample_size: sample_size, unchecked_classes: unchecked_classes),
            Set[]
          ]
          Observer.register(singleton_key, tester)

          definition.methods.each do |name, method|
            if reason = skip_method?(type_name, method)
              unless reason == :implemented_in
                RBS.logger.info { "Skipping .#{name} because of `#{reason}`..." }
              end
            else
              if klass.methods(false).include?(name) && !set.include?(name)
                RBS.logger.info { "Setting up method hook in .#{name}..." }
                Hook.hook_singleton_method klass, name, key: singleton_key
                set << name
              end
            end
          end
        end

        targets << klass
      end

      def new_key(type_name, prefix)
        "#{prefix}__#{type_name}__#{SecureRandom.hex(10)}"
      end

      class TypeError < Exception
        attr_reader :errors

        def initialize(errors)
          @errors = errors

          super "TypeError: #{errors.map {|e| Errors.to_string(e) }.join(", ")}"
        end
      end

      class MethodCallTester
        attr_reader :self_class
        attr_reader :definition
        attr_reader :builder
        attr_reader :kind
        attr_reader :sample_size
        attr_reader :unchecked_classes

        def initialize(self_class, builder, definition, kind:, sample_size:, unchecked_classes:)
          @self_class = self_class
          @definition = definition
          @builder = builder
          @kind = kind
          @sample_size = sample_size
          @unchecked_classes = unchecked_classes
        end

        def env
          builder.env
        end

        def receiver_context(receiver)
          case kind
          when :instance
            if extended_call?(receiver)
              TypeCheck::SingletonContext.of(receiver)
            else
              TypeCheck::InstanceContext.of(receiver)
            end
          when :singleton
            TypeCheck::SingletonContext.of(receiver)
          else
            raise
          end
        end

        def extended_call?(receiver)
          Test.call(receiver, IS_AP, Module) && !(Test.call(receiver, CLASS) <= self_class)
        end

        # Returns the method definition for the call, and the module that declares it.
        #
        # The hook is installed in `self_class`, but the call may be made through a subclass
        # that declares another type of the method, like `File.open` running `IO.open`.
        # It uses the definition of the receiver's class, or the nearest ancestor that has a signature.
        #
        # If an ancestor between the receiver's class and `self_class` implements the method,
        # the call comes from `super` in the implementation, and the definitions above it are used.
        #
        def method_definition(receiver, method_name)
          default = [definition.methods[method_name], self_class]

          singleton = kind == :singleton || extended_call?(receiver)
          start = singleton ? Test.call(receiver, SINGLETON_CLASS) : Test.call(receiver, CLASS)
          ancestors = start.ancestors
          index = ancestors.index(self_class) or return default
          candidates = ancestors.take(index)

          if implementor = candidates.rindex {|mod| MODULE_METHOD_DEFINED.bind_call(mod, method_name, false) || MODULE_PRIVATE_METHOD_DEFINED.bind_call(mod, method_name, false) }
            candidates = candidates.drop(implementor + 1)
          end

          candidates.each do |mod|
            next unless mod.is_a?(Class)
            type_name = signature_type_name(singleton ? mod.attached_object : mod) or next

            definition = singleton ? builder.build_singleton(type_name) : builder.build_instance(type_name)
            if method = definition.methods[method_name]
              # The module that declares the method is the subject of the errors
              if implemented_in = method.implemented_in
                owner = ancestors.find {|ancestor| signature_type_name(ancestor.singleton_class? ? ancestor.attached_object : ancestor) == implemented_in }
              end
              return [method, owner || self_class]
            end
          end

          default
        end

        # Returns the type name of `mod` if it has a signature
        def signature_type_name(mod)
          @signature_type_names ||= {}.compare_by_identity

          @signature_type_names.fetch(mod) do
            @signature_type_names[mod] =
              begin
                if mod.is_a?(Module) && (name = MODULE_NAME.bind_call(mod))
                  type_name = TypeName.parse("::#{name}")
                  type_name if env.module_name?(type_name)
                end
              rescue
                nil
              end
          end
        end

        def check(receiver, owner = self_class)
          TypeCheck.new(
            context: receiver_context(receiver),
            owner: owner,
            builder: builder,
            sample_size: sample_size,
            unchecked_classes: unchecked_classes,
            # The values are the program's, which uses them after the check
            iterate_enumerators: false
          )
        end

        def format_method_name(name)
          case kind
          when :instance
            "##{name}"
          when :singleton
            ".#{name}"
          end
        end

        def call(receiver, trace)
          method_name = trace.method_name
          method, owner = method_definition(receiver, method_name)
          if method&.annotations&.any? {|a| a.string == "rbs:test:skip" }
            RBS.logger.debug { "Skipping `#{owner}#{format_method_name(method_name)}` because of `rbs:test:skip`" }
          elsif method
            RBS.logger.debug { "Type checking `#{owner}#{format_method_name(method_name)}`..."}
            errors = check(receiver, owner).overloaded_call(method, method_name, trace, errors: [])

            if errors.empty?
              RBS.logger.debug { "No type error detected 👏" }
            else
              RBS.logger.debug { "Detected type error 🚨" }
              raise TypeError.new(errors)
            end
          else
            RBS.logger.error { "Type checking `#{self_class}#{method_name}` call but no method found in definition" }
          end
        end
      end
    end
  end
end
