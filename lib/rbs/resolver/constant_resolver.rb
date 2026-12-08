# frozen_string_literal: true

module RBS
  module Resolver
    class ConstantResolver
      class Table
        attr_reader :children_table, :toplevel
        attr_reader :constants_table

        def initialize(environment)
          @children_table = {}
          @toplevel = {}

          @constants_table = {}

          environment.class_decls.each_key do |name|
            children_table[name] = {}
          end

          environment.class_decls.each do |name, entry|
            constant = constant_of_module(name, entry)

            unless name.namespace.empty?
              parent = name.namespace.to_type_name
              table = children_table[parent] or raise "#{parent} not found by #{name}"
            else
              table = toplevel
            end

            table[name.name] = constant
            constants_table[name] = constant
          end

          environment.class_alias_decls.each do |name, entry|
            normalized_entry = environment.module_class_entry(name, normalized: true) or next
            constant = constant_of_module(name, normalized_entry)

            # Insert class/module aliases into `children_table` and `toplevel` table
            unless name.namespace.empty?
              normalized_parent = environment.normalize_module_name?(name.namespace.to_type_name) or raise
              table = children_table[normalized_parent] or raise
              table[name.name] = constant
            else
              toplevel[name.name] = constant
            end
          end

          environment.constant_decls.each do |name, entry|
            unless name.namespace.empty?
              parent = name.namespace.to_type_name

              table = children_table[parent] or raise
              constant = constant_of_constant(name, entry)
            else
              table = toplevel
              constant = constant_of_constant(name, entry)
            end

            table[name.name] = constant
          end
        end

        def children(name)
          children_table[name]
        end

        def constant(name)
          constants_table[name]
        end

        def constant_of_module(name, entry)
          type = Types::ClassSingleton.new(
            name: name,
            location: nil
          )

          Constant.new(name: name, type: type, entry: entry)
        end

        def constant_of_constant(name, entry)
          Constant.new(name: name, type: entry.decl.type, entry: entry)
        end
      end

      class ContextConstants
        attr_reader :own, :lexical, :inherited, :base

        def initialize(own:, lexical:, inherited:, base:)
          @own = own
          @lexical = lexical
          @inherited = inherited
          @base = base
        end

        def [](name)
          return own[name] if own.key?(name)

          lexical.each do |constants|
            if constant = constants[name]
              return constant
            end
          end

          inherited[name] || base[name]
        end

        def to_h
          # @type var constants: Hash[Symbol, Constant]
          constants = {}

          constants.merge!(base)
          constants.merge!(inherited)
          lexical.reverse_each { |consts| constants.merge!(consts) }
          constants.merge!(own)
        end
      end

      attr_reader :builder, :table
      attr_reader :context_constants_cache, :child_constants_cache, :inherited_constants_cache

      def initialize(builder:)
        @builder = builder
        @table = Table.new(builder.env)
        @context_constants_cache = {}
        @child_constants_cache = {}
        @inherited_constants_cache = {}
      end

      def resolve(name, context:)
        cs = context_constants(context) or raise "Broken context is given"
        cs[name]
      end

      def constants(context)
        context_constants(context)&.to_h
      end

      def context_constants(context)
        context_constants_cache[context] || load_context_constants(context)
      end

      def resolve_child(module_name, name)
        children(module_name)[name]
      end

      def children(module_name)
        module_name = builder.env.normalize_module_name(module_name)

        unless child_constants_cache.key?(module_name)
          load_child_constants(module_name)
        end

        child_constants_cache[module_name] or raise
      end

      def load_context_constants(context)
        inherited = inherited_constants(context&.[](1) || BuiltinNames::Object.name)
        lexical = lexical_constants(context) or return

        # @type var own: Hash[Symbol, Constant]
        own = {}
        constants_itself(context, constants: own)

        context_constants_cache[context] = ContextConstants.new(
          own: own,
          lexical: lexical,
          inherited: inherited,
          base: base_constants
        )
      end

      def load_child_constants(name)
        # @type var constants: Hash[Symbol, Constant]
        constants = {}

        if table.children(name)
          builder.ancestor_builder.instance_ancestors(name).ancestors.reverse_each do |ancestor|
            if ancestor.is_a?(Definition::Ancestor::Instance)
              if ancestor.name == BuiltinNames::Object.name
                if name != BuiltinNames::Object.name
                  next
                end
              end

              case ancestor.source
              when AST::Members::Include, :super, nil
                consts = table.children(ancestor.name) or raise
                constants.merge!(consts)
              end
            end
          end
        end

        child_constants_cache[name] = constants
      end

      def lexical_constants(context)
        # @type var lexical: Array[Hash[Symbol, Constant]]
        lexical = []

        while context
          context, last = context

          if last
            consts = table.children(builder.env.normalize_module_name(last)) or return
            lexical << consts
          end
        end

        lexical
      end

      def base_constants
        @base_constants ||= begin
          # @type var constants: Hash[Symbol, Constant]
          constants = {}
          constants.merge!(table.children(BuiltinNames::Object.name) || raise)
          constants.merge!(table.toplevel)
        end
      end

      def inherited_constants(module_name)
        entry = builder.env.module_class_entry(module_name, normalized: true) or raise

        inherited_constants_cache[entry.name] ||= begin
          # @type var constants: Hash[Symbol, Constant]
          constants = {}
          base = base_constants

          builder.ancestor_builder.instance_ancestors(entry.name).ancestors.reverse_each do |ancestor|
            if ancestor.is_a?(Definition::Ancestor::Instance)
              case ancestor.source
              when AST::Members::Include, :super, nil
                consts = table.children(ancestor.name) or raise
                if ancestor.name == BuiltinNames::Object.name && entry.is_a?(Environment::ClassEntry)
                  # Insert toplevel constants as ::Object's constants
                  unless @toplevel_inserted
                    consts.merge!(table.toplevel)
                    @toplevel_inserted = true
                  end
                  # `base` has them, and they hide the constants of the ancestors of ::Object
                  constants.reject! { |name, _| base.key?(name) }
                else
                  constants.merge!(consts)
                end
              end
            end
          end

          constants
        end
      end

      def constants_itself(context, constants:)
        if context
          _, typename = context

          if typename
            if (ns = typename.namespace).empty?
              constant = table.toplevel[typename.name] or raise
            else
              hash = table.children(ns.to_type_name) or raise
              constant = hash[typename.name]
            end

            constants[typename.name] = constant
          end
        end
      end
    end
  end
end
