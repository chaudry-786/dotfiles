# shellcheck shell=bash
# Install steps. Each step <name> has:
#   missing_<name>   prints what is not installed yet (one per line), nothing if done
#   install_<name>   installs only what is missing, then relinks
#   relink_<name>    (optional) links/copies config files, run on every run

LINUX_APT_PACKAGES=(curl git bat xclip g++ gawk build-essential unzip ripgrep git-delta fontconfig python3-venv)
PYENV_BUILD_DEPS=(build-essential libbz2-dev libffi-dev liblzma-dev libncurses-dev libreadline-dev libsqlite3-dev
    libssl-dev libxml2-dev libxmlsec1-dev llvm make tk-dev wget xz-utils zlib1g-dev)
# node (nvm), python (pyenv) and neovim (stable) are installed the same way as on Linux
MAC_BREW_PACKAGES=(curl git wget jq bat ripgrep git-delta lazygit eza tmux ncurses)
# what pyenv needs to build python on macOS
MAC_PYENV_BUILD_DEPS=(openssl readline sqlite3 xz zlib tcl-tk@8 pkgconf)
PYTHON_VERSION=3.11.5
NERD_FONT_NAME="JetBrainsMonoNL Nerd Font"

brew_missing() {
    local p
    for p in "$@"; do
        brew list "$p" >/dev/null 2>&1 || echo "$p"
    done
}

apt_missing() {
    local p
    for p in $(printf '%s\n' "$@" | awk '!seen[$0]++'); do
        dpkg -s "$p" >/dev/null 2>&1 || echo "$p"
    done
}

