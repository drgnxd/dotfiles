# Nushell Configuration

Nushell is a modern shell that treats everything as data. This configuration provides a modular, maintainable setup with XDG compliance and conditional command loading.

## Architecture

The configuration follows a modular structure using the `autoload/` directory pattern:

```
xdg/config/nushell/
├── env.nu                  # ~/.config/nushell/env.nu
├── config.nu               # ~/.config/nushell/config.nu
├── autoload/
│   ├── 00-helpers.nu       # Shared helper functions
│   ├── 01-env.nu           # Environment variables & XDG paths
│   ├── 02-path.nu          # PATH configuration with path-add helper
│   ├── 03-aliases.nu       # Command aliases with fallbacks
│   ├── 04-functions.nu     # Custom functions & wrappers
│   ├── 05-source-tools.nu  # Sources Nix-built init scripts
│   ├── 06-direnv.nu        # Direnv sync on directory change
│   ├── 07-pass-agent.nu    # SSH agent status indicator for the prompt
│   └── 08-local.nu         # Loads unmanaged local overrides last
```

## Module Loading

Nushell includes `~/.config/nushell/autoload` in `$nu.user-autoload-dirs` and automatically sources its `.nu` files in filename order after `config.nu`:

```nushell
$nu.user-autoload-dirs
# => [..., ~/.config/nushell/autoload]
```

`env.nu` and `config.nu` do not manually source these files. Using the native autoload path prevents hooks and keybindings from being registered twice. Numeric prefixes make dependencies deterministic, and `08-local.nu` loads machine-specific overrides last. Keep `08-local.nu` numbered last: when adding a file, renumber `08-local.nu` after it (nothing enforces this).

Paths inside startup files remain anchored to `$nu.home-dir`, so Home Manager's `/nix/store` symlinks and different usernames do not require path rewrites.

Carapace completion is configured directly in `config.nu`. It does not source runtime-generated files, so deleting `~/.cache` cannot break Nushell parsing.

## Key Features

### 1. XDG Base Directory Compliance

All application data is stored in XDG-compliant locations:
- Config: `~/.config/`
- Cache: `~/.cache/`
- Data: `~/.local/share/`
- State: `~/.local/state/`

See `01-env.nu` for the complete XDG path configuration.

### 2. Conditional Command Loading

Commands are defined with automatic fallback to standard tools:

```nushell
export def g [...args] {
    if (has-cmd rg) {
        rg ...$args
    } else {
        ^grep ...$args
    }
}
```

This ensures the configuration works across different systems, even when modern tools (bat, fd, ripgrep) aren't installed.

### 3. PATH Management Helper

PATH entries are added through a small helper that only prepends existing paths in a deterministic order:

```nushell
def --env path-add [new_path: string] {
    if ($new_path | path exists) {
        $env.PATH = ($env.PATH | prepend $new_path | uniq)
    }
}
```

### 4. ENV_CONVERSIONS

Colon-separated environment variables (PATH, TERMINFO_DIRS, etc.) are properly handled with converters:

```nushell
$env.ENV_CONVERSIONS = ($env.ENV_CONVERSIONS | default {}) | merge {
    "PATH": {
        from_string: {|s| $s | split row (char esep) | path expand --no-symlink }
        to_string: {|v| $v | path expand --no-symlink | str join (char esep) }
    }
}
```

## Available Aliases & Commands

### File Operations
- `la`, `ld`, `lf`, `lsize` - List variants (all/dirs/files/size)
- `f` - Find files (uses fd if available)

### Search
- `g` - Search with ripgrep (fallback to grep)

### Application Shortcuts
- `lg` - LazyGit
- `oc`, `ocd` - opencode
- `pload` - Proton Pass CLI

### Functions
- `y` - Yazi file manager with cwd tracking
- `ppget` - Proton Pass password retrieval
- `refresh-nix [input]` - Refresh all or one Nix flake input and show the lockfile diff without applying it
- `upgrade-nix` - Apply the currently pinned Nix flake
- `refresh-brew` / `upgrade-brew` - Refresh Homebrew metadata and explicitly upgrade packages
- `upgrade-all` / `update` - Apply the pinned Nix flake and upgrade Mac App Store apps
- `save-stats` - Export Stats.app configuration
- `bundle-id` - Get macOS app bundle ID

## Third-Party Integrations

### Prompt and Tool Integrations
- **Starship** - Safety-focused cross-shell prompt
- **Zoxide** - Smart directory jumping
- **Carapace** - Command completions
- **Atuin** - Shell history sync
- **Direnv** - Environment management and state detection via a PWD change hook (no cache or per-prompt subprocess)

