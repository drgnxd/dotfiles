use ./check-floorp-parity.nu [file-has-platform-branch inspect-settings-region]
use std/assert

let temp_root = ($env.TMPDIR? | default '/tmp' | path join 'opencode')
^mkdir -p $temp_root
let temp = (do { ^mktemp -d ($temp_root | path join 'floorp-parity.XXXXXX') } | complete)
assert equal $temp.exit_code 0
let root = ($temp.stdout | str trim)
let file = ($root | path join 'settings.nix')

"let system = stdenv.isDarwin;\n" | save $file
assert equal (file-has-platform-branch $file) true
"  # >>> shared-platform-independent (do not add isDarwin/isLinux branching below)\nlet system = stdenv.isDarwin;\n  # <<< shared-platform-independent\n" | save --force $file
assert equal (inspect-settings-region $file) { valid: true, has_branch: true }
"  # >>> shared-platform-independent (do not add isDarwin/isLinux branching below)\nlet system = true;\n  # <<< shared-platform-independent\nlet linux = isLinux;\n" | save --force $file
assert equal (inspect-settings-region $file) { valid: true, has_branch: false }
"let system = true;\n" | save --force $file
assert equal (inspect-settings-region $file).valid false
"  # >>> shared-platform-independent (do not add isDarwin/isLinux branching below)\n  # <<< shared-platform-independent\n  # <<< shared-platform-independent\n" | save --force $file
assert equal (inspect-settings-region $file).valid false
"  # >>> shared-platform-independent (do not add isDarwin/isLinux branching below)\nlet system = true;\n" | save --force $file
assert equal (inspect-settings-region $file).valid false
"  # >>> shared-platform-independent (do not add isDarwin/isLinux branching below)\n  # >>> shared-platform-independent (do not add isDarwin/isLinux branching below)\n  # <<< shared-platform-independent\n" | save --force $file
assert equal (inspect-settings-region $file).valid false
"  # <<< shared-platform-independent\n  # >>> shared-platform-independent (do not add isDarwin/isLinux branching below)\n" | save --force $file
assert equal (inspect-settings-region $file).valid false
"let marker = \"# >>> shared-platform-independent (do not add isDarwin/isLinux branching below)\";\n  # <<< shared-platform-independent\n" | save --force $file
assert equal (inspect-settings-region $file).valid false
"  # >>> shared-platform-independent (do not add isDarwin/isLinux branching below) suffix\n  # <<< shared-platform-independent\n" | save --force $file
assert equal (inspect-settings-region $file).valid false

^rm -rf $root
print 'test_floorp_parity: ok'
