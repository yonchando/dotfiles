#!/usr/bin/env bash
set -eo pipefail   # no "-u" here: nvm.sh breaks with "set -u"

install_packages() {
    sudo apt update
    sudo apt install -y curl tmux zsh ripgrep xclip build-essential libglib2.0-bin trash-cli fd-find zip unzip

    # Neovim build prerequisites
    sudo apt install -y ninja-build gettext cmake
}

LOCAL_ZSH="$HOME/dotfiles/.dotfiles/.local.zsh"

# Config variables in .local.zsh that install steps read
LOCAL_ZSH_VARS=(WORKING_DIR PHP_VERSIONS NVIM_PLUGINS PROJECT_PATH)

# Append 'export <NAME>=""' to .local.zsh if it isn't there (never overwrites)
ensure_local_zsh_var() {
    local name="$1"
    touch "$LOCAL_ZSH"
    if ! grep -q "^export ${name}=" "$LOCAL_ZSH"; then
        echo "export ${name}=\"\"" >> "$LOCAL_ZSH"
        echo "Added empty ${name} to $LOCAL_ZSH"
    fi
}

# Print the value of <NAME> from .local.zsh (falls back to the env var)
read_local_zsh_var() {
    local name="$1" value=""
    if [[ -f "$LOCAL_ZSH" ]] && command -v zsh >/dev/null 2>&1; then
        value="$(zsh -c 'source "$1" >/dev/null 2>&1; print -r -- "${(P)2}"' _ "$LOCAL_ZSH" "$name")"
    fi
    printf '%s' "${value:-${!name:-}}"
}

warn_empty_var() {
    echo "Warning: $1 is empty in $LOCAL_ZSH, skipping $2" >&2
}

set_default_shell() {
    local zsh_path name
    zsh_path="$(command -v zsh)"
    if [[ "$SHELL" != "$zsh_path" ]]; then
        chsh -s "$zsh_path"
    fi

    for name in "${LOCAL_ZSH_VARS[@]}"; do
        ensure_local_zsh_var "$name"
    done
}

install_python() {
    sudo apt install -y python3 python3-pip python3-venv
    python3 --version

    # uv provides older Pythons (e.g. python3.13 in ~/.local/bin) for tools
    # that don't support the distro's python3 yet; Mason picks them up by name
    export PATH="$HOME/.local/bin:$PATH"
    if ! command -v uv >/dev/null 2>&1; then
        # .zshrc already adds ~/.local/bin to PATH; don't let the installer edit it
        curl -LsSf https://astral.sh/uv/install.sh | env UV_NO_MODIFY_PATH=1 sh
    fi
    uv python install 3.13
    python3.13 --version
}

install_rust() {
    if ! command -v rustup >/dev/null 2>&1 && [[ ! -x "$HOME/.cargo/bin/rustup" ]]; then
        curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y
    fi
    . "$HOME/.cargo/env"
    rustc --version
}

install_exa() {
    # cargo may not be on PATH yet when this runs without install_rust
    [[ -f "$HOME/.cargo/env" ]] && . "$HOME/.cargo/env"
    if ! command -v cargo >/dev/null 2>&1; then
        echo "Skip exa: cargo not found (run './setup.sh rust' first)" >&2
        return
    fi
    if ! command -v exa >/dev/null 2>&1; then
        cargo install exa
    fi
    exa --version
}

