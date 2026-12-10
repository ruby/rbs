# frozen_string_literal: true

# Differential test: the verified Rust `resolve` against `RBS::Resolver::TypeNameResolver`.
#
#   cargo build --release
#   bundle exec ruby experiments/djinn-type-name-resolver/differential.rb    # from the rbs checkout
#
# The specification does not model class/module aliases, so the reference is the Ruby
# resolver over the same names with no aliases: `TypeNameResolver.new(all_names, {})`.

require "rbs"
require "open3"

BIN = File.join(__dir__, "target/release/rbs-djinn-resolver")
abort "#{BIN} is missing: run `cargo build --release` first" unless File.executable?(BIN)

include RBS

class Interner
  def initialize
    @ids = {} #: Hash[Symbol, Integer]
    @symbols = [] #: Array[Symbol]
  end

  def id(symbol)
    @ids[symbol] ||= begin
      @symbols << symbol
      @ids.size
    end
  end

  def symbol(id) = @symbols.fetch(id)
end

def path_of(type_name) = [*type_name.namespace.path, type_name.name]

# Innermost scope first. RBS skips `false` entries, so they are dropped here.
def scopes_of(context)
  scopes = [] #: Array[TypeName]
  while context
    context, inner = context
    scopes << inner if inner
  end
  scopes
end

# An environment and its queries, each `[type_name, context]`.
Workload = Struct.new(:all_names, :queries)

# Runs every workload through the Rust binary, one answer per query: a `TypeName`,
# `nil`, or a `String` that says which precondition failed.
def run_rust(workloads)
  interner = Interner.new
  input = +""
  ids = ->(type_name) { path_of(type_name).map { interner.id(_1) }.join(" ") }

  workloads.each do |workload|
    input << "E\n"
    workload.all_names.each { input << "N " << ids[_1] << "\n" }
    workload.queries.each do |type_name, context|
      input << "Q " << (type_name.absolute? ? "A " : "R ") << (type_name.class? ? "C " : "O ") << ids[type_name]
      scopes_of(context).each { input << " / " << ids[_1] }
      input << "\n"
    end
  end

  started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
  output, status = Open3.capture2(BIN, stdin_data: input)
  elapsed = Process.clock_gettime(Process::CLOCK_MONOTONIC) - started
  raise "#{BIN} failed: #{status}" unless status.success?

  answers = output.lines(chomp: true).map do |line|
    case line
    when "-" then nil
    when /\A!/ then line
    else
      *namespace, name = line.split.map { interner.symbol(_1.to_i) }
      TypeName[Namespace[namespace, true], name]
    end
  end

  [answers, elapsed]
end

# ---------------------------------------------------------------- the real thing
#
# Every `resolve` call RBS itself makes while it resolves the type names of the core
# library and the whole standard library.

RECORDED = {} #: Hash[[TypeName, Resolver::context], TypeName?]

module Recorder
  def resolve(type_name, context:)
    super.tap { RECORDED[[type_name, context]] = _1 }
  end
end

def real_workload
  loader = EnvironmentLoader.new
  Dir.children(File.join(__dir__, "../../stdlib")).sort.each { loader.add(library: _1, version: nil) }
  env = Environment.from_loader(loader)

  resolver = Resolver::TypeNameResolver.build(env)
  Resolver::TypeNameResolver.prepend(Recorder)
  env.resolve_type_names
  # Only now does `RECORDED` hold every query; `resolver` above stays unrecorded.

  [Workload.new(resolver.all_names.to_a, RECORDED.keys), RECORDED.values, resolver.aliases.size]
end

# ---------------------------------------------------------------- random environments
#
# Small, dense name spaces, where shadowing and missing prefixes are common. The
# names are not prefix-closed on purpose: `::A::B` may be declared without `::A`.

def random_workloads(count, random)
  classes = %i[A B]
  leaves = %i[A B t _I]

  all_paths = (0..2).flat_map { |n| classes.repeated_permutation(n).flat_map { |ns| leaves.map { [*ns, _1] } } }
  type_name = ->(path, absolute) { TypeName[Namespace[path[...-1], absolute], path.last] }

  count.times.map do
    all_names = all_paths.sample(random.rand(2..20), random: random).map { type_name[_1, true] }
    declared_classes = all_names.select(&:class?)

    queries = 60.times.map do
      scopes = declared_classes.sample(random.rand(0..3), random: random)
      scopes.insert(random.rand(0..scopes.size), false) if random.rand < 0.1
      context = scopes.reverse.inject(nil) { |outer, inner| [outer, inner] } #: Resolver::context
      path = all_paths.sample(random: random).last(random.rand(1..3))
      [type_name[path, random.rand < 0.2], context]
    end

    Workload.new(all_names, queries.uniq)
  end
end

# ---------------------------------------------------------------- comparison

def reference(workload)
  resolver = Resolver::TypeNameResolver.new(workload.all_names.to_set, {})
  workload.queries.map { |type_name, context| resolver.resolve(type_name, context: context) }
end

def show(context) = "[#{scopes_of(context).join(", ")}]"

def compare(title, workloads)
  answers, elapsed = run_rust(workloads)
  expected = workloads.flat_map { reference(_1) }
  queries = workloads.flat_map(&:queries)
  raise "#{answers.size} answers for #{queries.size} queries" unless answers.size == queries.size

  mismatches = queries.zip(expected, answers).reject { |_, ruby, rust| ruby == rust }

  puts "#{title}: #{queries.size} queries over #{workloads.size} environment(s), #{'%.2f' % elapsed}s in the Rust binary"
  puts "  resolved to a name: #{expected.count(&:itself)}, to nothing: #{expected.count(&:nil?)}"
  puts "  same answer as RBS: #{queries.size - mismatches.size}"
  puts "  DIFFERENT: #{mismatches.size}"
  mismatches.first(10).each { |(type_name, context), ruby, rust| puts "    #{type_name} in #{show(context)}: RBS #{ruby.inspect}, djinn #{rust.inspect}" }

  mismatches.empty?
end

ok = true

workload, recorded, alias_count = real_workload
puts "core + stdlib: #{workload.all_names.size} type names, #{alias_count} class/module aliases"
ok &= compare("core + stdlib", [workload])
alias_free = reference(workload)
with_aliases = recorded.zip(alias_free).count { |real, free| real != free }
puts "  queries whose answer needs a class/module alias (not modelled; RBS itself answers differently with and without aliases): #{with_aliases}"

ok &= compare("random", random_workloads(2000, Random.new(20261210)))

exit(ok ? 0 : 1)
