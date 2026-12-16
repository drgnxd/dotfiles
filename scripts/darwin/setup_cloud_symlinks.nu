#!/usr/bin/env nu

export def create-cloud-link [target: path, link_path: path] {
  let exists = (do { ^test -e $link_path } | complete).exit_code == 0
  let is_link = (do { ^test -L $link_path } | complete).exit_code == 0

  if $exists and not $is_link {
    return { status: blocked, message: $"Path exists and is not a symlink: ($link_path)" }
  }

  let result = (do { ^ln -sfn $target $link_path } | complete)
  if $result.exit_code == 0 {
    { status: created, message: $"Created: ($link_path) -> ($target)" }
  } else {
    { status: failed, message: $"Failed to create symlink: ($link_path) -> ($target): ($result.stderr | str trim)" }
  }
}

export def cloud-setup-state [home: path, force: string] {
  let cloud_dir = ($home | path join 'Library' 'CloudStorage')
  if not ($cloud_dir | path exists) {
    return { status: skip, cloud_dir: $cloud_dir }
  }
  if $force != '1' {
    return { status: refuse, cloud_dir: $cloud_dir }
  }
  { status: proceed, cloud_dir: $cloud_dir }
}

def main [] {
  let home = $env.HOME?
  if $home == null {
    print --stderr 'HOME is not set; cannot create cloud storage symlinks.'
    exit 1
  }

  let state = (cloud-setup-state $home ($env.FORCE? | default '0'))
  if $state.status == skip {
    print $"CloudStorage directory not found: ($state.cloud_dir)"
    print 'Skipping cloud symlink setup'
    exit 0
  }
  if $state.status == refuse {
    print --stderr 'Refusing to proceed without FORCE=1'
    print --stderr 'Set FORCE=1 to allow cloud storage symlink creation'
    exit 1
  }

  let cloud_dir = $state.cloud_dir
  print 'Checking CloudStorage directories...'
  let interactive = (do { ^test -t 0 } | complete).exit_code == 0
  mut failed = false

  for target in (glob ($cloud_dir | path join '*')) {
    if (do { ^test -d $target } | complete).exit_code != 0 {
      continue
    }

    let default_name = ($target | path basename)
    if not $interactive {
      print --stderr $"No TTY available, cannot prompt for '($default_name)'"
      print --stderr 'Run this script in an interactive terminal to create symlinks'
      $failed = true
      continue
    }

    let answer = (input $"Found: ($default_name)\nCreate symlink for '($default_name)'? [y/N]: ")
    if not (($answer | str trim | str lowercase) | str starts-with 'y') {
      print $"Skipped: ($default_name)"
      continue
    }

    let input_name = (input $"Enter link name [default: ($default_name)]: " | str trim)
    let link_name = if ($input_name | is-empty) { $default_name } else { $input_name }
    let link_path = ($home | path join $link_name)
    let result = (create-cloud-link $target $link_path)

    if $result.status == failed or $result.status == blocked {
      print --stderr $result.message
      $failed = true
    } else {
      print $result.message
    }
  }

  if $failed {
    exit 1
  }
}
