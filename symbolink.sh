#!/usr/bin/env bash
set -euo pipefail

DOTFILES="$HOME/dotfiles"

# link <source> <target> [sudo]
link() {
    local src="$1" dst="$2" run="${3:-}"

    if [[ ! -e "$src" ]]; then
        echo "Skip: source not found: $src" >&2
        return
    fi

    $run mkdir -p "$(dirname "$dst")"
    $run ln -sfn "$src" "$dst"
    echo "Linked: $dst -> $src"
}

link_local_bin() {
    link "$DOTFILES/.dotfiles/.local/bin/tmux-sessionizer" "$HOME/.local/bin/tmux-sessionizer"
    link "$DOTFILES/.dotfiles/.local/bin/tmux-dired" "$HOME/.local/bin/tmux-dired"
    link "$DOTFILES/.dotfiles/.local/bin/pvm" "$HOME/.local/bin/pvm"
}

init_local_zsh() {
    local f="$DOTFILES/.dotfiles/.local.zsh"
    [[ -e "$f" ]] && return
cat > "$f" <<'EOF'
export WORKING_DIR="$HOME $HOME/.config"
EOF
    echo "Created: $f"
}

link_dotfile() {
    local f
    init_local_zsh
    for f in .zshrc .tmux.conf .ideavimrc .local.zsh .vimrc; do
        link "$DOTFILES/.dotfiles/$f" "$HOME/$f"
    done
}

link_yazi() {
    link "$DOTFILES/.dotfiles/yazi/theme.toml" "$HOME/.config/yazi/theme.toml"
    link "$DOTFILES/.dotfiles/yazi/keymap.toml" "$HOME/.config/yazi/keymap.toml"
}

link_fd() {
    link "$(which fdfind)" "$HOME/.local/bin/fd"
}

# Every plugin checkout in ~/code/lua/nvim_plugin (cloned by installation.sh's
# nvim_plugin step) -> nvim's pack start dir, so it loads automatically
link_nvim_plugin() {
    local dir
    for dir in "$HOME"/code/lua/nvim_plugin/*/; do
        [[ -d "$dir" ]] || continue
        dir="${dir%/}"
        link "$dir" "$HOME/.local/share/nvim/site/pack/plugin/start/$(basename "$dir")"
    done
}

main() {
    link_local_bin
    link_dotfile
    link_yazi
    link_fd
    link_nvim_plugin
}

main "$@"