pkg_install() {
    [ $# -gt 0 ] || return 0
    $APT install "$@"
}

git_clone_missing() {
    local repo_url=$1 destination=$2
    shift 2
    [ -d "$destination/.git" ] && return 0
    safe_git_clone "$repo_url" "$destination" "$@"
}

#------------------------------------------------
# base: tools every other step needs, and GNOME settings (Ubuntu desktop)
# or keyboard settings (macOS)
#------------------------------------------------
BASE_APT_PACKAGES=(curl git wget ca-certificates)
GNOME_APT_PACKAGES=(gnome-browser-connector gnome-tweaks)

gnome_desktop() {
    ! is_wsl && has gnome-shell && has gsettings
}

missing_base() {
    if [ "$machine" == "Mac" ]; then
        mac_capslock_ctrl_active || echo "caps lock -> ctrl"
        mac_window_shortcuts_set || echo "window shortcuts (option+Up/Down)"
        return 0
    fi
    apt_missing "${BASE_APT_PACKAGES[@]}"
    gnome_desktop && apt_missing "${GNOME_APT_PACKAGES[@]}"
    return 0
}

install_base() {
    if [ "$machine" == "Mac" ]; then
        relink_base
        return 0
    fi
    # shellcheck disable=SC2046
    pkg_install $(apt_missing "${BASE_APT_PACKAGES[@]}")
    # shellcheck disable=SC2046
    gnome_desktop && pkg_install $(apt_missing "${GNOME_APT_PACKAGES[@]}")
    relink_base
}

relink_base() {
    if [ "$machine" == "Mac" ]; then
        mac_capslock_ctrl
        mac_window_shortcuts
        return 0
    fi
    gnome_desktop || return 0

    # tip: list all commands:
    # gsettings list-keys org.gnome.desktop.wm.keybindings

    # SETUP KEYMAPPINGS
    #move between workspaces
    gsettings set org.gnome.desktop.wm.keybindings switch-to-workspace-right "['<Control>Right']"
    gsettings set org.gnome.desktop.wm.keybindings switch-to-workspace-left "['<Control>Left']"

    # maximise and unmaximize window with window+up and dow arros
    # gsettings set org.gnome.desktop.wm.keybindings maximize "['<Super>Up']"
    # gsettings set org.gnome.desktop.wm.keybindings  unmaximize "['<Super>Down']"

    #map caps to ctrl
    gsettings set org.gnome.desktop.input-sources xkb-options "['ctrl:nocaps']"
}

# caps lock -> left ctrl on every keyboard, like GNOME's ctrl:nocaps.
# hidutil applies it now; a LaunchAgent applies it again at every login.
MAC_CAPSLOCK_AGENT="$HOME/Library/LaunchAgents/com.dotfiles.capslock-ctrl.plist"
MAC_CAPSLOCK_MAPPING='{"UserKeyMapping":[{"HIDKeyboardModifierMappingSrc":0x700000039,"HIDKeyboardModifierMappingDst":0x7000000E0}]}'

mac_capslock_ctrl_active() {
    [ -f "$MAC_CAPSLOCK_AGENT" ] && hidutil property --get UserKeyMapping 2>/dev/null | grep -q 30064771129
}

mac_capslock_ctrl() {
    mkdir -p "$(dirname "$MAC_CAPSLOCK_AGENT")"
    cat > "$MAC_CAPSLOCK_AGENT" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>com.dotfiles.capslock-ctrl</string>
    <key>ProgramArguments</key>
    <array>
        <string>/usr/bin/hidutil</string>
        <string>property</string>
        <string>--set</string>
        <string>$MAC_CAPSLOCK_MAPPING</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
</dict>
</plist>
EOF
    hidutil property --set "$MAC_CAPSLOCK_MAPPING" >/dev/null
}

# Shortcuts for macOS's own window tiling menu items (every app with a Window menu).
# ctrl+opt+shift+cmd+Up/Down clashes with nothing; Karabiner sends it for option+Up/Down
# (Up: fill the screen, Down: back to the previous size, then F19: out of full screen).
# Apps read these when they start.
mac_window_shortcuts_set() {
    defaults read -g NSUserKeyEquivalents 2>/dev/null | grep -q '"Exit Full Screen"' &&
        [ "$(defaults read com.apple.dock autohide 2>/dev/null)" == 1 ]
}

mac_window_shortcuts() {
    defaults write -g NSUserKeyEquivalents -dict-add "Fill" '@~^$↑'
    defaults write -g NSUserKeyEquivalents -dict-add "Return to Previous Size" '@~^$↓'
    # Exit Full Screen gets its own key (two items can't share one): Karabiner sends both
    # for option+Down, the menu item that is active takes its key. \UF716 is F19.
    defaults write -g NSUserKeyEquivalents -dict-add "Exit Full Screen" '@~^$\UF716'
    # hide the Dock, so Fill covers the whole screen below the menu bar
    if [ "$(defaults read com.apple.dock autohide 2>/dev/null)" != 1 ]; then
        defaults write com.apple.dock autohide -bool true
        killall Dock 2>/dev/null || true
    fi
}

#------------------------------------------------
# zsh
#------------------------------------------------
missing_zsh() {
    has zsh || echo "zsh"
    if has zsh && [ "$machine" == "Linux" ] && [ "$(getent passwd "$(id -un)" | cut -d: -f7)" != "$(command -v zsh)" ]; then
        echo "zsh as login shell"
    fi
    [ -d ~/.oh-my-zsh ] || echo "oh-my-zsh"
    [ -d "$ZSH_CUSTOM/plugins/zsh-autosuggestions" ] || echo "zsh-autosuggestions"
    [ -d "$ZSH_CUSTOM/plugins/zsh-syntax-highlighting" ] || echo "zsh-syntax-highlighting"
    [ -d "$ZSH_CUSTOM/themes/powerlevel10k" ] || echo "powerlevel10k"
    [ -x ~/.fzf/bin/fzf ] || echo "fzf"
    [ -d ~/.fzf-tab ] || echo "fzf-tab"
    has zoxide || [ -x ~/.local/bin/zoxide ] || echo "zoxide"
}

install_zsh() {
    has zsh || pkg_install zsh
    if [ "$machine" == "Linux" ] && [ "$(getent passwd "$(id -un)" | cut -d: -f7)" != "$(command -v zsh)" ]; then
        sudo chsh -s "$(command -v zsh)" "$(id -un)"
    fi

    # KEEP_ZSHRC: don't let the installer replace ~/.zshrc (it's linked below)
    if [ ! -d ~/.oh-my-zsh ]; then
        RUNZSH=no KEEP_ZSHRC=yes sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended
    fi

    # auto suggestion plugin
    git_clone_missing "https://github.com/zsh-users/zsh-autosuggestions" "$ZSH_CUSTOM/plugins/zsh-autosuggestions"
    # command line syntax highlighting
    git_clone_missing "https://github.com/zsh-users/zsh-syntax-highlighting.git" "$ZSH_CUSTOM/plugins/zsh-syntax-highlighting"
    #download p10k theme
    git_clone_missing "https://github.com/romkatv/powerlevel10k.git" "$ZSH_CUSTOM/themes/powerlevel10k" --depth 1

    # fzf download and setup (.zshrc already sources ~/.fzf.zsh)
    git_clone_missing "https://github.com/junegunn/fzf.git" "$HOME/.fzf" --depth 1
    ~/.fzf/install --key-bindings --completion --no-update-rc --no-bash --no-fish

    #fzf-tab (replaces zsh default tab completion with fuzzy finder)
    git_clone_missing "https://github.com/Aloxaf/fzf-tab.git" "$HOME/.fzf-tab"
    #sourced in ~/.zshrc

    #zoxide
    if ! [ -x ~/.local/bin/zoxide ] && ! has zoxide; then
        install_zoxide
    fi

    relink_zsh
}

install_zoxide() {
    # installs into ~/.local/bin (in PATH through .zshrc)
    curl -sS https://raw.githubusercontent.com/ajeetdsouza/zoxide/main/install.sh | bash
    [ "$machine" == "Linux" ] && sudo ln -sf "$HOME/.local/bin/zoxide" /usr/bin/zoxide
    return 0
}

relink_zsh() {
    ln -sf "$DOTFILES/zsh/.zshrc" ~/.zshrc
    ln -sf "$DOTFILES/zsh/.p10k.zsh" ~/.p10k.zsh
    #pytest autocompletion
    ln -sf "$DOTFILES/zsh/completion_pytest.zsh" ~/.completion_pytest.zsh
}

#------------------------------------------------
# packages
#------------------------------------------------
missing_packages() {
    if [ "$machine" == "Mac" ]; then
        brew_missing "${MAC_BREW_PACKAGES[@]}" "${MAC_PYENV_BUILD_DEPS[@]}"
    else
        apt_missing "${LINUX_APT_PACKAGES[@]}" "${PYENV_BUILD_DEPS[@]}"
    fi
    load_tool_env
    [ -s ~/.nvm/nvm.sh ] || echo "nvm"
    has node || echo "node"
    has tree-sitter || echo "tree-sitter-cli"
    [ -d ~/.pyenv ] || echo "pyenv"
    { has pyenv && pyenv versions --bare | grep -qx "$PYTHON_VERSION"; } || echo "python $PYTHON_VERSION"
    # on macOS lazygit and eza (the maintained fork of exa) come from brew
    [ "$machine" == "Mac" ] && return 0
    has lazygit || echo "lazygit"
    has exa || echo "exa"
}

install_packages() {
    if [ "$machine" == "Mac" ]; then
        # shellcheck disable=SC2046
        pkg_install $(brew_missing "${MAC_BREW_PACKAGES[@]}" "${MAC_PYENV_BUILD_DEPS[@]}")
    else
        # shellcheck disable=SC2046
        pkg_install $(apt_missing "${LINUX_APT_PACKAGES[@]}" "${PYENV_BUILD_DEPS[@]}")
    fi

    # ubuntu names the bat binary batcat
    if has batcat && ! has bat; then
        mkdir -p ~/.local/bin
        ln -sf "$(command -v batcat)" ~/.local/bin/bat
    fi

    # node and npm installation
    load_tool_env
    [ -s ~/.nvm/nvm.sh ] || install_nvm
    has node || install_node
    has tree-sitter || npm install -g tree-sitter-cli

    # lazy git (brew on macOS)
    [ "$machine" == "Mac" ] || has lazygit || install_lazygit

    # pyenv
    [ -d ~/.pyenv ] || install_pyenv
    load_tool_env
    pyenv install --skip-existing -v "$PYTHON_VERSION"
    pyenv global "$PYTHON_VERSION"

    [ "$machine" == "Mac" ] || has exa || install_exa
}

install_nvm() {
    local tag
    tag=$(gh_latest_tag nvm-sh/nvm)
    # PROFILE=/dev/null: .zshrc already loads nvm, don't let the installer edit it
    curl -fsSL "https://raw.githubusercontent.com/nvm-sh/nvm/${tag:-master}/install.sh" | PROFILE=/dev/null bash
    load_tool_env
}

install_node() {
    load_tool_env
    nvm_run install --lts
    nvm_run alias default 'lts/*'
}

update_node() {
    load_tool_env
    nvm_run install --lts --reinstall-packages-from=current
    nvm_run alias default 'lts/*'
}

install_lazygit() {
    local version tmp
    version=$(gh_latest_tag jesseduffield/lazygit)
    [ -n "$version" ] || die "Could not find latest lazygit release"
    tmp=$(mktemp -d)
    curl -fLo "$tmp/lazygit.tar.gz" "https://github.com/jesseduffield/lazygit/releases/download/${version}/lazygit_${version#v}_Linux_x86_64.tar.gz"
    sudo tar xf "$tmp/lazygit.tar.gz" -C /usr/local/bin lazygit
    rm -rf "$tmp"
}

install_pyenv() {
    curl -fsSL https://github.com/pyenv/pyenv-installer/raw/master/bin/pyenv-installer | bash
    load_tool_env
}

install_exa() {
    local tmp
    tmp=$(mktemp -d)
    curl -fL -o "$tmp/exa.zip" https://github.com/ogham/exa/releases/download/v0.10.1/exa-linux-x86_64-v0.10.1.zip
    rm -rf "$HOME/exa_extracted"
    mkdir "$HOME/exa_extracted"
    unzip -q "$tmp/exa.zip" -d "$HOME/exa_extracted"
    sudo ln -sf "$HOME/exa_extracted/bin/exa" "/usr/bin/exa"
    rm -rf "$tmp"
}

#------------------------------------------------
# tmux
#------------------------------------------------
# plugins from the @plugin lines in .tmux.conf
tmux_plugins() {
    sed -nE "s|^set -g @plugin '[^/]+/([^']+)'.*|\1|p" "$DOTFILES/tmux/.tmux.conf"
}

missing_tmux() {
    has tmux || echo "tmux"
    ! tmux_terminfo_missing || echo "tmux-256color terminfo"
    local p
    for p in $(tmux_plugins); do
        [ -d ~/.tmux/plugins/"$p" ] || echo "tmux plugin $p"
    done
}

install_tmux() {
    has tmux || pkg_install tmux
    install_tmux_terminfo
    git_clone_missing "https://github.com/tmux-plugins/tpm" "$HOME/.tmux/plugins/tpm"
    relink_tmux
    # tpm needs a running tmux server that has loaded .tmux.conf
    tmux -L dotfiles-install new-session -d -s install 2>/dev/null || true
    TMUX_PLUGIN_MANAGER_PATH="$HOME/.tmux/plugins/" ~/.tmux/plugins/tpm/bin/install_plugins || warn "Could not install tmux plugins (press prefix + I in tmux)"
    tmux -L dotfiles-install kill-server 2>/dev/null || true
}

# .tmux.conf uses TERM=tmux-256color, which macOS's old ncurses doesn't know
# (less, htop, ... then complain). Compile it from brew's ncurses into ~/.terminfo.
tmux_terminfo_missing() {
    [ "$machine" == "Mac" ] && ! infocmp tmux-256color >/dev/null 2>&1
}

install_tmux_terminfo() {
    tmux_terminfo_missing || return 0
    local tmp ncurses
    ncurses="$(brew --prefix ncurses)"
    tmp=$(mktemp -d)
    "$ncurses/bin/infocmp" -x tmux-256color > "$tmp/tmux-256color.src"
    /usr/bin/tic -x -o "$HOME/.terminfo" "$tmp/tmux-256color.src"
    rm -rf "$tmp"
}

relink_tmux() {
    ln -sf "$DOTFILES/tmux/.tmux.conf" ~/.tmux.conf
}

#------------------------------------------------
# kitty (not on WSL, Windows Terminal is used there)
#------------------------------------------------
missing_kitty() {
    [ -x ~/.local/kitty.app/bin/kitty ] || [ -d /Applications/kitty.app ] || echo "kitty"
}

install_kitty() {
    install_kitty_app
    relink_kitty
}

install_kitty_app() {
    if [ "$machine" == "Mac" ]; then
        # the cask goes to /Applications and is updated by brew
        brew install --cask kitty
        return 0
    fi
    curl -L https://sw.kovidgoyal.net/kitty/installer.sh | sh /dev/stdin launch=n
    state_set kitty-version "$(curl -fsSL https://sw.kovidgoyal.net/kitty/current-version.txt)"
    [ "$machine" == "Linux" ] || return 0
    mkdir -p ~/.local/bin ~/.local/share/applications
    ln -sf ~/.local/kitty.app/bin/kitty ~/.local/bin/
    cp ~/.local/kitty.app/share/applications/kitty.desktop ~/.local/share/applications/
    sed -i "s|Icon=kitty|Icon=$HOME/.local/kitty.app/share/icons/hicolor/256x256/apps/kitty.png|g" ~/.local/share/applications/kitty*.desktop
    sed -i "s|Exec=kitty|Exec=$HOME/.local/kitty.app/bin/kitty|g" ~/.local/share/applications/kitty*.desktop
}

relink_kitty() {
    mkdir -p ~/.config/kitty
    local f
    for f in kitty.conf linux.conf macos.conf; do
        ln -sf "$DOTFILES/kitty/$f" ~/.config/kitty/$f
    done
}

#------------------------------------------------
# karabiner (macOS only): Windows-style shortcuts, see karabiner/karabiner.json
#------------------------------------------------
missing_karabiner() {
    [ -d /Applications/Karabiner-Elements.app ] || echo "Karabiner-Elements"
    [ "$(readlink ~/.config/karabiner)" == "$DOTFILES/karabiner" ] || echo "karabiner config link"
}

install_karabiner() {
    [ -d /Applications/Karabiner-Elements.app ] || brew install --cask karabiner-elements
    relink_karabiner
}

relink_karabiner() {
    # link the folder, not the file: Karabiner replaces karabiner.json when it saves
    if [ -e ~/.config/karabiner ] && [ ! -L ~/.config/karabiner ]; then
        mv ~/.config/karabiner ~/.config/karabiner.backup.$(date +%s)
    fi
    mkdir -p ~/.config
    ln -sfn "$DOTFILES/karabiner" ~/.config/karabiner
}

#------------------------------------------------
# vim
#------------------------------------------------
NVIM_DATA="${XDG_DATA_HOME:-$HOME/.local/share}/nvim"

missing_vim() {
    has nvim || echo "neovim"
    ~/vim_venv/bin/python -c "import pynvim, black" >/dev/null 2>&1 || echo "neovim python venv (~/vim_venv)"
    [ -d "$NVIM_DATA/lazy/lazy.nvim" ] || echo "neovim plugins"
}

install_vim() {
    has nvim || install_nvim
    ~/vim_venv/bin/python -c "import pynvim, black" >/dev/null 2>&1 || install_vim_venv
    relink_vim
    install_nvim_plugins
}

# Install the plugins at the versions in nvim/lazy-lock.json, so the first
# start of neovim is a normal one
install_nvim_plugins() {
    load_tool_env
    nvim --headless "+Lazy! restore" +qa >/dev/null 2>&1 || true
    [ -d "$NVIM_DATA/lazy/lazy.nvim" ] || warn "Could not install neovim plugins, they will install on the first start of nvim"
}

install_nvim() {
    # latest stable release of neovim
    local tmp build
    if [ "$machine" == "Mac" ]; then
        build="nvim-macos-$(uname -m)"   # arm64 or x86_64
    else
        build=nvim-linux-x86_64
    fi
    tmp=$(mktemp -d)
    curl -fL -o "$tmp/nvim.tar.gz" "https://github.com/neovim/neovim/releases/download/stable/$build.tar.gz"
    rm -rf "$HOME/nvim_extracted"
    mkdir "$HOME/nvim_extracted"
    tar xzf "$tmp/nvim.tar.gz" -C "$HOME/nvim_extracted"
    if [ "$machine" == "Mac" ]; then
        # no /usr/bin on macOS, ~/.local/bin is in PATH through .zshrc
        mkdir -p ~/.local/bin
        ln -sf "$HOME/nvim_extracted/$build/bin/nvim" ~/.local/bin/nvim
    else
        sudo ln -sf "$HOME/nvim_extracted/$build/bin/nvim" "/usr/bin/nvim"
    fi
    rm -rf "$tmp"
}

install_vim_venv() {
    #Neovim Python virtualenv
    load_tool_env
    # without pyenv (packages step skipped) the system python needs python3-venv
    if [ "$machine" == "Linux" ] && ! has pyenv; then
        # shellcheck disable=SC2046
        pkg_install $(apt_missing python3 python3-venv)
    fi
    rm -rf ~/vim_venv
    python3 -m venv ~/vim_venv
    ~/vim_venv/bin/pip install -q black neovim
}

relink_vim() {
    # link the config folder
    mkdir -p ~/.config
    ln -sfn "$DOTFILES/nvim" ~/.config/nvim
}

#------------------------------------------------
# link
#------------------------------------------------
missing_link() {
    claude_statusline_set || echo "Claude Code status line in ~/.claude/settings.json"
}

# The status line entry in ~/.claude/settings.json. The file itself stays personal
# (not in this repo): only this one entry is added, everything else is kept.
claude_statusline_set() {
    python3 -I -c 'import json,os,sys; s=json.load(open(os.path.expanduser("~/.claude/settings.json"))); sys.exit(0 if "statusLine" in s else 1)' 2>/dev/null
}

set_claude_statusline() {
    claude_statusline_set && return 0
    mkdir -p ~/.claude
    python3 -I - <<'PYEOF' || warn "Could not add the status line to ~/.claude/settings.json (is it valid JSON?)"
import json, os
p = os.path.expanduser("~/.claude/settings.json")
s = json.load(open(p)) if os.path.exists(p) else {}
s.setdefault("statusLine", {"type": "command", "command": "~/.claude/statusline.sh"})
with open(p, "w") as f:
    json.dump(s, f, indent=2)
    f.write("\n")
PYEOF
}

install_link() { relink_link; }

relink_link() {
    # link gitignore
    ln -sf "$DOTFILES/git/.gitconfig" ~/.gitconfig
    ln -sf "$DOTFILES/git/.gitignore" ~/.gitignore

    # your git name and email go in ~/.config/git/config (not in the repo), see next steps
    mkdir -p ~/.config/git

    # rg uses this in non-git repos
    ln -sf "$DOTFILES/git/.gitignore" ~/.ignore

    # clang-format
    ln -sf "$DOTFILES/clang/.clang-format" ~/.clang-format

    # Claude Code status line and hooks (~/.claude/settings.json itself stays personal)
    mkdir -p ~/.claude/hooks
    ln -sf "$DOTFILES/claude/statusline.sh" ~/.claude/statusline.sh
    ln -sf "$DOTFILES/claude/hooks/tmux-alert.sh" ~/.claude/hooks/tmux-alert.sh
    set_claude_statusline
}

#------------------------------------------------
# languages
#------------------------------------------------
missing_languages() {
    if [ "$machine" == "Linux" ]; then
        # gcc and make
        apt_missing build-essential lua5.3
    else
        has lua || echo "lua"
    fi
}

install_languages() {
    if [ "$machine" == "Linux" ]; then
        # shellcheck disable=SC2046
        pkg_install $(apt_missing build-essential lua5.3)
    else
        pkg_install lua
    fi
}

#------------------------------------------------
# docker: Docker Engine + compose from Docker's apt repo
#------------------------------------------------
DOCKER_APT_PACKAGES=(docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin)
# Ubuntu's own builds conflict with docker-ce
DOCKER_CONFLICTS=(docker.io docker-doc docker-compose docker-compose-v2 podman-docker containerd runc)

# group membership as configured, not just for this (possibly older) login
in_docker_group() {
    id -nG "$(id -un)" | tr ' ' '\n' | grep -qx docker
}

systemd_running() {
    [ "$(cat /proc/1/comm 2>/dev/null)" == systemd ]
}

missing_docker() {
    if ! has docker; then
        echo "docker"
        return 0
    fi
    docker compose version >/dev/null 2>&1 || echo "docker compose"
    # Docker Desktop's WSL integration has no docker group, that's fine
    if [ "$machine" == "Linux" ] && getent group docker >/dev/null && ! in_docker_group; then
        echo "docker group"
    fi
    return 0
}

install_docker() {
    if [ "$machine" == "Mac" ]; then
        brew install --cask docker
        return 0
    fi
    if ! has docker || { dpkg -s docker-ce >/dev/null 2>&1 && ! docker compose version >/dev/null 2>&1; }; then
        install_docker_engine
    fi
    if getent group docker >/dev/null && ! in_docker_group; then
        sudo usermod -aG docker "$(id -un)"
        DOCKER_GROUP_ADDED=true
    fi
    # Docker Engine needs systemd, which older WSL setups don't run
    if is_wsl && ! systemd_running; then
        enable_wsl_systemd
    fi
    if systemd_running; then
        sudo systemctl enable --now docker || warn "Could not start the docker service"
    fi
}

install_docker_engine() {
    local conflicts codename
    conflicts=$(dpkg-query -W -f='${Status} ${Package}\n' "${DOCKER_CONFLICTS[@]}" 2>/dev/null | awk '/^install ok installed/ {print $4}')
    # shellcheck disable=SC2086
    [ -z "$conflicts" ] || sudo DEBIAN_FRONTEND=noninteractive apt-get remove -y $conflicts

    # keep an existing Docker apt source (e.g. one added by hand), two would conflict
    if ! grep -qs download.docker.com /etc/apt/sources.list.d/*; then
        sudo install -m 0755 -d /etc/apt/keyrings
        sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
        sudo chmod a+r /etc/apt/keyrings/docker.asc
        codename=$(. /etc/os-release && echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}")
        # a brand-new Ubuntu release can take a while to get Docker packages
        if ! curl -fsI "https://download.docker.com/linux/ubuntu/dists/$codename/Release" >/dev/null; then
            warn "Docker has no packages for $codename yet, using noble (24.04)"
            codename=noble
        fi
        echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu $codename stable" \
            | sudo tee /etc/apt/sources.list.d/docker.list >/dev/null
        $APT update -qq
    fi
    pkg_install "${DOCKER_APT_PACKAGES[@]}"
}

enable_wsl_systemd() {
    if grep -qsE '^[[:space:]]*systemd[[:space:]]*=[[:space:]]*true' /etc/wsl.conf; then
        WSL_SYSTEMD_ENABLED=true
        return 0
    fi
    if grep -qsE '^[[:space:]]*systemd[[:space:]]*=' /etc/wsl.conf; then
        sudo sed -i -E 's/^[[:space:]]*systemd[[:space:]]*=.*/systemd=true/' /etc/wsl.conf
    elif grep -qs '^\[boot\]' /etc/wsl.conf; then
        sudo sed -i '/^\[boot\]/a systemd=true' /etc/wsl.conf
    else
        printf '[boot]\nsystemd=true\n' | sudo tee -a /etc/wsl.conf >/dev/null
    fi
    WSL_SYSTEMD_ENABLED=true
}

#------------------------------------------------
# font: JetBrainsMonoNL Nerd Font (on WSL it's installed on Windows)
#------------------------------------------------
missing_font() {
    if is_wsl; then
        win_font_installed || echo "$NERD_FONT_NAME (Windows)"
    elif [ "$machine" == "Mac" ]; then
        ls ~/Library/Fonts/JetBrainsMonoNLNerdFont-*.ttf >/dev/null 2>&1 || echo "$NERD_FONT_NAME"
    else
        fc-list 2>/dev/null | grep -qi "$NERD_FONT_NAME" || echo "$NERD_FONT_NAME"
    fi
}

install_font() {
    local tmp
    tmp=$(mktemp -d)
    fetch_nerd_font "$tmp"
    if [ "$machine" == "Mac" ]; then
        mkdir -p ~/Library/Fonts
        cp "$tmp"/fonts/*.ttf ~/Library/Fonts/
        state_set nerd-font-version "$NERD_FONT_TAG"
    elif is_wsl; then
        win_install_fonts "$tmp/fonts"
        state_set win-nerd-font-version "$NERD_FONT_TAG"
    else
        has fc-cache || pkg_install fontconfig
        mkdir -p ~/.local/share/fonts/JetBrainsMonoNerd
        cp "$tmp"/fonts/*.ttf ~/.local/share/fonts/JetBrainsMonoNerd/
        fc-cache -f ~/.local/share/fonts
        state_set nerd-font-version "$NERD_FONT_TAG"
    fi
    rm -rf "$tmp"
}

# Fetch only the NL (no ligatures) JetBrainsMono .ttf files of the latest
# nerd-fonts release into $1/fonts: shallow, blobless clone + sparse checkout
# (~40MB instead of the multi GB repo). Sets NERD_FONT_TAG.
fetch_nerd_font() {
    local dir=$1
    NERD_FONT_TAG=$(gh_latest_tag ryanoasis/nerd-fonts)
    [ -n "$NERD_FONT_TAG" ] || die "Could not find latest nerd-fonts release"
    git -c advice.detachedHead=false clone -q --depth 1 --branch "$NERD_FONT_TAG" \
        --filter=blob:none --no-checkout https://github.com/ryanoasis/nerd-fonts "$dir/repo"
    git -C "$dir/repo" sparse-checkout set --no-cone '/patched-fonts/JetBrainsMono/NoLigatures/**/JetBrainsMonoNLNerdFont-*.ttf'
    git -C "$dir/repo" checkout -q
    mkdir -p "$dir/fonts"
    find "$dir/repo/patched-fonts" -name '*.ttf' -exec cp {} "$dir/fonts/" \;
    [ -n "$(ls -A "$dir/fonts")" ] || die "No font files found in nerd-fonts $NERD_FONT_TAG"
}

#------------------------------------------------
# vscode (on WSL: VS Code on Windows, see wsl.sh)
#------------------------------------------------
# LC_ALL=C: sort and comm must agree on the order. With a UTF-8 locale they
# don't on Ubuntu 26.04 (uutils sort follows the locale, comm doesn't).
vscode_extensions() {
    { grep -v '^[[:space:]]*$' "$DOTFILES/vscode/extensions.txt"; is_wsl && echo "ms-vscode-remote.remote-wsl"; } \
        | tr '[:upper:]' '[:lower:]' | LC_ALL=C sort -u
}

# prints extensions from $1 (newline separated, installed) missing in vscode_extensions
missing_extensions_from() {
    LC_ALL=C comm -23 <(vscode_extensions) <(echo "$1" | tr -d '\r' | tr '[:upper:]' '[:lower:]' | LC_ALL=C sort -u)
}

vscode_user_dir() {
    if [ "$machine" == "Mac" ]; then
        echo "$HOME/Library/Application Support/Code/User"
    else
        echo "$HOME/.config/Code/User"
    fi
}

missing_vscode() {
    if is_wsl; then
        win_missing_vscode
        return 0
    fi
    if ! has code; then
        echo "VS Code"
        return 0
    fi
    missing_extensions_from "$(code --list-extensions 2>/dev/null)" | sed 's/^/extension /'
}

install_vscode() {
    if is_wsl; then
        win_install_vscode
        return 0
    fi
    if ! has code; then
        if [ "$machine" == "Mac" ]; then
            brew install --cask visual-studio-code
        else
            # the .deb also adds Microsoft's apt repo, so apt keeps it updated
            local tmp
            tmp=$(mktemp -d)
            curl -fL -o "$tmp/code.deb" "https://code.visualstudio.com/sha/download?build=stable&os=linux-deb-x64"
            pkg_install "$tmp/code.deb"
            rm -rf "$tmp"
        fi
    fi
    local ext
    for ext in $(missing_extensions_from "$(code --list-extensions 2>/dev/null)"); do
        code --install-extension "$ext" || warn "Could not install extension $ext"
    done
    relink_vscode
}

relink_vscode() {
    if is_wsl; then
        win_relink_vscode
        return 0
    fi
    has code || return 0
    local user_dir
    user_dir=$(vscode_user_dir)
    mkdir -p "$user_dir"
    ln -sf "$DOTFILES/vscode/keybindings.json" "$user_dir/keybindings.json"
    ln -sf "$DOTFILES/vscode/settings.json" "$user_dir/settings.json"
    ln -sfn "$DOTFILES/vscode/snippets" "$user_dir/snippets"
}

#------------------------------------------------
# terminal: Windows Terminal (WSL only, see wsl.sh)
#------------------------------------------------
missing_terminal() { win_missing_terminal; }
install_terminal() { win_install_terminal; }
relink_terminal() { win_relink_terminal; }
