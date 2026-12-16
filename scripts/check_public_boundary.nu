export def machine-local-tracked-paths [paths: list<string>] {
  $paths
  | where {|path|
    ($path == 'scripts/security/external-agents.local') or ($path | str ends-with '.local') or (($path | str starts-with 'local/') and ($path | str ends-with '.nix')) or ($path | str ends-with '/local/identity.nix')
  }
}

export def tracked-paths-from-nul [output: string] {
  $output | split row (char nul) | where {|path| not ($path | is-empty) }
}

def main [] {
  let tracked_result = (do { ^git ls-files -z } | complete)
  if $tracked_result.exit_code != 0 {
    print --stderr $"Could not list tracked paths: ($tracked_result.stderr | str trim)"
    exit $tracked_result.exit_code
  }

  mut errors = false
  let forbidden = (machine-local-tracked-paths (tracked-paths-from-nul $tracked_result.stdout))
  for path in $forbidden {
    print --stderr $"ERROR: machine-local file is tracked: ($path)"
    $errors = true
  }

  let pattern = '(^|[^.$[:alnum:]])(/Users|/home|~/repos)/[A-Za-z0-9._-]+/'
  let staged_content = (do { ^git grep --cached --quiet -E $pattern -- ':!local/**' } | complete)
  if $staged_content.exit_code != 0 and $staged_content.exit_code != 1 {
    print --stderr $"Could not scan staged contents: ($staged_content.stderr | str trim)"
    exit $staged_content.exit_code
  }
  let working_content = (do { ^git grep --quiet -E $pattern -- ':!local/**' } | complete)
  if $working_content.exit_code != 0 and $working_content.exit_code != 1 {
    print --stderr $"Could not scan working-tree contents: ($working_content.stderr | str trim)"
    exit $working_content.exit_code
  }
  if $staged_content.exit_code == 0 or $working_content.exit_code == 0 {
    print --stderr 'ERROR: tracked files contain a concrete local home or repository path'
    $errors = true
  }

  if $errors {
    exit 1
  }
  print 'OK: tracked files stay within the public repository boundary.'
}
