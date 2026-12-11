# frozen_string_literal: true

require "rbs"
require "pp"

module RBS
  module Test
    module Hook
      OPERATORS = {
        :[] => "indexlookup",
        :[]= => "indexset",
        :== => "eqeq",
        :=== => "eqeqeq",
        :!= => "noteq",
        :+ => "plus",
        :- => "minus",
        :* => "star",
        :** => "starstar",
        :/ => "slash",
        :> => "gt",
        :>= => "gteq",
        :< => "lt",
        :<= => "lteq",
        :<=> => "ufo",
        :& => "amp",
        :| => "vbar",
        :^ => "hat",
        :! => "not",
        :<< => "lshift",
        :>> => "rshift",
        :~ => "tilde",
        :=~ => "eqtilde",
        :!~ => "nottilde",
        :% => "percent",
        :+@ => "unary_plus",
        :-@ => "unary_minus",
        :` => "backquote"
      }

      # Original method definitions of hooked methods, keyed by `random`.
      #
      # The hooked method calls the original through this table, not by the `without` alias name.
      # A hooked method can be copied to another class that doesn't have the alias, like `define_method(:foo, M.instance_method(:foo))`.
      ORIGINAL_METHODS = {} #: Hash[String, UnboundMethod]

      # Classes that the receiver must be a kind of to call `ORIGINAL_METHODS[random]` by `bind_call`, keyed by `random`.
      #
      # `Class#dup` and `#clone` copy the hooked method and the `without` alias to a new class (or singleton class) that is not a subclass of the original.
      # `bind_call` rejects receivers of the copied class, so the hooked method calls the `without` alias instead.
      # The value is `nil` if the original method is defined in a module, because `bind_call` accepts any receiver for it.
      ORIGINAL_OWNERS = {} #: Hash[String, Class?]

      # Calls `Kernel#is_a?` without dynamic dispatch, so that the check doesn't call a hooked method or a method overridden by the receiver.
      IS_A = ::Kernel.instance_method(:is_a?)

      # Methods the hooks call without dynamic dispatch through `bind_call`.
      #
      # Any class can be a test target when the program reopens it, including core classes like `Integer`, `Hash`, or `Thread`.
      # Calling the methods through these `UnboundMethod`s reaches the original definitions even if the methods are hooked.
      THREAD_CURRENT = ::Thread.singleton_class.instance_method(:current)
      THREAD_AREF = ::Thread.instance_method(:[])
      THREAD_ASET = ::Thread.instance_method(:[]=)
      HASH_AREF = ::Hash.instance_method(:[])
      SEND = ::BasicObject.instance_method(:__send__)
      EQUAL = ::BasicObject.instance_method(:equal?)
      INSTANCE_EXEC = ::BasicObject.instance_method(:instance_exec)
      PROC_CALL = ::Proc.instance_method(:call)

      # Methods that `rbs test` refuses to hook, keyed by the class that defines them.
      #
      # The hooks call them before entering the guard (see `.guard`), so hooking them causes infinite recursion.
      # Every other method the hooks call is called inside the guard, or through `bind_call` above.
      # (The singleton methods of `RBS::Test::Hook` itself are never hooked, because it has no RBS declaration.)
      UNHOOKABLE_INSTANCE_METHODS = {
        ::UnboundMethod => [:bind_call]
      } #: Hash[Module, Array[Symbol]]

      # The fiber-local variable name that is truthy while `rbs test` runs its own code in hooks.
      GUARD_KEY = :__rbs_test_hook_guard__

      # Runs the given block as `rbs test`'s own code.
      #
      # A hooked method called inside the block calls the original method without type checking.
      # The hooks do their bookkeeping and type checking inside the guard, because they call methods that can be hooked,
      # like `Hash#[]` or `Integer#<` (through `Logger`), and checking them again recurses infinitely.
      # The hooks call the original method outside of the guard, so that the hooked methods called from the original are type checked.
      def self.guard
        thread = THREAD_CURRENT.bind_call(::Thread)
        guarded = THREAD_AREF.bind_call(thread, GUARD_KEY)
        THREAD_ASET.bind_call(thread, GUARD_KEY, true)
        begin
          yield
        ensure
          THREAD_ASET.bind_call(thread, GUARD_KEY, guarded)
        end
      end

      def self.guarded?
        THREAD_AREF.bind_call(THREAD_CURRENT.bind_call(::Thread), GUARD_KEY)
      end

      def self.unhookable_instance_method?(klass, name)
        names = UNHOOKABLE_INSTANCE_METHODS[klass] or return false
        names.include?(name)
      end

      # Calls the original method of the hook identified by `random`, without dynamic dispatch.
      def self.call_original(receiver, random, without_name, args, block)
        owner = HASH_AREF.bind_call(ORIGINAL_OWNERS, random)
        bindable = owner ? IS_A.bind_call(receiver, owner) : true

        if bindable
          HASH_AREF.bind_call(ORIGINAL_METHODS, random).bind_call(receiver, *args, &block)
        else
          SEND.bind_call(receiver, without_name, *args, &block)
        end
      end

      def self.alias_names(target, random)
        suffix = "#{RBS::Test.suffix}_#{random}"

        case target
        when *OPERATORS.keys
          name = OPERATORS[target]
          [
            "#{name}____with__#{suffix}",
            "#{name}____without__#{suffix}"
          ]
        else
          aliased_target, punctuation = target.to_s.sub(/([?!=])$/, ''), $1

          [
            "#{aliased_target}__with__#{suffix}#{punctuation}",
            "#{aliased_target}__without__#{suffix}#{punctuation}"
          ]
        end
      end

      def self.setup_alias_method_chain(klass, target, random:)
        with_method, without_method = alias_names(target, random)

        RBS.logger.debug "alias name: #{target}, #{with_method}, #{without_method}"

        original_method = klass.instance_method(target)
        ORIGINAL_METHODS[random] = original_method
        owner = original_method.owner
        ORIGINAL_OWNERS[random] = owner if owner.is_a?(Class)

        klass.instance_eval do
          alias_method without_method, target
          alias_method target, with_method

          case
          when public_method_defined?(without_method)
            public target
          when protected_method_defined?(without_method)
            protected target
          when private_method_defined?(without_method)
            private target
          end
        end
      end

      def self.hook_method_source(prefix, method_name, key, random:, params:)
        with_name, without_name = alias_names(method_name, random)
        original_method_table = "::RBS::Test::Hook::ORIGINAL_METHODS"
        original_owner_table = "::RBS::Test::Hook::ORIGINAL_OWNERS"
        full_method_name = "#{prefix}#{method_name}"

        param_source = params.take_while {|param| param[0] == :req }
                             .map.with_index {|pair, index| pair[1] || "__req__#{random}__#{index}" }
        param_source.push("*rest_args__#{random}")
        block_param = "block__#{random}"

        RBS.logger.debug {
          "Generating method definition: def #{with_name}(#{param_source.join(", ")}, &#{block_param}) ..."
        }

        [__LINE__ + 1, <<RUBY]
def #{with_name}(#{param_source.join(", ")}, &#{block_param})
  args = [#{param_source.join(", ")}]
  hook__#{random} = ::RBS::Test::Hook

  if hook__#{random}.guarded?
    # Called from `rbs test`'s own code, like the type checker or another hook
    return hook__#{random}.call_original(self, #{random.inspect}, #{without_name.to_sym.inspect}, args, #{block_param})
  end

  return_from_call = false
  block_calls = nil
  wrapped_block = nil
  original__#{random} = nil
  bindable__#{random} = nil

  hook__#{random}.guard do
    ::RBS.logger.debug { "#{full_method_name} with arguments: [" + args.map(&:inspect).join(", ") + "]" }

    block_calls = []

    original__#{random} = ::RBS::Test::Hook::HASH_AREF.bind_call(#{original_method_table}, #{random.inspect})
    owner__#{random} = ::RBS::Test::Hook::HASH_AREF.bind_call(#{original_owner_table}, #{random.inspect})
    bindable__#{random} = owner__#{random} ? ::RBS::Test::Hook::IS_A.bind_call(self, owner__#{random}) : true

    if #{block_param}
      block_receives_block = #{block_param}.parameters.last&.yield_self {|type, _| type == :block }

      wrapped_block = ::Object.new.instance_exec do
        new_object = self

        proc do |*block_args, &block2|
          return_from_block = false

          begin
            block_result = if ::RBS::Test::Hook::EQUAL.bind_call(self, new_object)
                            if block_receives_block
                              ::RBS::Test::Hook::PROC_CALL.bind_call(#{block_param}, *block_args, &block2)
                            else
                              yield(*block_args)
                            end
                          else
                            # Detected that `self` inside `proc` is not equal to the `self` outside block (which is saved to `new_object`).
                            # This means that the block is called with `instance_exec` or `instance_eval`.
                            ::RBS::Test::Hook::INSTANCE_EXEC.bind_call(self, *block_args, &#{block_param})
                          end

            return_from_block = true
          ensure
            exn = $!

            hook__#{random}.guard do
              case
              when return_from_block
                # Returned from yield
                block_calls << ::RBS::Test::ArgumentsReturn.return(
                  arguments: block_args,
                  value: block_result
                )
              when exn
                # Exception
                block_calls << ::RBS::Test::ArgumentsReturn.exception(
                  arguments: block_args,
                  exception: exn
                )
              else
                # break?
                block_calls << ::RBS::Test::ArgumentsReturn.break(
                  arguments: block_args
                )
              end
            end
          end

          block_result
        end.ruby2_keywords
      end
    end
  end

  begin
    # Calls the original method outside of the guard, so that the hooked methods called from it are type checked
    result = if bindable__#{random}
      original__#{random}.bind_call(self, *args, &wrapped_block)
    else
      ::RBS::Test::Hook::SEND.bind_call(self, #{without_name.to_sym.inspect}, *args, &wrapped_block)
    end
    return_from_call = true
    result
  ensure
    exn = $!

    hook__#{random}.guard do
      case
      when return_from_call
        ::RBS.logger.debug { "#{full_method_name} return with value: " + result.inspect }
        method_call = ::RBS::Test::ArgumentsReturn.return(
          arguments: args,
          value: result
        )
      when exn
        ::RBS.logger.debug { "#{full_method_name} exit with exception: " + exn.inspect }
        method_call = ::RBS::Test::ArgumentsReturn.exception(
          arguments: args,
          exception: exn
        )
      else
        ::RBS.logger.debug { "#{full_method_name} exit with jump" }
        method_call = ::RBS::Test::ArgumentsReturn.break(arguments: args)
      end

      trace = ::RBS::Test::CallTrace.new(
        method_name: #{method_name.inspect},
        method_call: method_call,
        block_calls: block_calls,
        block_given: !#{block_param}.nil?,
      )

      ::RBS::Test::Observer.notify(#{key.inspect}, self, trace)
    end
  end

  result
end

ruby2_keywords :#{with_name}
RUBY
      end

      def self.hook_instance_method(klass, method, key:)
        random = SecureRandom.hex(4)
        params = klass.instance_method(method).parameters
        line, source = hook_method_source("#{klass}#", method, key, random: random, params: params)

        klass.module_eval(source, __FILE__, line)
        setup_alias_method_chain klass, method, random: random
      end

      def self.hook_singleton_method(klass, method, key:)
        random = SecureRandom.hex(4)
        params = klass.method(method).parameters
        line, source = hook_method_source("#{klass}.",method, key, random: random, params: params)

        klass.singleton_class.module_eval(source, __FILE__, line)
        setup_alias_method_chain klass.singleton_class, method, random: random
      end
    end
  end
end
