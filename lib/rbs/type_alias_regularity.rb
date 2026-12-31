# frozen_string_literal: true

module RBS
  class TypeAliasRegularity
    class Diagnostic
      attr_reader :type_name, :nonregular_type

      def initialize(type_name:, nonregular_type:)
        @type_name = type_name
        @nonregular_type = nonregular_type
      end
    end

    ParameterFlow = _ = Struct.new(:from, :type_name, :to, :wrapped, :type, keyword_init: true)

    attr_reader :env, :builder, :diagnostics

    def initialize(env:)
      @env = env
      @builder = DefinitionBuilder.new(env: env)
      @diagnostics = {}
      @parameter_flows = {}
    end

    def validate
      diagnostics.clear
      @parameter_flows = {}

      env.type_alias_decls.each do |name, entry|
        entry.decl.type_params.each do |param|
          if type = find_nonregular_type(name, param.name)
            diagnostics[name] = Diagnostic.new(type_name: type.name, nonregular_type: type)
            break
          end
        end
      end
    end

    # Follows where the type parameter goes, starting from every parameter of every type alias.
    # Starting from one of the mutually recursive type aliases is not enough, because the result depends on which one it is.
    #
    def find_nonregular_type(alias_name, param_name)
      start = build_alias_type(alias_name) or return

      visited = Set[] #: Set[[TypeName, Symbol, bool]]
      queue = [[alias_name, param_name, false, start]] #: Array[[TypeName, Symbol, bool, Types::Alias]]

      while item = queue.shift
        name, param, wrapped, type = item
        subst = Substitution.build(env.type_alias_decls.fetch(name).decl.type_params.map(&:name), type.args)

        parameter_flows(name).each do |flow|
          next unless flow.from == param

          to_wrapped = wrapped || flow.wrapped
          to_type = Types::Alias.new(name: flow.type.name, args: flow.type.args.map {|arg| arg.sub(subst) }, location: flow.type.location)

          if to_wrapped && flow.type_name == alias_name && flow.to == param_name
            return to_type
          end

          if visited.add?([flow.type_name, flow.to, to_wrapped])
            queue << [flow.type_name, flow.to, to_wrapped, to_type]
          end
        end
      end

      nil
    end

    def parameter_flows(name)
      @parameter_flows[name] ||= begin
        flows = [] #: Array[ParameterFlow]
        decl = env.type_alias_decls.fetch(name).decl
        param_names = decl.type_params.map(&:name)

        each_alias_type(decl.type) do |type|
          type_name = env.normalize_type_name?(type.name) or next
          entry = env.type_alias_decls[type_name] or next
          to_params = entry.decl.type_params
          next unless to_params.size == type.args.size

          to_params.zip(type.args) do |to_param, arg|
            arg or raise
            each_variable(arg) do |var|
              if param_names.include?(var.name)
                flows << ParameterFlow.new(
                  from: var.name,
                  type_name: type_name,
                  to: to_param.name,
                  wrapped: !arg.is_a?(Types::Variable),
                  type: type
                )
              end
            end
          end
        end

        flows
      end
    end

    def build_alias_type(name)
      entry = env.type_alias_decls[name] or return
      unless entry.decl.type_params.empty?
        as = entry.decl.type_params.each.map {|param| Types::Variable.new(name: param.name, location: nil) }
        Types::Alias.new(name: name, args: as, location: nil)
      end
    end

    def nonregular?(type_name)
      diagnostics[env.normalize_type_name!(type_name)]
    end

    def each_alias_type(type, &block)
      if type.is_a?(RBS::Types::Alias)
        yield type
      end

      type.each_type do |ty|
        each_alias_type(ty, &block)
      end
    end

    def each_variable(type, &block)
      if type.is_a?(Types::Variable)
        yield type
      end

      type.each_type do |ty|
        each_variable(ty, &block)
      end
    end

    def self.validate(env:)
      self.new(env: env).tap do |validator|
        validator.validate()
      end
    end
  end
end
