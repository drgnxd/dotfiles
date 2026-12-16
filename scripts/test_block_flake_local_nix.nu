use ./block_flake_local_nix.nu [blocked-local-files staged-paths-from-nul]
use std/assert

let paths = ['flake.nix' '雪/flake.local.nix' "directory with space/local/identity.nix" "directory\nwith newline/flake.local.nix" 'safe.nix']
let encoded = ($paths | str join (char nul)) + (char nul)
assert equal (staged-paths-from-nul $encoded) $paths
assert equal (blocked-local-files $paths) ['雪/flake.local.nix' "directory with space/local/identity.nix" "directory\nwith newline/flake.local.nix"]
assert equal (blocked-local-files ['local/packages.nix' 'notes/identity.nix']) []

let temp_root = ($env.TMPDIR? | default '/tmp' | path join 'opencode')
^mkdir -p $temp_root
let temp = (do { ^mktemp -d ($temp_root | path join 'block-local-nix.XXXXXX') } | complete)
assert equal $temp.exit_code 0
let repo = ($temp.stdout | str trim)
let script = ($env.PWD | path join 'scripts' 'block_flake_local_nix.nu')
^git init --quiet $repo
^mkdir -p ($repo | path join 'docs')
'safe' | save ($repo | path join 'docs' 'safe.nix')
^git -C $repo add -- 'docs/safe.nix'
let clean = (with-env { GIT_DIR: ($repo | path join '.git'), GIT_WORK_TREE: $repo } { do { ^nu --no-config-file $script } | complete })
assert equal $clean.exit_code 0

^mkdir -p ($repo | path join '雪')
'local' | save ($repo | path join '雪' 'flake.local.nix')
^git -C $repo add -- '雪/flake.local.nix'
let blocked = (with-env { GIT_DIR: ($repo | path join '.git'), GIT_WORK_TREE: $repo } { do { ^nu --no-config-file $script } | complete })
assert equal $blocked.exit_code 1

^rm -rf $repo
print 'test_block_flake_local_nix: ok'
