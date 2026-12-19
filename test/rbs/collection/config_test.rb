require "test_helper"

# How to test
#
# it generates lockfile from config file, Gemfile.lock, gem_rbs_collection repository
# so the test generate and check the generated lockfile

class RBS::Collection::ConfigTest < Test::Unit::TestCase
  include TestHelper

  CONFIG = <<~YAML
    sources:
      - name: ruby/gem_rbs_collection
        remote: https://github.com/ruby/gem_rbs_collection.git
        revision: cde6057e7546843ace6420c5783dd945c6ccda54
        repo_dir: gems

    path: /path/to/somewhere
  YAML

  GEMFILE = <<~RUBY
    source 'https://rubygems.org'

    gem 'ast'
    gem 'rainbow'
  RUBY

  GEMFILE_LOCK = <<~YAML
    GEM
      remote: https://rubygems.org/
      specs:
        ast (2.4.2)
        rainbow (3.0.0)

    PLATFORMS
      x86_64-linux

    DEPENDENCIES
      ast
      rainbow

    BUNDLED WITH
       2.2.0
  YAML

  def test_generate_lock_from_collection_repository
    mktmpdir do |tmpdir|
      config_path = tmpdir / 'rbs_collection.yaml'
      config_path.write CONFIG
      gemfile_path = tmpdir / 'Gemfile'
      gemfile_path.write GEMFILE
      gemfile_lock_path = tmpdir / 'Gemfile.lock'
      gemfile_lock_path.write GEMFILE_LOCK

      definition = Bundler::Definition.build(gemfile_path, gemfile_lock_path, false)

      _config, lockfile = RBS::Collection::Config.generate_lockfile(config_path: config_path, definition: definition)
      string = YAML.dump(lockfile.to_lockfile)

      assert_config <<~YAML, string
        path: "/path/to/somewhere"
        gemfile_lock_path: 'Gemfile.lock'
        gems:
          - name: ast
            version: "2.4"
            source:
              name: ruby/gem_rbs_collection
              remote: https://github.com/ruby/gem_rbs_collection.git
              revision: cde6057e7546843ace6420c5783dd945c6ccda54
              repo_dir: gems
              type: git
          - name: rainbow
            version: "3.0"
            source:
              name: ruby/gem_rbs_collection
              remote: https://github.com/ruby/gem_rbs_collection.git
              revision: cde6057e7546843ace6420c5783dd945c6ccda54
              repo_dir: gems
              type: git
      YAML
    end
  end

  def test_generate_lock_from_relative_git_repository
    mktmpdir do |git_tmpdir|
      system('git', 'clone', 'https://github.com/ruby/gem_rbs_collection.git', git_tmpdir.to_s, exception: true, 2 => IO::NULL)

      mktmpdir do |tmpdir|
        config_path = tmpdir / 'rbs_collection.yaml'
        remote = git_tmpdir.relative_path_from(tmpdir)
        config_path.write <<~YAML
          sources:
            - name: ruby/gem_rbs_collection
              remote: #{remote}
              revision: b4d3b346d9657543099a35a1fd20347e75b8c523
              repo_dir: gems

          path: /path/to/somewhere
        YAML
        gemfile_path = tmpdir / 'Gemfile'
        gemfile_path.write GEMFILE
        gemfile_lock_path = tmpdir / 'Gemfile.lock'
        gemfile_lock_path.write GEMFILE_LOCK

        _config, lockfile = Dir.chdir(tmpdir) do
          definition = Bundler::Definition.build(gemfile_path, gemfile_lock_path, false)
          RBS::Collection::Config.generate_lockfile(config_path: config_path, definition: definition)
        end
        string = YAML.dump(lockfile.to_lockfile)

        assert_config <<~YAML, string
          path: "/path/to/somewhere"
          gemfile_lock_path: 'Gemfile.lock'
          gems:
            - name: ast
              version: "2.4"
              source:
                name: ruby/gem_rbs_collection
                remote: #{remote}
                revision: b4d3b346d9657543099a35a1fd20347e75b8c523
                repo_dir: gems
                type: git
            - name: rainbow
              version: "3.0"
              source:
                name: ruby/gem_rbs_collection
                remote: #{remote}
                revision: b4d3b346d9657543099a35a1fd20347e75b8c523
                repo_dir: gems
                type: git
        YAML
      end
    end
  end

  def test_generate_lock_from_collection_repository_with_lockfile
    mktmpdir do |tmpdir|
      config_path = tmpdir / 'rbs_collection.yaml'
      config_path.write CONFIG
      gemfile_path = tmpdir / 'Gemfile'
      gemfile_path.write GEMFILE
      gemfile_lock_path = tmpdir / 'Gemfile.lock'
      gemfile_lock_path.write GEMFILE_LOCK

      lockfile_yaml = <<~YAML
        path: "/path/to/somewhere"
        gemfile_lock_path: 'Gemfile.lock'
        gems:
          - name: ast
            version: "2.4"
            source:
              name: ruby/gem_rbs_collection
              remote: https://github.com/ruby/gem_rbs_collection.git
              revision: cde6057e7546843ace6420c5783dd945c6ccda54
              repo_dir: gems
              type: git
          - name: rainbow
            version: "3.0"
            source:
              name: ruby/gem_rbs_collection
              remote: https://github.com/ruby/gem_rbs_collection.git
              revision: cde6057e7546843ace6420c5783dd945c6ccda54
              repo_dir: gems
              type: git
      YAML
      tmpdir.join('rbs_collection.lock.yaml').write lockfile_yaml

      definition = Bundler::Definition.build(gemfile_path, gemfile_lock_path, false)

      _config, lockfile = RBS::Collection::Config.generate_lockfile(config_path: config_path, definition: definition)
      string = YAML.dump(lockfile.to_lockfile)

      assert_config lockfile_yaml, string
    end
  end

  def test_generate_lock_from_collection_repository_ignoring
    mktmpdir do |tmpdir|
      config_path = tmpdir / 'rbs_collection.yaml'
      config_path.write [CONFIG, <<~YAML].join("\n")
        gems:
          - name: ast
            ignore: true
          - name: rainbow
            ignore: false
      YAML
      gemfile_path = tmpdir / 'Gemfile'
      gemfile_path.write GEMFILE
      gemfile_lock_path = tmpdir / 'Gemfile.lock'
      gemfile_lock_path.write GEMFILE_LOCK

      definition = Bundler::Definition.build(gemfile_path, gemfile_lock_path, false)
      _config, lockfile = RBS::Collection::Config.generate_lockfile(config_path: config_path, definition: definition)
      string = YAML.dump(lockfile.to_lockfile)

      assert_config <<~YAML, string
        path: "/path/to/somewhere"
        gemfile_lock_path: 'Gemfile.lock'
        gems:
          - name: rainbow
            version: "3.0"
            source:
              name: ruby/gem_rbs_collection
              remote: https://github.com/ruby/gem_rbs_collection.git
              revision: cde6057e7546843ace6420c5783dd945c6ccda54
              repo_dir: gems
              type: git
      YAML
    end
  end

  def test_generate_lock_from_collection_with_manifest_yaml
    mktmpdir do |tmpdir|
      config_path = tmpdir / 'rbs_collection.yaml'
      config_path.write CONFIG
      gemfile_path = tmpdir / 'Gemfile'
      gemfile_path.write <<~GEMFILE
        source "https://rubygems.org"

        gem "activesupport"
      GEMFILE
      gemfile_lock_path = tmpdir / 'Gemfile.lock'
      gemfile_lock_path.write <<~GEMFILE_LOCK
        GEM
          remote: https://rubygems.org/
          specs:
            activesupport (6.1.4.1)
              concurrent-ruby (~> 1.0, >= 1.0.2)
              i18n (>= 1.6, < 2)
              minitest (>= 5.1)
              tzinfo (~> 2.0)
              zeitwerk (~> 2.3)
            concurrent-ruby (1.1.9)
            i18n (1.8.11)
              concurrent-ruby (~> 1.0)
            minitest (5.14.4)
            tzinfo (2.0.4)
              concurrent-ruby (~> 1.0)
            zeitwerk (2.5.1)

        PLATFORMS
          x86_64-linux

        DEPENDENCIES
          activesupport

        BUNDLED WITH
           2.2.0
      GEMFILE_LOCK

      definition = Bundler::Definition.build(gemfile_path, gemfile_lock_path, false)
      _config, lockfile = RBS::Collection::Config.generate_lockfile(config_path: config_path, definition: definition)
      string = YAML.dump(lockfile.to_lockfile)

      assert_config <<~YAML, string
        path: "/path/to/somewhere"
        gemfile_lock_path: 'Gemfile.lock'
        gems:
          - name: activesupport
            version: "6.0"
            source:
              name: ruby/gem_rbs_collection
              remote: https://github.com/ruby/gem_rbs_collection.git
              revision: cde6057e7546843ace6420c5783dd945c6ccda54
              repo_dir: gems
              type: git
          - name: date
            version: "0"
            source:
              type: stdlib
          - name: logger
            version: "0"
            source:
              type: stdlib
          - name: minitest
            version: '0'
            source:
              type: stdlib
          - name: monitor
            version: "0"
            source:
              type: stdlib
          - name: mutex_m
            version: "0.3.0"
            source:
              type: rubygems
          - name: singleton
            version: "0"
            source:
              type: stdlib
          - name: time
            version: "0"
            source:
              type: stdlib
      YAML
    end
  end

  def test_generate_lock_from_stdlib
    mktmpdir do |tmpdir|
      config_path = tmpdir / 'rbs_collection.yaml'
      config_path.write CONFIG
      gemfile_path = tmpdir / 'Gemfile'
      gemfile_path.write <<~GEMFILE
        source "https://rubygems.org"

        gem "csv"
      GEMFILE

      gemfile_lock_path = tmpdir / 'Gemfile.lock'
      gemfile_lock_path.write <<~GEMFILE_LOCK
        GEM
          remote: https://rubygems.org/
          specs:
            csv (3.2.0)

        PLATFORMS
          x86_64-linux

        DEPENDENCIES
          csv

        BUNDLED WITH
           2.2.0
      GEMFILE_LOCK

      definition = Bundler::Definition.build(gemfile_path, gemfile_lock_path, false)
      _config, lockfile = RBS::Collection::Config.generate_lockfile(config_path: config_path, definition: definition)
      string = YAML.dump(lockfile.to_lockfile)

      assert_config <<~YAML, string
        path: "/path/to/somewhere"
        gemfile_lock_path: 'Gemfile.lock'
        gems:
          - name: csv
            version: "0"
            source:
              type: stdlib
          - name: forwardable
            version: "0"
            source:
              type: stdlib
          - name: stringio
            version: "0"
            source:
              type: stdlib
      YAML
    end
  end

  def test_generate_lock_from_rubygems
    omit unless has_gem?("rbs-amber")

    mktmpdir do |tmpdir|
      config_path = tmpdir / 'rbs_collection.yaml'
      config_path.write CONFIG
      gemfile_path = tmpdir / 'Gemfile'
      gemfile_path.write <<~GEMFILE
        source "https://rubygems.org"

        gem "rbs-amber"
      GEMFILE
      gemfile_lock_path = tmpdir / 'Gemfile.lock'
      gemfile_lock_path.write <<~GEMFILE_LOCK
        GEM
          remote: https://rubygems.org/
          specs:
            rbs-amber (1.0.0)

        PLATFORMS
          x86_64-linux

        DEPENDENCIES
          rbs-amber

        BUNDLED WITH
           2.2.0
      GEMFILE_LOCK

      definition = Bundler::Definition.build(gemfile_path, gemfile_lock_path, false)
      _config, lockfile = RBS::Collection::Config.generate_lockfile(config_path: config_path, definition: definition)
      string = YAML.dump(lockfile.to_lockfile)

      assert_config <<~YAML, string
        path: "/path/to/somewhere"
        gemfile_lock_path: 'Gemfile.lock'
        gems:
          - name: logger
            version: "0"
            source:
              type: stdlib
          - name: monitor
            version: "0"
            source:
              type: stdlib
          - name: rbs-amber
            version: "1.0.0"
            source:
              type: rubygems
        YAML
    end
  end

  EMPTY_GEMFILE_LOCK = <<~GEMFILE_LOCK
    GEM
      remote: https://rubygems.org/
      specs:

    PLATFORMS
      x86_64-linux

    DEPENDENCIES

    BUNDLED WITH
       2.2.0
  GEMFILE_LOCK

  def test_generate_lock_from_alumni_stdlib__observable
    # The stdlib is named `observable` while the gem is named `observer`.
    # The deprecation warning must be keyed by the stdlib name, or it never fires.
    mktmpdir do |tmpdir|
      config_path = tmpdir / 'rbs_collection.yaml'
      config_path.write <<~YAML
        sources:
          - name: ruby/gem_rbs_collection
            remote: https://github.com/ruby/gem_rbs_collection.git
            revision: cde6057e7546843ace6420c5783dd945c6ccda54
            repo_dir: gems

        path: /path/to/somewhere

        gems:
          - name: observable
      YAML
      gemfile_path = tmpdir / 'Gemfile'
      gemfile_path.write 'source "https://rubygems.org"'
      gemfile_lock_path = tmpdir / 'Gemfile.lock'
      gemfile_lock_path.write EMPTY_GEMFILE_LOCK

      definition = Bundler::Definition.build(gemfile_path, gemfile_lock_path, false)
      lockfile, log = with_logger_output(level: Logger::WARN) do
        _config, lockfile = RBS::Collection::Config.generate_lockfile(config_path: config_path, definition: definition)
        lockfile
      end

      assert_config <<~YAML, YAML.dump(lockfile.to_lockfile)
        path: "/path/to/somewhere"
        gemfile_lock_path: 'Gemfile.lock'
        gems:
          - name: observable
            version: "0"
            source:
              type: stdlib
      YAML
      assert_include log, '`observable` as a stdlib in rbs-gem is deprecated.'
    end
  end

  def test_generate_lock_from_alumni_stdlib__kconv
    # `kconv` is never released as a gem; its types are shipped with the `nkf` gem.
    mktmpdir do |tmpdir|
      config_path = tmpdir / 'rbs_collection.yaml'
      config_path.write <<~YAML
        sources:
          - name: ruby/gem_rbs_collection
            remote: https://github.com/ruby/gem_rbs_collection.git
            revision: cde6057e7546843ace6420c5783dd945c6ccda54
            repo_dir: gems

        path: /path/to/somewhere

        gems:
          - name: kconv
      YAML
      gemfile_path = tmpdir / 'Gemfile'
      gemfile_path.write 'source "https://rubygems.org"'
      gemfile_lock_path = tmpdir / 'Gemfile.lock'
      gemfile_lock_path.write EMPTY_GEMFILE_LOCK

      definition = Bundler::Definition.build(gemfile_path, gemfile_lock_path, false)
      lockfile, log = with_logger_output(level: Logger::INFO) do
        _config, lockfile = RBS::Collection::Config.generate_lockfile(config_path: config_path, definition: definition)
        lockfile
      end

      assert_config <<~YAML, YAML.dump(lockfile.to_lockfile)
        path: "/path/to/somewhere"
        gemfile_lock_path: 'Gemfile.lock'
        gems:
          - name: kconv
            version: "0"
            source:
              type: stdlib
      YAML
      assert_include log, '`kconv` is included in the RBS dependencies of `rbs_collection.yaml`, but the type definition as a stdlib in rbs-gem is deprecated.'
      assert_include log, 'add `nkf` (>= 0.3.0) to the dependency of your Ruby program'
    end
  end

  def test_generate_lock_from_alumni_stdlib__manifest_dependency_uses_gemfile_lock_version
    # An alumni stdlib required from a `manifest.yaml` should be resolved to the version in Gemfile.lock,
    # not to the latest version in the source.
    with_local_gem_collection(
      "gems/foo/1.0/foo.rbs" => "class Foo\nend\n",
      "gems/foo/1.0/manifest.yaml" => "dependencies:\n  - name: minitest\n",
      "gems/minitest/5.0/minitest.rbs" => "module Minitest\nend\n",
      "gems/minitest/6.0/minitest.rbs" => "module Minitest\nend\n",
    ) do |remote, revision|
      mktmpdir do |tmpdir|
        config_path = tmpdir / 'rbs_collection.yaml'
        config_path.write <<~YAML
          sources:
            - name: local
              remote: #{remote}
              revision: #{revision}
              repo_dir: gems

          path: /path/to/somewhere
        YAML
        gemfile_path = tmpdir / 'Gemfile'
        gemfile_path.write <<~GEMFILE
          source "https://rubygems.org"

          gem "foo"
        GEMFILE
        gemfile_lock_path = tmpdir / 'Gemfile.lock'
        gemfile_lock_path.write <<~GEMFILE_LOCK
          GEM
            remote: https://rubygems.org/
            specs:
              foo (1.0.0)
                minitest (>= 5.0)
              minitest (5.25.0)

          PLATFORMS
            x86_64-linux

          DEPENDENCIES
            foo

          BUNDLED WITH
             2.2.0
        GEMFILE_LOCK

        definition = Bundler::Definition.build(gemfile_path, gemfile_lock_path, false)
        _config, lockfile = RBS::Collection::Config.generate_lockfile(config_path: config_path, definition: definition)

        assert_config <<~YAML, YAML.dump(lockfile.to_lockfile)
          path: "/path/to/somewhere"
          gemfile_lock_path: 'Gemfile.lock'
          gems:
            - name: foo
              version: "1.0"
              source:
                name: local
                remote: #{remote}
                revision: #{revision}
                repo_dir: gems
                type: git
            - name: minitest
              version: "5.0"
              source:
                name: local
                remote: #{remote}
                revision: #{revision}
                repo_dir: gems
                type: git
        YAML
      end
    end
  end

  def test_generate_lock_from_alumni_stdlib__json
    # `json` from a `manifest.yaml` should be resolved to the RBS in the source, not to the stdlib.
    with_local_gem_collection(
      "gems/foo/1.0/foo.rbs" => "class Foo\nend\n",
      "gems/foo/1.0/manifest.yaml" => "dependencies:\n  - name: json\n",
      "gems/json/2.0/json.rbs" => "module JSON\nend\n",
      "gems/json/3.0/json.rbs" => "module JSON\nend\n",
    ) do |remote, revision|
      mktmpdir do |tmpdir|
        config_path = tmpdir / 'rbs_collection.yaml'
        config_path.write <<~YAML
          sources:
            - name: local
              remote: #{remote}
              revision: #{revision}
              repo_dir: gems

          path: /path/to/somewhere
        YAML
        gemfile_path = tmpdir / 'Gemfile'
        gemfile_path.write <<~GEMFILE
          source "https://rubygems.org"

          gem "foo"
        GEMFILE
        gemfile_lock_path = tmpdir / 'Gemfile.lock'
        gemfile_lock_path.write <<~GEMFILE_LOCK
          GEM
            remote: https://rubygems.org/
            specs:
              foo (1.0.0)
                json (>= 2.0)
              json (2.9.1)

          PLATFORMS
            x86_64-linux

          DEPENDENCIES
            foo

          BUNDLED WITH
             2.2.0
        GEMFILE_LOCK

        definition = Bundler::Definition.build(gemfile_path, gemfile_lock_path, false)
        _config, lockfile = RBS::Collection::Config.generate_lockfile(config_path: config_path, definition: definition)

        assert_config <<~YAML, YAML.dump(lockfile.to_lockfile)
          path: "/path/to/somewhere"
          gemfile_lock_path: 'Gemfile.lock'
          gems:
            - name: foo
              version: "1.0"
              source:
                name: local
                remote: #{remote}
                revision: #{revision}
                repo_dir: gems
                type: git
            - name: json
              version: "2.0"
              source:
                name: local
                remote: #{remote}
                revision: #{revision}
                repo_dir: gems
                type: git
        YAML
      end
    end
  end

  def test_generate_lock_with_empty_gemfile_lock
    mktmpdir do |tmpdir|
      config_path = tmpdir / 'rbs_collection.yaml'
      config_path.write CONFIG
      gemfile_path = tmpdir / 'Gemfile'
      gemfile_path.write 'source "https://ruubygems.org"'
      gemfile_lock_path = tmpdir / 'Gemfile.lock'
      gemfile_lock_path.write <<~GEMFILE_LOCK
        GEM
          remote: https://rubygems.org/
          specs:

        PLATFORMS
          x86_64-linux

        DEPENDENCIES

        BUNDLED WITH
           2.2.0
      GEMFILE_LOCK

      definition = Bundler::Definition.build(gemfile_path, gemfile_lock_path, false)
      _config, lockfile = RBS::Collection::Config.generate_lockfile(config_path: config_path, definition: definition)
      string = YAML.dump(lockfile.to_lockfile)

      assert_config <<~YAML, string
        path: "/path/to/somewhere"
        gemfile_lock_path: 'Gemfile.lock'
      YAML
    end
  end

  def test_generate_lock_with_different_gemfile_lock
    mktmpdir do |tmpdir|
      config_path = tmpdir / 'rbs_collection.yaml'
      config_path.write CONFIG
      lock_path = tmpdir / 'rbs_collection.lock.yaml'
      lock_path.write CONFIG + "gemfile_lock_path: Gemfile.lock"
      gemfile_lock_path = tmpdir / 'Gemfile.lock'
      gemfile_lock_path.write GEMFILE_LOCK
      gemfile_path2 = tmpdir / 'Gemfile.2'
      gemfile_path2.write 'source "https://rubygems.org"'
      gemfile_lock_path2 = tmpdir / 'Gemfile.2.lock'
      gemfile_lock_path2.write GEMFILE_LOCK

      assert_raises(RBS::Collection::Config::LockfileGenerator::GemfileLockMismatchError) do
        definition = Bundler::Definition.build(gemfile_path2, gemfile_lock_path2, false)
        RBS::Collection::Config.generate_lockfile(config_path: config_path, definition: definition)
      end
    end
  end

  def test_repo_path
    mktmpdir do |tmpdir|
      config_path = tmpdir / 'rbs_collection.yaml'
      config_path.write <<~YAML
        sources: []
        path: '.gem_rbs_collection'
      YAML

      config = RBS::Collection::Config.from_path(config_path)

      assert config.repo_path.absolute?
      assert_equal tmpdir.join('.gem_rbs_collection'), config.repo_path
    end
  end

  def test_generate_lock_from_bundler_require_false
    mktmpdir do |tmpdir|
      config_path = tmpdir / 'rbs_collection.yaml'
      config_path.write [CONFIG, <<~YAML].join("\n")
        sources:
          - type: git
            name: ruby/gem_rbs_collection
            remote: https://github.com/ruby/gem_rbs_collection.git
            revision: cde6057e7546843ace6420c5783dd945c6ccda54
            repo_dir: gems
        path: '.gem_rbs_collection'
        gems: []
      YAML
      gemfile_path = tmpdir / 'Gemfile'
      gemfile_path.write <<~GEMFILE
        source 'https://rubygems.org'

        gem "activesupport", require: false
        gem "ast"
      GEMFILE
      gemfile_lock_path = tmpdir / 'Gemfile.lock'
      gemfile_lock_path.write <<~GEMFILE_LOCK
        GEM
          remote: https://rubygems.org/
          specs:
            activesupport (6.1.4.1)
              concurrent-ruby (~> 1.0, >= 1.0.2)
              i18n (>= 1.6, < 2)
              minitest (>= 5.1)
              tzinfo (~> 2.0)
              zeitwerk (~> 2.3)
            concurrent-ruby (1.1.9)
            i18n (1.8.11)
              concurrent-ruby (~> 1.0)
            minitest (5.14.4)
            tzinfo (2.0.4)
              concurrent-ruby (~> 1.0)
            zeitwerk (2.5.1)
            ast (2.4.2)

        PLATFORMS
          x86_64-linux

        DEPENDENCIES
          activesupport
          ast

        BUNDLED WITH
           2.2.0
      GEMFILE_LOCK

      definition = Bundler::Definition.build(gemfile_path, gemfile_lock_path, false)
      _config, lockfile = RBS::Collection::Config.generate_lockfile(config_path: config_path, definition: definition)
      string = YAML.dump(lockfile.to_lockfile)

      assert_config <<~YAML, string
        path: ".gem_rbs_collection"
        gemfile_lock_path: 'Gemfile.lock'
        gems:
          - name: ast
            version: "2.4"
            source:
              name: ruby/gem_rbs_collection
              remote: https://github.com/ruby/gem_rbs_collection.git
              revision: cde6057e7546843ace6420c5783dd945c6ccda54
              repo_dir: gems
              type: git
      YAML
    end
  end

  def test_generate_lock_install_indirect_dependency
    mktmpdir do |tmpdir|
      config_path = tmpdir / 'rbs_collection.yaml'
      config_path.write [CONFIG, <<~YAML].join("\n")
        sources:
          - type: git
            name: ruby/gem_rbs_collection
            remote: https://github.com/ruby/gem_rbs_collection.git
            revision: cde6057e7546843ace6420c5783dd945c6ccda54
            repo_dir: gems
        path: '.gem_rbs_collection'
        gems: []
      YAML
      gemfile_path = tmpdir / 'Gemfile'
      gemfile_path.write <<~GEMFILE
        source 'https://rubygems.org'

        gem "parser"
      GEMFILE
      gemfile_lock_path = tmpdir / 'Gemfile.lock'
      gemfile_lock_path.write <<~GEMFILE_LOCK
        GEM
          remote: https://rubygems.org/
          specs:
            parser (3.2.0.0)
              ast (~> 2.4.1)
            ast (2.4.2)

        PLATFORMS
          x86_64-linux

        DEPENDENCIES
          parser

        BUNDLED WITH
           2.2.0
      GEMFILE_LOCK

      definition = Bundler::Definition.build(gemfile_path, gemfile_lock_path, false)
      _config, lockfile = RBS::Collection::Config.generate_lockfile(config_path: config_path, definition: definition)
      string = YAML.dump(lockfile.to_lockfile)

      assert_config <<~YAML, string
        path: ".gem_rbs_collection"
        gemfile_lock_path: 'Gemfile.lock'
        gems:
          - name: ast
            version: "2.4"
            source:
              name: ruby/gem_rbs_collection
              remote: https://github.com/ruby/gem_rbs_collection.git
              revision: cde6057e7546843ace6420c5783dd945c6ccda54
              repo_dir: gems
              type: git
      YAML
    end
  end

  def test_generate_lockfile_dependency_with_platform
    mktmpdir do |tmpdir|
      config_path = tmpdir / 'rbs_collection.yaml'
      config_path.write [CONFIG, <<~YAML].join("\n")
        sources:
          - type: git
            name: ruby/gem_rbs_collection
            remote: https://github.com/ruby/gem_rbs_collection.git
            revision: cde6057e7546843ace6420c5783dd945c6ccda54
            repo_dir: gems
        path: '.gem_rbs_collection'
        gems: []
      YAML
      gemfile_path = tmpdir / 'Gemfile'
      gemfile_path.write <<~GEMFILE
        source 'https://rubygems.org'

        # Dependencies with platform may not appear in Gemfile.lock
        gem "parser", platforms: [:jruby]
      GEMFILE
      gemfile_lock_path = tmpdir / 'Gemfile.lock'
      gemfile_lock_path.write <<~GEMFILE_LOCK
        GEM
          remote: https://rubygems.org/
          specs:

        PLATFORMS
          x86_64-linux

        DEPENDENCIES
          parser

        BUNDLED WITH
           2.2.0
      GEMFILE_LOCK

      definition = Bundler::Definition.build(gemfile_path, gemfile_lock_path, false)
      _config, lockfile = RBS::Collection::Config.generate_lockfile(config_path: config_path, definition: definition)
      string = YAML.dump(lockfile.to_lockfile)

      assert_config <<~YAML, string
        path: ".gem_rbs_collection"
        gemfile_lock_path: 'Gemfile.lock'
      YAML
    end
  end

  def test_generate_lockfile__gems_not_included_in_gemfile
    mktmpdir do |tmpdir|
      config_path = tmpdir / 'rbs_collection.yaml'
      config_path.write [CONFIG, <<~YAML].join("\n")
        sources:
          - type: git
            name: ruby/gem_rbs_collection
            remote: https://github.com/ruby/gem_rbs_collection.git
            revision: cde6057e7546843ace6420c5783dd945c6ccda54
            repo_dir: gems
        path: '.gem_rbs_collection'
        gems:
          - name: ast
      YAML
      gemfile_path = tmpdir / 'Gemfile'
      gemfile_path.write <<~GEMFILE
        source 'https://rubygems.org'
      GEMFILE
      gemfile_lock_path = tmpdir / 'Gemfile.lock'
      gemfile_lock_path.write <<~GEMFILE_LOCK
        GEM
          remote: https://rubygems.org/
          specs:

        PLATFORMS
          x86_64-linux

        DEPENDENCIES

        BUNDLED WITH
           2.2.0
      GEMFILE_LOCK

      definition = Bundler::Definition.build(gemfile_path, gemfile_lock_path, false)
      _config, lockfile = RBS::Collection::Config.generate_lockfile(config_path: config_path, definition: definition)
      string = YAML.dump(lockfile.to_lockfile)

      assert_config <<~YAML, string
        path: ".gem_rbs_collection"
        gemfile_lock_path: 'Gemfile.lock'
        gems:
          - name: ast
            version: "2.4"
            source:
              name: ruby/gem_rbs_collection
              remote: https://github.com/ruby/gem_rbs_collection.git
              revision: cde6057e7546843ace6420c5783dd945c6ccda54
              repo_dir: gems
              type: git
      YAML
    end
  end

  def test_generate_lockfile__default_gems_not_included_in_gemfile
    omit unless Gem::Specification.default_stubs("un-*.gemspec").any? { _1.name == "un" }

    mktmpdir do |tmpdir|
      config_path = tmpdir / 'rbs_collection.yaml'
      config_path.write <<~YAML
        sources: []
        path: '.gem_rbs_collection'
        gems:
          - name: un
      YAML
      gemfile_path = tmpdir / 'Gemfile'
      gemfile_path.write <<~GEMFILE
        source 'https://rubygems.org'
      GEMFILE
      gemfile_lock_path = tmpdir / 'Gemfile.lock'
      gemfile_lock_path.write <<~GEMFILE_LOCK
        GEM
          remote: https://rubygems.org/
          specs:

        PLATFORMS
          x86_64-linux

        DEPENDENCIES

        BUNDLED WITH
           2.2.0
      GEMFILE_LOCK

      definition = Bundler::Definition.build(gemfile_path, gemfile_lock_path, false)

      log = StringIO.new
      RBS.logger_output = log
      begin
        RBS::Collection::Config.generate_lockfile(config_path: config_path, definition: definition)
      ensure
        RBS.logger_output = nil
      end

      refute_match(/Cannot find `un` gem/, log.string)
    end
  end

  def test_generate_lockfile__dependency_source
    mktmpdir do |tmpdir|
      config_path = tmpdir / 'rbs_collection.yaml'
      config_path.write <<~YAML
        sources:
          - type: git
            name: ruby/gem_rbs_collection
            remote: https://github.com/ruby/gem_rbs_collection.git
            revision: 9612e5e67697153dcc7464c01115db44d29b1e34
            repo_dir: gems
        path: '.gem_rbs_collection'
        gems:
          - name: activesupport
          - name: concurrent-ruby
            source:
              type: git
              name: concurrent-ruby specific source
              remote: https://github.com/ruby/gem_rbs_collection.git
              revision: 9612e5e67697153dcc7464c01115db44d29b1e34
              repo_dir: gems
          - name: i18n
            ignore: true
      YAML
      gemfile_path = tmpdir / 'Gemfile'
      gemfile_path.write <<~GEMFILE
        source "https://rubygems.org"

        gem "activesupport"
      GEMFILE
      gemfile_lock_path = tmpdir / 'Gemfile.lock'
      gemfile_lock_path.write <<~GEMFILE_LOCK
        GEM
          remote: https://rubygems.org/
          specs:
            activesupport (6.1.4.1)
              concurrent-ruby (~> 1.0, >= 1.0.2)
              i18n (>= 1.6, < 2)
              minitest (>= 5.1)
              tzinfo (~> 2.0)
              zeitwerk (~> 2.3)
            concurrent-ruby (1.1.9)
            i18n (1.8.11)
              concurrent-ruby (~> 1.0)
            minitest (5.14.4)
            tzinfo (2.0.4)
              concurrent-ruby (~> 1.0)
            zeitwerk (2.5.1)

        PLATFORMS
          x86_64-linux

        DEPENDENCIES
          activesupport

        BUNDLED WITH
           2.2.0
      GEMFILE_LOCK

      definition = Bundler::Definition.build(gemfile_path, gemfile_lock_path, false)
      _config, lockfile = RBS::Collection::Config.generate_lockfile(config_path: config_path, definition: definition)
      string = YAML.dump(lockfile.to_lockfile)

      assert_config <<~YAML, string
        path: ".gem_rbs_collection"
        gemfile_lock_path: 'Gemfile.lock'
        gems:
          - name: activesupport
            version: "7.0"
            source:
              name: ruby/gem_rbs_collection
              remote: https://github.com/ruby/gem_rbs_collection.git
              revision: 9612e5e67697153dcc7464c01115db44d29b1e34
              repo_dir: gems
              type: git
          - name: concurrent-ruby
            version: "1.1"
            source:
              name: concurrent-ruby specific source
              remote: https://github.com/ruby/gem_rbs_collection.git
              revision: 9612e5e67697153dcc7464c01115db44d29b1e34
              repo_dir: gems
              type: git
          - name: date
            version: "0"
            source:
              type: stdlib
          - name: logger
            version: "0"
            source:
              type: stdlib
          - name: minitest
            version: '0'
            source:
              type: stdlib
          - name: monitor
            version: "0"
            source:
              type: stdlib
          - name: mutex_m
            version: "0.3.0"
            source:
              type: rubygems
          - name: random-formatter
            version: "0"
            source:
              type: stdlib
          - name: securerandom
            version: "0"
            source:
              type: stdlib
          - name: singleton
            version: "0"
            source:
              type: stdlib
          - name: time
            version: "0"
            source:
              type: stdlib
      YAML
    end
  end

  def test_generate_lockfile_from_mismatched_lockfiles
    mktmpdir do |tmpdir|
      config_path = tmpdir / 'rbs_collection.yaml'
      config_path.write CONFIG
      gemfile_path = tmpdir / 'Gemfile'
      gemfile_path.write GEMFILE
      gemfile_lock_path = tmpdir / 'Gemfile.lock'
      gemfile_lock_path.write GEMFILE_LOCK

      # Version mismatched rbs_collection.lock.yaml (Gemfile.lock expects rainbow-3.0.0, but this expects 2.0)
      lockfile_yaml = <<~YAML
        path: "/path/to/somewhere"
        gemfile_lock_path: 'Gemfile.lock'
        gems:
          - name: ast
            version: "2.4"
            source:
              name: ruby/gem_rbs_collection
              remote: https://github.com/ruby/gem_rbs_collection.git
              revision: cde6057e7546843ace6420c5783dd945c6ccda54
              repo_dir: gems
              type: git
          - name: rainbow
            version: "2.0"
            source:
              name: ruby/gem_rbs_collection
              remote: https://github.com/ruby/gem_rbs_collection.git
              revision: cde6057e7546843ace6420c5783dd945c6ccda54
              repo_dir: gems
              type: git
      YAML
      tmpdir.join('rbs_collection.lock.yaml').write lockfile_yaml

      definition = Bundler::Definition.build(gemfile_path, gemfile_lock_path, false)

      _config, lockfile = RBS::Collection::Config.generate_lockfile(config_path: config_path, definition: definition)
      string = YAML.dump(lockfile.to_lockfile)

      assert_config lockfile_yaml, string
    end
  end

  private def assert_config(expected_str, actual_str)
    assert_equal YAML.load(expected_str), YAML.load(actual_str)
  end

  # Creates a git repository with the given files, and yields its path and the commit hash.
  private def with_local_gem_collection(files)
    mktmpdir do |dir|
      files.each do |path, content|
        file = dir / path
        file.dirname.mkpath
        file.write(content)
      end

      git = ["git", "-c", "user.name=rbs", "-c", "user.email=rbs@example.com", "-c", "commit.gpgsign=false"]
      system(*git, "init", "-q", chdir: dir.to_s, exception: true)
      system(*git, "add", ".", chdir: dir.to_s, exception: true)
      system(*git, "commit", "-q", "-m", "Initial commit", chdir: dir.to_s, exception: true)
      revision = IO.popen(["git", "rev-parse", "HEAD"], chdir: dir.to_s, &:read).chomp

      yield dir.to_s, revision
    end
  end

  private def mktmpdir
    Dir.mktmpdir do |path|
      yield Pathname(path)
    end
  end

  # Runs the block with `RBS.logger` writing to a string, and returns `[block_result, logged_string]`.
  private def with_logger_output(level:)
    orig_output = RBS.logger_output
    orig_level = RBS.logger_level
    io = StringIO.new
    RBS.logger_output = io
    RBS.logger_level = level
    result = yield
    [result, io.string]
  ensure
    RBS.logger_output = orig_output
    RBS.logger_level = orig_level
  end
end
