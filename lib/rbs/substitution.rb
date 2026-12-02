# frozen_string_literal: true

module RBS
  class Substitution
    attr_reader :mapping
    attr_accessor :instance_type
    attr_accessor :class_type

    def empty?
      mapping.empty? && instance_type.nil? && class_type.nil?
    end

    def initialize()
      @mapping = {}
    end

    def add(from:, to:)
      mapping[from] = to
    end

    def self.build(variables, types, instance_type: nil, class_type: nil, &block)
      unless variables.size == types.size
        raise "Broken substitution: variables=#{variables}, types=#{types}"
      end

      mapping = variables.zip(types).to_h

      self.new.tap do |subst|
        mapping.each do |v, t|
          type = block_given? ? yield(t) : t
          subst.add(from: v, to: type)
        end

        subst.instance_type = instance_type
        subst.class_type = class_type
      end
    end

    def apply(ty)
      case ty
      when Types::Variable
        # @type var ty: Types::Variable
        mapping[ty.name] || ty
      when Types::Bases::Instance
        if t = instance_type
          t
        else
          ty
        end
      when Types::Bases::Class
        if t = class_type
          t
        else
          ty
        end
      else
        ty
      end
    end

    alias [] apply

    def without(*vars)
      Substitution.new.tap do |subst|
        subst.mapping.merge!(mapping)
        vars.each do |var|
          subst.mapping.delete(var)
        end

        subst.instance_type = self.instance_type
        subst.class_type = self.class_type
      end
    end

    def +(other)
      return self if other.empty?
      return other if self.empty?

      Substitution.new.tap do |subst|
        subst.mapping.merge!(mapping)

        other.mapping.each do |var, type|
          subst.add(from: var, to: type.sub(self))
        end

        subst.instance_type =
          if type = other.instance_type
            type.sub(self)
          else
            instance_type
          end

        subst.class_type =
          if type = other.class_type
            type.sub(self)
          else
            class_type
          end
      end
    end
  end
end
