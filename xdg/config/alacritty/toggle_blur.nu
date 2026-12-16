export def toggle-blur [config: path] {
  let config_dir = ($config | path dirname)
  let mkdir_result = (do { ^mkdir -p $config_dir } | complete)
  if $mkdir_result.exit_code != 0 {
    print --stderr $"Could not create config directory: ($config_dir)"
    exit $mkdir_result.exit_code
  }

  let current = if (do { ^test -f $config } | complete).exit_code == 0 {
    open --raw $config
  } else {
    ''
  }
  let enabled = if ($current | str contains 'blur = true') { 'false' } else { 'true' }
  $"[window]\nblur = ($enabled)\n" | save --force $config
  $enabled
}

def main [] {
  let config_home = ($env.XDG_CONFIG_HOME? | default ($env.HOME | path join '.config'))
  let config = ($config_home | path join 'alacritty' 'blur.toml')
  toggle-blur $config | ignore
}
