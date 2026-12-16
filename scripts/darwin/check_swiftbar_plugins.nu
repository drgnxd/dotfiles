export def check-swiftbar-plugins [bin_dir: path, plugin_dir: path] {
  let plugins = ['caffeine.5s.bin', 'attention.1m.bin']
  mut errors = []

  for plugin in $plugins {
    let binary = ($bin_dir | path join $plugin)
    let link = ($plugin_dir | path join $plugin)
    let binary_exists = (do { ^test -e $binary } | complete).exit_code == 0

    if not $binary_exists {
      $errors = ($errors | append $"not installed: ($binary)")
    } else if (do { ^test -f $binary } | complete).exit_code != 0 or (do { ^test -x $binary } | complete).exit_code != 0 {
      $errors = ($errors | append $"not an executable file: ($binary)")
    }

    if (do { ^test -L $link } | complete).exit_code != 0 or (do { ^test -e $link } | complete).exit_code != 0 {
      $errors = ($errors | append $"link missing or dangling: ($link)")
    } else if $binary_exists {
      let link_real = ($link | path expand --strict)
      let binary_real = ($binary | path expand --strict)
      if $link_real != $binary_real {
        $errors = ($errors | append $"link does not resolve to the installed binary: ($link)")
      }
    }
  }

  $errors
}

def main [] {
  let data_home = ($env.XDG_DATA_HOME? | default ($env.HOME | path join '.local' 'share'))
  let config_home = ($env.XDG_CONFIG_HOME? | default ($env.HOME | path join '.config'))
  let bin_dir = ($data_home | path join 'swiftbar-plugins' 'bin')
  let plugin_dir = ($config_home | path join 'swiftbar' 'plugins')
  let errors = (check-swiftbar-plugins $bin_dir $plugin_dir)

  if ($errors | is-not-empty) {
    $errors | each {|message| print --stderr $"ERROR: ($message)" }
    exit 1
  }

  print 'OK: SwiftBar plugin binaries are installed and linked.'
}
