# This sentinel scan assumes the guarded settings.nix region stays at top level without multiline strings or block comments.
const pattern = 'stdenv\.is|isDarwin|isLinux'
const start_marker = '# >>> shared-platform-independent (do not add isDarwin/isLinux branching below)'
const end_marker = '# <<< shared-platform-independent'

export def inspect-settings-region [file: path] {
  mut in_region = false
  mut found = false
  mut start_count = 0
  mut end_count = 0
  mut malformed = false

  for line in (open --raw $file | lines) {
    let normalized = ($line | str trim)
    if $normalized == $start_marker {
      $start_count += 1
      if $start_count > 1 or $end_count > 0 {
        $malformed = true
      }
      $in_region = true
      continue
    }
    if $normalized == $end_marker {
      $end_count += 1
      if not $in_region or $end_count > 1 {
        $malformed = true
      }
      $in_region = false
      continue
    }
    if $in_region and $line =~ $pattern {
      $found = true
    }
  }

  {
    valid: ($start_count == 1 and $end_count == 1 and not $in_region and not $malformed)
    has_branch: $found
  }
}

export def file-has-platform-branch [file: path] {
  (open --raw $file | lines | any {|line| $line =~ $pattern })
}

def main [] {
  mut warned = false
  let settings = 'home/modules/floorp/settings.nix'
  let css_files = [
    'xdg/config/floorp/chrome/userChrome.css'
    'xdg/config/floorp/chrome/userContent.css'
  ]

  let settings_result = (inspect-settings-region $settings)
  if not $settings_result.valid {
    print --stderr $"WARNING: ($settings) has missing, duplicate, or out-of-order shared-region markers."
    $warned = true
  } else if $settings_result.has_branch {
    print --stderr $"WARNING: ($settings) contains platform-specific branching in the shared Floorp UI/settings layer."
    print --stderr 'The shared Floorp layer must stay platform-identical; move OS-specific logic to home/modules/floorp.nix.'
    $warned = true
  }

  for file in $css_files {
    if (file-has-platform-branch $file) {
      print --stderr $"WARNING: ($file) contains platform-specific branching in the shared Floorp UI/settings layer."
      print --stderr 'The shared Floorp layer must stay platform-identical; move OS-specific logic to home/modules/floorp.nix.'
      $warned = true
    }
  }

  if $warned {
    print --stderr 'WARNING: Floorp parity drift guard is advisory only; exiting 0.'
  }
}
