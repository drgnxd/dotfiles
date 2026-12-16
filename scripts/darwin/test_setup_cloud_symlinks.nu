use ./setup_cloud_symlinks.nu [cloud-setup-state create-cloud-link]
use std/assert

let temp_root = ($env.TMPDIR? | default '/tmp' | path join 'opencode')
^mkdir -p $temp_root
let temp = (do { ^mktemp -d ($temp_root | path join 'cloud-symlinks.XXXXXX') } | complete)
assert equal $temp.exit_code 0
let root = ($temp.stdout | str trim)
let first_target = ($root | path join 'first')
let second_target = ($root | path join 'second')
let link = ($root | path join 'link')
let existing_file = ($root | path join 'existing-file')
let script = ($env.PWD | path join 'scripts' 'darwin' 'setup_cloud_symlinks.nu')

^mkdir -p $first_target $second_target
let created = (create-cloud-link $first_target $link)
assert equal $created.status created
assert equal ((do { ^test -L $link } | complete).exit_code) 0
assert equal ($link | path expand --strict) ($first_target | path expand --strict)

let replaced = (create-cloud-link $second_target $link)
assert equal $replaced.status created
assert equal ($link | path expand --strict) ($second_target | path expand --strict)

'keep' | save $existing_file
let blocked = (create-cloud-link $first_target $existing_file)
assert equal $blocked.status blocked
assert equal (open --raw $existing_file) 'keep'

assert equal (cloud-setup-state $root '0').status skip
let missing = (with-env { HOME: $root } { do { ^nu --no-config-file $script } | complete })
assert equal $missing.exit_code 0
assert equal ($missing.stdout | str contains 'Skipping cloud symlink setup') true

^mkdir -p ($root | path join 'Library' 'CloudStorage')
assert equal (cloud-setup-state $root '0').status refuse
let unguarded = (with-env { HOME: $root, FORCE: '0' } { do { ^nu --no-config-file $script } | complete })
assert equal $unguarded.exit_code 1
assert equal (cloud-setup-state $root '1').status proceed
^mkdir -p ($root | path join 'Library' 'CloudStorage' 'Provider')
let no_tty = (with-env { HOME: $root, FORCE: '1' } { do { ^printf '' | ^nu --no-config-file $script } | complete })
assert equal $no_tty.exit_code 1
assert equal ($no_tty.stderr | str contains 'No TTY available') true

^rm -rf $root
print 'test_setup_cloud_symlinks: ok'
