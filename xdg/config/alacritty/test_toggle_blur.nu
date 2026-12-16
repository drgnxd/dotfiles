use ./toggle_blur.nu [toggle-blur]
use std/assert

let temp_root = ($env.TMPDIR? | default '/tmp' | path join 'opencode')
^mkdir -p $temp_root
let temp = (do { ^mktemp -d ($temp_root | path join 'toggle-blur.XXXXXX') } | complete)
assert equal $temp.exit_code 0
let root = ($temp.stdout | str trim)
let config = ($root | path join 'alacritty' 'blur.toml')
let script = ($env.PWD | path join 'xdg' 'config' 'alacritty' 'toggle_blur.nu')

assert equal (toggle-blur $config) 'true'
assert equal (open --raw $config) "[window]\nblur = true\n"
assert equal (toggle-blur $config) 'false'
assert equal (open --raw $config) "[window]\nblur = false\n"
assert equal (toggle-blur $config) 'true'

let runtime_config_home = ($root | path join 'runtime-config')
let runtime = (with-env { HOME: $root, XDG_CONFIG_HOME: $runtime_config_home } { do { ^nu --no-config-file $script } | complete })
assert equal $runtime.exit_code 0
assert equal (open --raw ($runtime_config_home | path join 'alacritty' 'blur.toml')) "[window]\nblur = true\n"

^rm -rf $root
print 'test_toggle_blur: ok'
