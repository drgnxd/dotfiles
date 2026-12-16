use ./check_public_boundary.nu [machine-local-tracked-paths tracked-paths-from-nul]
use std/assert

let paths = ['README.md' 'scripts/security/external-agents.local' 'nested/private.local' 'local/identity.nix' 'nested/local/identity.nix' 'local/packages.nix' "newline\nname.local"]
let encoded = ($paths | str join (char nul)) + (char nul)
assert equal (tracked-paths-from-nul $encoded) $paths
assert equal (machine-local-tracked-paths $paths) ['scripts/security/external-agents.local' 'nested/private.local' 'local/identity.nix' 'nested/local/identity.nix' 'local/packages.nix' "newline\nname.local"]

let temp_root = ($env.TMPDIR? | default '/tmp' | path join 'opencode')
^mkdir -p $temp_root
let temp = (do { ^mktemp -d ($temp_root | path join 'public-boundary.XXXXXX') } | complete)
assert equal $temp.exit_code 0
let root = ($temp.stdout | str trim)
let repo = ($root | path join 'repo')
let script = ($env.PWD | path join 'scripts' 'check_public_boundary.nu')
^git init --quiet $repo
^mkdir -p ($repo | path join 'docs')
'safe text' | save ($repo | path join 'docs' 'safe.md')
^git -C $repo add -- 'docs/safe.md'

let clean = (with-env { GIT_DIR: ($repo | path join '.git'), GIT_WORK_TREE: $repo } { do { ^nu --no-config-file $script } | complete })
assert equal $clean.exit_code 0

let local_path = ([$repo 'local' 'identity.nix'] | path join)
^mkdir -p ($repo | path join 'local')
'identity' | save $local_path
^git -C $repo add -- 'local/identity.nix'
let local_check = (with-env { GIT_DIR: ($repo | path join '.git'), GIT_WORK_TREE: $repo } { do { ^nu --no-config-file $script } | complete })
assert equal $local_check.exit_code 1
assert equal ($local_check.stderr | str contains 'local/identity.nix') true

^git -C $repo rm --cached -q -- 'local/identity.nix'
let content_path = ($repo | path join 'docs' 'with-path.md')
let concrete_paths = [
  ('/Users/' + 'testuser/' + 'repo/file')
  ('/home/' + 'testuser/' + 'repo/file')
  ('~/repos/' + 'testrepo/' + 'file')
]
$concrete_paths | str join (char newline) | save $content_path
^git -C $repo add -- 'docs/with-path.md'
'safe but unstaged working-tree content' | save --force $content_path
let content_check = (with-env { GIT_DIR: ($repo | path join '.git'), GIT_WORK_TREE: $repo } { do { ^nu --no-config-file $script } | complete })
assert equal $content_check.exit_code 1
assert equal ($content_check.stderr | str contains 'concrete local home or repository path') true
assert equal ($content_check.stderr | str contains 'testuser') false

^git -C $repo add -- 'docs/with-path.md'
let staged_safe = 'safe staged content'
$staged_safe | save --force $content_path
^git -C $repo add -- 'docs/with-path.md'
$concrete_paths | str join (char newline) | save --force $content_path
let working_tree_check = (with-env { GIT_DIR: ($repo | path join '.git'), GIT_WORK_TREE: $repo } { do { ^nu --no-config-file $script } | complete })
assert equal $working_tree_check.exit_code 1
assert equal ($working_tree_check.stderr | str contains 'concrete local home or repository path') true
'safe staged content' | save --force $content_path
^git -C $repo add -- 'docs/with-path.md'
let local_content = ($repo | path join 'local' 'private.txt')
$concrete_paths | str join (char newline) | save $local_content
^git -C $repo add -- 'local/private.txt'
let local_content_check = (with-env { GIT_DIR: ($repo | path join '.git'), GIT_WORK_TREE: $repo } { do { ^nu --no-config-file $script } | complete })
assert equal $local_content_check.exit_code 0

let real_git = (do { ^which git } | complete)
assert equal $real_git.exit_code 0
let fake_git_bin = ($root | path join 'fake-bin')
^mkdir -p $fake_git_bin
let fake_git = '#!/bin/sh
if [ "$1" = "grep" ]; then
  printf "%s\n" "simulated grep failure" >&2
  exit 2
fi
exec REAL_GIT "$@"
'
let fake_git_contents = ($fake_git | str replace 'REAL_GIT' ($real_git.stdout | str trim))
$fake_git_contents | save ($fake_git_bin | path join 'git')
^chmod +x ($fake_git_bin | path join 'git')
let git_grep_error = (with-env { GIT_DIR: ($repo | path join '.git'), GIT_WORK_TREE: $repo, PATH: ($env.PATH | prepend $fake_git_bin) } { do { ^nu --no-config-file $script } | complete })
assert equal $git_grep_error.exit_code 2
assert equal ($git_grep_error.stderr | str contains 'Could not scan staged contents') true

let broken_git = (with-env { GIT_DIR: ($root | path join 'missing.git'), GIT_WORK_TREE: $repo } { do { ^nu --no-config-file $script } | complete })
assert ($broken_git.exit_code != 0)
assert equal ($broken_git.stderr | str contains 'Could not list tracked paths') true

^rm -rf $root
print 'test_public_boundary: ok'
