use ./check_swiftbar_plugins.nu [check-swiftbar-plugins]
use std/assert

let temp_root = ($env.TMPDIR? | default '/tmp' | path join 'opencode')
^mkdir -p $temp_root
let temp = (do { ^mktemp -d ($temp_root | path join 'swiftbar-check.XXXXXX') } | complete)
assert equal $temp.exit_code 0
let root = ($temp.stdout | str trim)
let bin_dir = ($root | path join 'data' 'swiftbar-plugins' 'bin')
let plugin_dir = ($root | path join 'config' 'swiftbar' 'plugins')
let stale = ($root | path join 'stale')
let plugins = ['caffeine.5s.bin', 'attention.1m.bin']

^mkdir -p $bin_dir $plugin_dir
assert equal ((check-swiftbar-plugins $bin_dir $plugin_dir | length) == 4) true

for plugin in $plugins {
  let binary = ($bin_dir | path join $plugin)
  let link = ($plugin_dir | path join $plugin)
  ^touch $binary
  ^ln -s $binary $link
}
assert equal ((check-swiftbar-plugins $bin_dir $plugin_dir | length) == 2) true

for binary in (glob ($bin_dir | path join '*')) {
  ^chmod +x $binary
}
assert equal (check-swiftbar-plugins $bin_dir $plugin_dir) []

^touch $stale
^chmod +x $stale
^ln -sf $stale ($plugin_dir | path join 'attention.1m.bin')
assert equal ((check-swiftbar-plugins $bin_dir $plugin_dir | length) == 1) true

^ln -sf ($bin_dir | path join 'attention.1m.bin') ($plugin_dir | path join 'attention.1m.bin')
^rm ($bin_dir | path join 'attention.1m.bin')
assert equal ((check-swiftbar-plugins $bin_dir $plugin_dir | length) == 2) true

^rm -rf $root
print 'test_check_swiftbar_plugins: ok'
