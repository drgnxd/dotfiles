export def blocked-local-files [files: list<string>] {
  $files
  | where {|file|
    ($file == 'flake.local.nix') or ($file | str ends-with '/flake.local.nix') or ($file == 'local/identity.nix') or ($file | str ends-with '/local/identity.nix')
  }
}

export def staged-paths-from-nul [output: string] {
  $output | split row (char nul) | where {|path| not ($path | is-empty) }
}

def main [] {
  let result = (do { ^git diff --cached --name-only --diff-filter=ACMR -z } | complete)
  if $result.exit_code != 0 {
    print --stderr $"Could not inspect staged paths: ($result.stderr | str trim)"
    exit $result.exit_code
  }

  let blocked = (blocked-local-files (staged-paths-from-nul $result.stdout))
  if ($blocked | is-not-empty) {
    print --stderr $"ERROR: local identity/override file is staged (($blocked | first))."
    print --stderr $"Please unstage it with: git restore --staged \"($blocked | first)\""
    exit 1
  }
}