install_tree_sitter() {
    # cargo may not be on PATH yet when this runs without install_rust
    [[ -f "$HOME/.cargo/env" ]] && . "$HOME/.cargo/env"
    if ! command -v cargo >/dev/null 2>&1; then
        echo "Skip tree-sitter: cargo not found (run './setup.sh rust' first)" >&2
        return
    fi

    # Check the cargo path: an npm copy may also be on PATH
    if [[ ! -x "$HOME/.cargo/bin/tree-sitter" ]]; then
        # bindgen (build dependency) needs libclang
        sudo apt install -y libclang-dev
        cargo install --locked tree-sitter-cli
    fi

    # Older setups installed it with npm, which comes before ~/.cargo/bin in PATH.
    # Each nvm node version has its own global packages, so clean all of them.
    local pkg prefix
    for pkg in "$HOME"/.nvm/versions/node/*/lib/node_modules/tree-sitter-cli; do
        [[ -d "$pkg" ]] || continue
        prefix="${pkg%/lib/node_modules/tree-sitter-cli}"
        PATH="$prefix/bin:$PATH" npm uninstall -g --prefix "$prefix" tree-sitter-cli
    done
    # npm installed outside nvm
    if command -v npm >/dev/null 2>&1 && npm ls -g tree-sitter-cli >/dev/null 2>&1; then
        npm uninstall -g tree-sitter-cli
    fi

    "$HOME/.cargo/bin/tree-sitter" --version
}

install_go() {
    local arch version current

    # Detect CPU type
    case "$(uname -m)" in
        x86_64)  arch="amd64" ;;
        aarch64) arch="arm64" ;;
        *) echo "Unsupported arch: $(uname -m)" >&2; return 1 ;;
    esac

    # Latest version, e.g. "go1.23.2"
    version="$(curl -fsSL "https://go.dev/VERSION?m=text" | head -n1)"

    # Version installed now (empty if none)
    if [[ -x /usr/local/go/bin/go ]]; then
        current="$(/usr/local/go/bin/go version | awk '{print $3}')"
    fi

    if [[ "$current" != "$version" ]]; then
        echo "Installing $version ..."
        curl -fsSL "https://go.dev/dl/${version}.linux-${arch}.tar.gz" -o /tmp/go.tar.gz
        sudo rm -rf /usr/local/go
        sudo tar -C /usr/local -xzf /tmp/go.tar.gz
        rm /tmp/go.tar.gz
    fi

    export PATH="$PATH:/usr/local/go/bin:$HOME/go/bin"
    go version
}

# Replace the line matching <pattern> in .local.zsh with <line> (append if absent)
set_local_zsh() {
    local pattern="$1" line="$2" file="$HOME/dotfiles/.dotfiles/.local.zsh"
    touch "$file"
    if grep -q "$pattern" "$file"; then
        local tmp; tmp="$(mktemp)"
        awk -v p="$pattern" -v l="$line" '$0 ~ p { print l; next } { print }' "$file" > "$tmp"
        cat "$tmp" > "$file" && rm "$tmp"
    else
        echo "$line" >> "$file"
    fi
}

# JAVA_VERSION: OpenJDK major version from apt (e.g. 21, 25)
install_java() {
    local version="${JAVA_VERSION:-25}" java_home
    if ! apt-cache show "openjdk-${version}-jdk" >/dev/null 2>&1; then
        echo "openjdk-${version}-jdk is not available in apt" >&2
        return 1
    fi
    # -source provides lib/src.zip, so editors can jump into JDK classes
    sudo apt install -y "openjdk-${version}-jdk" "openjdk-${version}-source"

    java_home="/usr/lib/jvm/java-${version}-openjdk-$(dpkg --print-architecture)"

    # .zshrc sets JAVA_HOME=/usr/lib/jvm/default; point it at this JDK
    if [[ -d /usr/lib/jvm/default && ! -L /usr/lib/jvm/default ]]; then
        echo "/usr/lib/jvm/default is a real directory; not replacing it" >&2
        return 1
    fi
    sudo ln -sfn "$java_home" /usr/lib/jvm/default
    # /usr/bin/java follows update-alternatives, which may pick another JDK
    set_local_zsh '^export PATH=.*JAVA_HOME' 'export PATH="$JAVA_HOME/bin:$PATH"'

    /usr/lib/jvm/default/bin/java -version
}

# MAVEN_VERSION: Apache Maven release (e.g. 3.10.3), extracted into /opt
install_maven() {
    local version="${MAVEN_VERSION:-3.10.3}"
    local name="apache-maven-${version}"
    local tarball="${name}-bin.tar.gz"
    local path="maven/maven-${version%%.*}/${version}/binaries/${tarball}"

    if [[ ! -x "/opt/${name}/bin/mvn" ]]; then
        echo "Installing Maven ${version} ..."
        # dlcdn only hosts current releases; older ones live in the archive
        curl -fsSL "https://dlcdn.apache.org/${path}" -o "/tmp/${tarball}" \
            || curl -fsSL "https://archive.apache.org/dist/${path}" -o "/tmp/${tarball}"
        sudo tar -C /opt -xzf "/tmp/${tarball}"
        rm "/tmp/${tarball}"
    fi

    set_local_zsh '^export PATH=.*apache-maven-' "export PATH=\"/opt/${name}/bin:\$PATH\""

    "/opt/${name}/bin/mvn" -version
}

install_nginx() {
    sudo apt install -y nginx
    nginx -v
}

# PHP_VERSIONS in .local.zsh (e.g. "8.4 8.3"): installed side by side from the
# ondrej/php PPA; the first one becomes the default php (via pvm)
install_php() {
    local versions v first="" pkg
    local -a pkgs

    versions="$(read_local_zsh_var PHP_VERSIONS)"
    if [[ -z "$versions" ]]; then
        warn_empty_var PHP_VERSIONS php
        return
    fi

    if ! compgen -G "/etc/apt/sources.list.d/*ondrej*" >/dev/null; then
        sudo apt install -y software-properties-common
        sudo add-apt-repository -y ppa:ondrej/php
        sudo apt update
    fi

    for v in $versions; do
        if ! apt-cache show "php${v}-cli" >/dev/null 2>&1; then
            echo "Warning: php${v}-cli is not available in apt, skipping PHP ${v}" >&2
            continue
        fi
        pkgs=()
        for pkg in cli fpm common mbstring xml curl zip mysql pgsql sqlite3 bcmath intl gd redis; do
            pkgs+=("php${v}-${pkg}")
        done
        sudo apt install -y "${pkgs[@]}"
        [[ -z "$first" ]] && first="$v"
    done

    if [[ -z "$first" ]]; then
        echo "No PHP version from PHP_VERSIONS could be installed" >&2
        return 1
    fi

    "$HOME/dotfiles/.dotfiles/.local/bin/pvm" use "$first"

    if [[ ! -x "$HOME/.local/bin/composer" ]]; then
        local tmp expected actual
        tmp="$(mktemp -d)"
        curl -fsSL https://getcomposer.org/installer -o "$tmp/composer-setup.php"
        expected="$(curl -fsSL https://composer.github.io/installer.sig)"
        actual="$(sha384sum "$tmp/composer-setup.php" | awk '{print $1}')"
        if [[ "$expected" != "$actual" ]]; then
            echo "Composer installer checksum mismatch" >&2
            rm -rf "$tmp"
            return 1
        fi
        mkdir -p "$HOME/.local/bin"
        php "$tmp/composer-setup.php" --quiet --install-dir="$HOME/.local/bin" --filename=composer
        rm -rf "$tmp"
    fi

    php -v | head -n1
    "$HOME/.local/bin/composer" --version
}

install_node() {
    export NVM_DIR="$HOME/.nvm"

    if [[ ! -d "$NVM_DIR" ]]; then
        git clone https://github.com/nvm-sh/nvm.git "$NVM_DIR"
        (
            cd "$NVM_DIR"
            git checkout "$(git describe --abbrev=0 --tags --match "v[0-9]*" "$(git rev-list --tags --max-count=1)")"
        )
    fi

    . "$NVM_DIR/nvm.sh"
    nvm install --lts
    node --version
}

install_neovim() {
    local src="$HOME/neovim"

    if command -v nvim >/dev/null 2>&1; then
        nvim --version | head -n1
        return
    fi

    if [[ ! -d "$src" ]]; then
        git clone --depth=1 https://github.com/neovim/neovim.git "$src"
    fi

    (
        cd "$src"
        git fetch --tags --force
        git checkout stable
        make distclean
        # Clean PATH: Windows entries leaked in by WSL can break the build
        PATH="/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin" \
            make CMAKE_BUILD_TYPE=Release
        # Package as .deb so it can be removed cleanly with "sudo apt remove neovim"
        cd build
        cpack -G DEB
        sudo dpkg -i nvim-linux-*.deb
    )

    nvim --version | head -n1
}

# Own plugins (NVIM_PLUGINS in .local.zsh): clone or update in ~/code/lua/nvim_plugin
# (symbolink.sh's link_nvim_plugin links them into nvim's pack start dir)
install_nvim_plugin() {
    local root="$HOME/code/lua/nvim_plugin"
    local plugins name

    plugins="$(read_local_zsh_var NVIM_PLUGINS)"
    if [[ -z "$plugins" ]]; then
        warn_empty_var NVIM_PLUGINS nvim_plugin
        return
    fi

    mkdir -p "$root"
    for name in $plugins; do
        if [[ ! -d "$root/$name" ]]; then
            git clone "git@github.com:yonchando/${name}.git" "$root/$name"
        elif ! git -C "$root/$name" pull --ff-only; then
            echo "warning: could not update $name, skipping" >&2
        fi
    done
}

install_tmux_plugin() {
    if [[ ! -d "$HOME/.tmux/plugins/tpm" ]]; then
        git clone https://github.com/tmux-plugins/tpm "$HOME/.tmux/plugins/tpm"
    fi
}

install_fzf() {
    local dir="$HOME/.fzf"

    if [[ ! -d "$dir" ]]; then
        git clone --depth 1 https://github.com/junegunn/fzf.git "$dir"
    else
        git -C "$dir" pull --ff-only
    fi

    # Distro fzf is older and /usr/bin comes before ~/.fzf/bin in PATH
    if dpkg -s fzf >/dev/null 2>&1; then
        sudo apt remove -y fzf
    fi

    # Downloads the latest binary into ~/.fzf/bin and writes ~/.fzf.zsh
    # (.zshrc already sources it, so don't let the installer edit rc files)
    "$dir/install" --key-bindings --completion --no-update-rc --no-bash --no-fish

    "$dir/bin/fzf" --version
}

# Step name -> function, in install order (used when no args are given)
STEPS=(
    packages:install_packages
    shell:set_default_shell
    python:install_python
    rust:install_rust
    exa:install_exa
    tree_sitter:install_tree_sitter
    go:install_go
    java:install_java
    maven:install_maven
    nginx:install_nginx
    php:install_php
    node:install_node
    neovim:install_neovim
    nvim_plugin:install_nvim_plugin
    tmux:install_tmux_plugin
    fzf:install_fzf
)

usage() {
    echo "Usage: $0 [-h|--help] [step...]"
    echo "Steps (default: all): ${STEPS[*]%%:*}"
}

main() {
    local step entry fn
    local -a fns=()

    if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
        usage
        return
    fi

    if (( $# == 0 )); then
        for entry in "${STEPS[@]}"; do fns+=("${entry#*:}"); done
    else
        for step in "$@"; do
            fn=""
            for entry in "${STEPS[@]}"; do
                [[ "${entry%%:*}" == "$step" ]] && fn="${entry#*:}"
            done
            if [[ -z "$fn" ]]; then
                echo "Unknown step: $step (see $0 --help)" >&2
                return 1
            fi
            fns+=("$fn")
        done
    fi

    for fn in "${fns[@]}"; do
        "$fn"
    done
}

main "$@"