Nix generates Starship, Zoxide, and Atuin init scripts during the build and deploys them under `~/.config/nushell/generated/`. `autoload/05-source-tools.nu` sources those deterministic files after activation. Carapace uses the external completer defined directly in `config.nu` and does not require an init cache.

Direnv integration is attached to `$env.config.hooks.env_change.PWD` in `autoload/06-direnv.nu`, so `direnv export json` runs whenever you `cd` and environment updates are applied automatically. A thin `direnv` wrapper reruns the same sync after a successful `direnv allow`, making the indicator update without another `cd`. The hook exposes loaded state through `DIRENV_DIR` and blocked state through `DIRENV_BLOCKED`; Starship renders both with `env_var` modules, so no direnv subprocess runs per prompt.

### Starship Prompt Safety Model

The Solarized Dark prompt uses a quiet `base02` Neutral Rail with rounded caps: blue location, green VCS, and cyan environment foregrounds share the carrier, while orange dirty-state and red anomaly chips appear only when active. It stays intentionally quiet during normal operation. The left prompt contains only context whose absence can cause an operational mistake: operating system, SSH/root identity, directory, Git branch and working-tree state, Nix shell, Direnv state, virtual environment, and the SSH-agent anomaly indicator. Language and tool version modules are omitted because the flake pins toolchains. Exit status, command duration, and background jobs appear in `right_format`, away from the typing path.

Virtual environment display uses Starship's `env_var.VIRTUAL_ENV_PROMPT` module and spawns no process per prompt. `uv` and modern activation scripts normally set `VIRTUAL_ENV_PROMPT`; if a tool sets only `VIRTUAL_ENV`, the segment stays hidden. The documented fallback is to configure the module for `VIRTUAL_ENV`, which displays the full environment path.

Before each prompt, a Nushell hook checks whether `SSH_AUTH_SOCK` is set and whether its socket path exists. It sets `PASS_AGENT_DOWN=✗` only for the anomalous state, which produces a red Starship warning, and removes the variable when the socket returns. This is a zero-subprocess stat check, not an agent health check: a stale socket left by a dead agent is a known blind spot.

The Nix-built Starship init also sets Nushell's transient prompt commands. Nushell replaces a completed prompt with the Starship character, reducing scrollback to the character plus the command. `starship module character` receives no previous `--status` value through this path, so the transient character may always render with the success color.

## Configuration Settings

### History
- Format: SQLite
- Max size: 1,000,000 entries
- Sync on enter: Enabled
- Isolation: Disabled

### UI
- Banner: Disabled
- Error style: Fancy
- Edit mode: Readline-compatible (Nushell `emacs` mode)
- Kitty protocol: Enabled
- Bracketed paste: Enabled

### Completions
- Case sensitive: No
- Algorithm: Prefix
- External completer: Carapace (if available)

## Migration from Zsh

This configuration replaces the previous Zsh setup. Key changes:

1. **No .zshenv/.zshrc** - Nushell uses `env.nu` and `config.nu`
2. **No .aliases** - Aliases are `export def` commands in `03-aliases.nu`
3. **No .functions** - Functions are `export def` in `04-functions.nu`
4. **Module system** - Uses Nushell's module system instead of shell sourcing

## Local Overrides

Use `~/.config/nushell/local.nu` for machine-specific settings.
Home Manager activation auto-creates this file as empty if missing.
Add overrides as needed:

```nushell
# ~/.config/nushell/local.nu
$env.MY_LOCAL_VAR = "value"
alias mylocal = echo "local alias"
```

Security-sensitive values should live here. In particular, `OLLAMA_ORIGINS` is intentionally not set in `autoload/01-env.nu`; set a specific browser extension UUID in `local.nu` when needed.

`autoload/08-local.nu` automatically sources this file after all managed startup files.

## Script Language Policy

Use Nushell by default for small dotfiles-owned scripts that run after Nushell is available, especially interactive and local automation.
This avoids adding a separate runtime or compilation step solely for small tasks and keeps scripts aligned with the managed shell.

Use Bash when a script must run during bootstrap before Nushell is available or when its caller explicitly requires Bash or POSIX shell semantics.
Do not choose Bash merely from habit.

Use TypeScript with Bun when its language features, ecosystem, or tooling provide a concrete benefit that justifies the added runtime and tooling cost.
Skill-scoped helpers follow the repository's existing TypeScript and Bun rule.

Use Rust for independently packaged or reusable tools when performance, distribution, or maintenance benefits outweigh the total build and deployment cost.
Do not add a compiled tool solely to replace a small Nushell script.

Keep Nix and Home Manager activation lightweight by avoiding expensive work and runtime installation during activation.
Judge changes by their total evaluation, build, deployment, and activation cost, not only their runtime.

## References

- [Nushell Book](https://www.nushell.sh/book/)
- [Nushell Cookbook](https://www.nushell.sh/cookbook/)
