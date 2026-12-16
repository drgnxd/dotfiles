use ./check_required_checks_sync.nu [missing-check-contexts workflow-files]
use std/assert

assert equal (missing-check-contexts 'example' ['build' 'test'] ['build' 'lint']) ["ruleset 'example' requires status check 'test', but no workflow job with that id exists"]
assert equal (missing-check-contexts 'example' [] ['build']) []

let temp_root = ($env.TMPDIR? | default '/tmp' | path join 'opencode')
^mkdir -p $temp_root
let temp = (do { ^mktemp -d ($temp_root | path join 'required-checks.XXXXXX') } | complete)
assert equal $temp.exit_code 0
let root = ($temp.stdout | str trim)
let fake_bin = ($root | path join 'bin')
let script = ($env.PWD | path join 'scripts' 'check_required_checks_sync.nu')
let query_log = ($root | path join 'jq-queries.log')
let workflow_dir = ($root | path join 'workflows')
^mkdir -p $fake_bin $workflow_dir
'jobs: {}' | save ($workflow_dir | path join 'first.yml')
'jobs: {}' | save ($workflow_dir | path join 'second.yaml')
'ignored' | save ($workflow_dir | path join 'ignored.txt')
let workflow_names = (workflow-files $workflow_dir | each {|file| $file | path basename } | sort)
assert equal $workflow_names ['first.yml' 'second.yaml']

let gh = '#!/bin/sh
printf "%s\n" "$*" >> "$GH_QUERY_LOG"
if [ "$2" = "repos/example/rulesets" ]; then
  if [ "$3" = "--paginate" ]; then printf "%s\n" 7 8; else printf "%s\n" 7; fi
elif [ "$2" = "repos/example/rulesets/7" ]; then
  if [ "$4" = ".name" ]; then printf "%s\n" example-rules
  else printf "%s\n" build lint
  fi
elif [ "$2" = "repos/example/rulesets/8" ]; then
  if [ "$4" = ".name" ]; then printf "%s\n" second-rules
  else printf "%s\n" test
  fi
elif [ "$2" = "repos/example-mismatch/rulesets" ]; then
  if [ "$3" = "--paginate" ]; then printf "%s\n" 7 8; else printf "%s\n" 7; fi
elif [ "$2" = "repos/example-mismatch/rulesets/7" ]; then
  if [ "$4" = ".name" ]; then printf "%s\n" example-rules
  else printf "%s\n" build lint
  fi
elif [ "$2" = "repos/example-mismatch/rulesets/8" ]; then
  if [ "$4" = ".name" ]; then printf "%s\n" second-rules
  else printf "%s\n" missing-job
  fi
else
  printf "unexpected gh arguments: %s\n" "$*" >&2
  exit 99
fi
'
let nix = '#!/bin/sh
if [ "$1" = run ] && [ "$2" = nixpkgs#yq-go ]; then
  printf "%s\n" build lint test
  exit 0
fi
printf "unexpected nix arguments: %s\n" "$*" >&2
exit 99
'
$gh | save ($fake_bin | path join 'gh')
$nix | save ($fake_bin | path join 'nix')
^chmod +x ($fake_bin | path join 'gh') ($fake_bin | path join 'nix')

let environment = { PATH: ($env.PATH | prepend $fake_bin), GH_QUERY_LOG: $query_log }
let ok = (with-env $environment { do { ^nu --no-config-file $script 'example' } | complete })
assert equal $ok.exit_code 0
assert equal ($ok.stdout | str contains 'OK: required status checks') true
let queries = (open --raw $query_log)
assert equal ($queries | str contains '.rules[] | select(.type=="required_status_checks") | .parameters.required_status_checks[].context') true

let mismatch = (with-env $environment { do { ^nu --no-config-file $script 'example-mismatch' } | complete })
assert equal $mismatch.exit_code 1
assert equal ($mismatch.stderr | str contains "status check 'missing-job'") true

^rm -rf $root
print 'test_required_checks_sync: ok'
