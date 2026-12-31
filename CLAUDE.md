# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

Personal dotfiles, expected to be cloned at `~/dotfiles` (scripts hardcode `$HOME/dotfiles`). There is no build, lint, or test suite; "running" the repo means executing the setup scripts.

## Branches

- `arch_linux` — full Arch Linux / Hyprland desktop setup (hypr Lua modules, waybar, rofi, swaync, kitty, ghostty, nvim, keyd, PowerShell profiles).
- `main` — slimmed-down Ubuntu/Debian (apt-based, used under WSL2) setup. Desktop/Wayland configs and nvim are removed here; only shell, tmux, and editor rc files remain.

Check which branch you're on before editing: a config that exists on `arch_linux` may be intentionally absent on `main`.

Don't create a new branch for changes: commit directly on the checked-out branch (`main` or `arch_linux`).

## Setup commands

```bash
./setup.sh           # runs installation.sh then symbolink.sh
./setup.sh node go   # only the named install steps (no symlinking)
./setup.sh --link    # symlinks only (same as ./symbolink.sh; -l for short)
./setup.sh --help    # usage + list of step names (-h for short)
# setup.sh uses ./-relative paths: run it from the repo root
./installation.sh    # packages + toolchains only (also accepts step names)
./symbolink.sh       # symlinks only (safe to re-run)
```

`setup.sh` `source`s the other two, so each script's `main "$@"` runs in the same shell. `installation.sh` deliberately uses `set -eo pipefail` without `-u` because `nvm.sh` breaks under `set -u`.

## Architecture

