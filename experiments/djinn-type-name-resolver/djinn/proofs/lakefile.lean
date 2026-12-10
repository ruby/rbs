import Lake
open Lake DSL

require aeneas from "/home/user/shenniger/rust-djinn/tools/aeneas/backends/lean"

package «rbs-djinn-resolver» {}

@[default_target] lean_lib «RbsResolver» {}
