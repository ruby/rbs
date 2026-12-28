# RBS Collection manager

`rbs collection` sub command manages third party gems' RBS. In short, it is `bundler` for RBS.

## Quickstart

In a project that has a `Gemfile.lock`:

```console
$ rbs collection init
$ rbs collection install
```

`rbs collection` reads `Gemfile.lock`, so there is no list of dependencies to maintain. `rbs` and type checkers such as Steep load the installed RBS files automatically.

## Requirements

* `git(1)`
* `Gemfile.lock`

## Usage

### Setup

First, generate the configuration file, `rbs_collection.yaml`, with `rbs collection init`.

```console
$ rbs collection init
created: rbs_collection.yaml

rbs collection installs RBS files for the gems in your Gemfile.lock.
Gems in Gemfile.lock don't need to be listed anywhere.

Next steps:
  $ echo "/.gem_rbs_collection/" >> .gitignore
  $ rbs collection install    # writes rbs_collection.lock.yaml; keep it in version control

$ cat rbs_collection.yaml
# rbs collection installs RBS files for the gems in your Gemfile.lock.
# Run `rbs collection install` to resolve them into rbs_collection.lock.yaml and install them.

# Download sources
sources:
  - type: git
    name: ruby/gem_rbs_collection
    remote: https://github.com/ruby/gem_rbs_collection.git
    revision: main
    repo_dir: gems

# You can specify local directories as sources also.
# - type: local
#   path: path/to/your/local/repository

# A directory to install the downloaded RBSs
path: .gem_rbs_collection

# gems:
#   # RBS for a library that doesn't appear in Gemfile.lock, such as a non-gem standard library.
#   - name: socket
#
#   # If you want to avoid installing rbs files for gems, you can specify them here.
#   - name: GEM_NAME
#     ignore: true
```

### Install dependencies

Then, install gems' RBS with `rbs collection install`! It copies RBS from [the gem RBS repository](https://github.com/ruby/gem_rbs_collection) to `.gem_rbs_collection/` directory by default.

```console
$ rbs collection install
Installing ast:2.4 (ruby/gem_rbs_collection@4b1a2a2f64c)
...
It's done! 42 gems's RBSs now installed.
```

Finally the third party RBSs are available! `rbs` commands, such as `rbs validate`, automatically load the third party RBSs.

### Other commands

`rbs collection` has two more commands.

* `rbs collection update` updates `rbs_collection.lock.yaml`.
* `rbs collection clean` removes unnecessary rbs from `.gem_rbs_collection` directory.

## Configuration

### `rbs_collection.yaml`

Configure `rbs collection` with editing `rbs_collection.yaml`.

```yaml
# rbs_collection.yaml

# Download sources.
# You can add own collection git repository.
sources:
  - name: ruby/gem_rbs_collection
    remote: https://github.com/ruby/gem_rbs_collection.git
    revision: main
    repo_dir: gems

  # You can also add a local path as a collection source optionally.
  - type: local
    path: path/to/local/dir

# A directory to install the downloaded RBSs
path: .gem_rbs_collection

gems:
  # If the Gemfile.lock doesn't contain socket but you use it,
  # you can write the library name explicitly to install RBS of the library.
  - name: socket

  # If the Gemfile.lock contains nokogiri gem but you don't want to use the RBS,
  # you can ignore the gem.
  # `rbs collection` avoids to install nokogiri gem's RBS by this change.
  # It is useful if the nokogiri RBS has a problem, such as compatibility issue with other RBS.
  - name: nokogiri
    ignore: true
```

### Avoid installing RBS

There are two ways to avoid RBS installation.

#### `require: false` in `Gemfile`

First, you can specify `require: false` in `Gemfile`. It is the recommended way to avoid installing RBS.
For example:

```ruby
# Gemfile

gem 'GEM_NAME', require: false
```

In this case, `rbs collection` doesn't install the RBS of `GEM_NAME`.
We recommend to specify `require: false` for `rbs` gem itself because `rbs` gem's RBS file is not necessary in most cases.

#### `ignore: true` in `rbs_collection.yaml`

Second, you can write `ignore: true` in `rbs_collection.yaml`. It is useful if you want to avoid installing RBS but you need to require the gem.

```yaml
# rbs_collection.yaml

gems:
  - name: GEM_NAME
    ignore: true
```

#### Load RBS specified `require: false`

You can also use `ignore: false` if you want to install RBS for a gem which you specify `require: false` in `Gemfile`.
For example:

```ruby
# Gemfile

gem 'GEM_NAME', require: false
```

```yaml
# rbs_collection.yaml

gems:
  - name: GEM_NAME
    ignore: false
```

In this case, `rbs collection` installs the RBS of `GEM_NAME`.

### `manifest.yaml`

If you are a gem maintainer, you can write `manifest.yaml`.
You need to put the file if the gem has implicit dependencies, which don't appear in `Gemfile.lock`. You have to write standard libraries' dependencies in most cases.
For example:

```yaml
# manifest.yaml

dependencies:
  # If your gem depends on logger but the gemspec doesn't include logger,
  # you need to write the following.
  - name: logger
```

If the gem's RBS is managed with [ruby/gem_rbs_collection](https://github.com/ruby/gem_rbs_collection), put it as `gems/GEM_NAME/VERSION/manifest.yaml`.  For example, `gems/activesupport/6.0/manifest.yaml`.
If the gem's RBS is included in the gem package, put it as `sig/manifest.yaml`.


## Files / Directories

* `rbs_collection.yaml`
  * The configuration file.
  * You need to edit it if:
    * You don't want to ignore gem's RBS.
    * You want to add gem's RBS explicitly.
  * You can change the file path with the `RBS_COLLECTION_FILE` environment variable or the `--collection` option. Relative paths are resolved from the current working directory.
  * An explicit `--collection` option takes precedence over the environment variable. If neither is set (or the variable is empty), RBS searches the current directory and its parents for `rbs_collection.yaml`.
  * For example, `BUNDLE_GEMFILE=Gemfile.steep RBS_COLLECTION_FILE=rbs_collection.steep.yaml bundle exec rbs collection update` uses an alternate Gemfile and collection configuration. The corresponding lockfile is `rbs_collection.steep.lock.yaml`.
* `rbs_collection.lock.yaml`
  * RBS installs and loads RBS files with this file.
  * It is auto-generated file. Do not edit this file.
  * I recommend to manage it with VCS such as git.
* `.gem_rbs_collection/`
  * RBS installs third party RBS files to the directory.
  * I recommend to ignore it from VCS.
  * You can change the path with `path` option of `rbs_collection.yaml` file.


## How it works

`rbs collection` is integrated with Bundler.
`rbs collection install` command generates `rbs_collection.lock.yaml` from `rbs_collection.yaml` and `Gemfile.lock`. It uses `Gemfile.lock` to detects dependencies.