- **`installation.sh`** — one `install_*` function per tool, registered in the `STEPS` array (`name:function`, in run order) that `main()` iterates; with args, only the named steps run. Each is idempotent (checks for an existing install first). Installs apt packages (incl. `xclip` for tmux copy-mode, `libglib2.0-bin` for `gio trash`, `trash-cli`, and `fd-find`), sets zsh as login shell (that step also appends empty `export NAME=""` placeholders to `.local.zsh` for each config var in `LOCAL_ZSH_VARS` — `WORKING_DIR`, `NVIM_PLUGINS`, `PROJECT_PATH` — without overwriting; steps reading an empty one warn and skip), Python 3 (`python3`, `pip`, `venv` via apt, plus `uv` and a uv-managed `python3.13` in `~/.local/bin` for tools like Mason packages that reject the distro's newer Python), rustup, `exa` via `cargo install` (so it must run after `install_rust`), `tree-sitter-cli` (`tree_sitter`: also via `cargo install`, so after `install_rust` too; installs `libclang-dev` from apt for the build and removes older npm-installed copies from every nvm node version, which would shadow `~/.cargo/bin`), Go (official tarball into `/usr/local/go`), Java (`openjdk-$JAVA_VERSION-jdk` plus `openjdk-$JAVA_VERSION-source`, which provides `lib/src.zip` for editors, via apt, default 25; e.g. `JAVA_VERSION=21 ./setup.sh java`; symlinks `/usr/lib/jvm/default` → that JDK, which is the `JAVA_HOME` set in `.zshrc`), Maven (`apache-maven-$MAVEN_VERSION-bin.tar.gz` from apache.org extracted to `/opt/apache-maven-<ver>`, default 3.10.3; e.g. `MAVEN_VERSION=3.9.11 ./setup.sh maven`) — both write their `PATH` lines into `.dotfiles/.local.zsh` via `set_local_zsh`, replacing the previous version's line on re-run, nginx (apt), nvm + LTS node, Neovim (built from the `stable` tag in `~/.local/src/neovim`, packaged with `cpack -G DEB` and installed via `dpkg -i`, so `apt remove neovim` uninstalls it; skipped if `nvim` is already on PATH), the user's own Neovim plugins (`nvim_plugin`: each repo in `NVIM_PLUGINS`, read from `.dotfiles/.local.zsh` via a `zsh -c` subshell, is cloned over SSH from github.com/yonchando into `~/code/lua/nvim_plugin/`; existing clones are updated with `git pull --ff-only`; a failed pull warns and continues), tmux TPM, and fzf (latest from git into `~/.fzf`, which generates the `~/.fzf.zsh` that `.zshrc` sources; removes the older apt `fzf` if present).
- **`symbolink.sh`** — a single `link <src> <dst> [sudo]` helper (`ln -sfn`, creates parent dirs, skips missing sources with a warning). To add a new dotfile, add it to the loop in `link_dotfile` or add a new `link_*` function and call it from `main`. `link_fd` links Debian's `fdfind` to `~/.local/bin/fd` (scripts call `fd`), so it only works after the `packages` step. `link_nvim_plugin` links every directory in `~/code/lua/nvim_plugin/` (not just the `NVIM_PLUGINS` ones) into `~/.local/share/nvim/site/pack/plugin/start/`.
- **`.dotfiles/`** — files that get symlinked into `$HOME` (`.zshrc`, `.tmux.conf`, `.ideavimrc`, `.local.zsh`), plus `.local/bin/tmux-sessionizer` and `.local/bin/pvm` → `~/.local/bin/`. PHP is not a setup step: `pvm install <ver>` (e.g. `8.4`) installs it with fpm + the Laravel extensions in `PHP_PKGS` from the packages.sury.org/php apt repo (the first run adds its keyring package and `/etc/apt/sources.list.d/php.sources`); it keeps the current default `php` (the first version installed becomes the default) and installs composer to `~/.local/bin` if missing. `pvm list|current|use <ver>` switches the default `php` (and `phar`, `php-config`, `phpize`) with `update-alternatives`. `pvm generate [--php <ver>] [--root <dir>]` serves every project under the `PROJECT_PATH` roots (folders with `composer.json`, `index.php` or `public/index.php`) through nginx as `<dirname>.test`, and `pvm generate link` serves only the current directory (`pvm generate unlink` removes the current directory's site, and `pvm generate remove` removes every site whose web root is under a `PROJECT_PATH` root; only sites whose nginx config starts with `# generated by pvm generate` are touched. Removal deletes the config and its `127.0.0.1 <name>.test` lines: anywhere in `/etc/hosts`, only inside the PVM block in the Windows hosts file; php-fpm pools are kept), in the Valet style: it writes `/etc/nginx/sites-{available,enabled}/<name>.test` and a php-fpm pool running as `$USER` (`/etc/php/<ver>/fpm/pool.d/pvm-$USER.conf`, socket `/run/php/pvm-<ver>-$USER.sock`). The PHP version comes from composer.json `require.php` (else the current default) and the web root is `public/` if it exists. Sites are HTTPS only (port 80 returns a 301 to https, 443 uses `http2`): `generate` creates a local CA once in `~/.config/pvm/ca` with openssl, trusts it in Linux (`/usr/local/share/ca-certificates` + `update-ca-certificates`) and in the Windows CurrentUser Root store via `powershell.exe Import-Certificate` (no admin, but Windows shows a Security Warning dialog to accept; every run checks the store by the CA's SHA1 thumbprint and retries, printing the PowerShell command if it's still missing), and signs a 397-day `<name>.test` cert per site in `~/.config/pvm/certs` (reissued when missing, expiring within 30 days, or not signed by the current CA; deleted with the site). It adds missing `127.0.0.1 <name>.test` lines to `/etc/hosts` and the Windows hosts file, inside a `# PVM generated Hosts. Do not change.` … `# End PVM generated Hosts` block (new lines go just above the end marker; the block is created if missing; CRLF is kept). If Windows denies the write, it prints a warning (to stderr) with a PowerShell one-liner that does the same insert, plus an `icacls ... /grant` command that makes the file writable for later runs; both are for an Administrator PowerShell.

### Shell / tmux wiring

- `.zshrc` uses **zinit** (auto-cloned on first shell start) for the starship prompt (binary fetched from GitHub releases), the OMZ `key-bindings` snippet, and zsh plugins — not a full oh-my-zsh install. Git/ls aliases that used to come from OMZ are defined in `.aliases.zsh`.
- `.zshrc` sources `.aliases.zsh` and `.config.zsh` directly from `~/dotfiles/.dotfiles/` (they are not symlinked), and optionally a machine-local, untracked `~/.local.zsh` (symlinked from the gitignored `.dotfiles/.local.zsh`; sets `WORKING_DIR`, `NVIM_PLUGINS` and `PROJECT_PATH`).
- `WORKING_DIR` (set in `.local.zsh`) is the space-separated list of roots that `tmux-sessionizer` searches with `fd` + `fzf`; it's bound to `cw` in the shell and `prefix f` in tmux (prefix is `C-a`). Inside the picker, `ctrl-r` reloads the `WORKING_DIR` roots (re-read from `~/.local.zsh`, so edits apply without restarting tmux) and `ctrl-f` descends into the highlighted directory.
- tmux plugins are managed by TPM (`~/.tmux/plugins/tpm`); install them with `prefix I`.
