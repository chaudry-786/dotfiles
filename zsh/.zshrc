#------------------------------------------------
# Define variables and settings
#------------------------------------------------
ZSH="$HOME/.oh-my-zsh"
ZSH_THEME="powerlevel10k/powerlevel10k"
export EDITOR="nvim"
ANDROID_HOME="$HOME/Android/Sdk"
# Homebrew (macOS), before anything that uses brew's tools
[ -x /opt/homebrew/bin/brew ] && eval "$(/opt/homebrew/bin/brew shellenv)"
PATH="$HOME/.local/bin:$PATH"
PATH="$HOME/.npm-global/bin:$PATH"
PATH="$HOME/.config/emacs/bin:$PATH"
# share history between sessions
setopt share_history

#------------------------------------------------
# Define plugins
#------------------------------------------------
plugins=(
    sudo
    git
    web-search
    history
    zsh-autosuggestions
    tmux
    copyfile
    rust
    zsh-syntax-highlighting
    docker-compose
    docker
)

#------------------------------------------------
# Load Oh My Zsh
#------------------------------------------------
source $ZSH/oh-my-zsh.sh

#------------------------------------------------
# Powerlevel10k theme
#------------------------------------------------
[[ ! -f ~/.p10k.zsh ]] || source ~/.p10k.zsh

#------------------------------------------------
# Aliases for Navigation
#------------------------------------------------
alias up="cd .."
alias des="cd ~/Desktop"
alias dev="cd ~/Desktop/development"
alias dow="cd ~/Downloads"
alias dot="cd ~/dotfiles"
alias notes="cd ~/Desktop/notes"
alias testP="cd ~/Desktop/test/python"
alias testJ="cd ~/Desktop/test/java"
alias testC="cd ~/Desktop/test/c"
alias testJS="cd ~/Desktop/test/JS"

#------------------------------------------------
# Git-related Aliases
#------------------------------------------------
# open (all | select) modified files with nvim
alias vd='nvim $(git diff --name-only | sed "s|^|$(git rev-parse --show-toplevel)/|")'
alias vds='nvim $(git diff --name-only | sed "s|^|$(git rev-parse --show-toplevel)/|" | fzf -m)'
# open (all | select) conflicting files with nvim
alias vc='nvim $(git diff --name-only --diff-filter=U | sed "s|^|$(git rev-parse --show-toplevel)/|")'
alias vcs='nvim $(git diff --name-only --diff-filter=U | sed "s|^|$(git rev-parse --show-toplevel)/|" | fzf -m)'
# open modified files between current branch and master | useful for PR reviews
alias vdp='nvim $(git diff --name-only master...HEAD | sed "s|^|$(git rev-parse --show-toplevel)/|")'
# show only modified files
alias gstm='git status | grep modified'

#------------------------------------------------
# Python virtual Environment and Development
#------------------------------------------------
alias csrc="python3 -m venv venv && source venv/bin/activate && pip install --upgrade pip pylint ipython matplotlib"
alias dsrc="rm -rf venv && deactivate"
# if in git repo then activate from root directory, or from current dir.
src() {
    if git rev-parse --is-inside-work-tree &>/dev/null; then
        source "$(git rev-parse --show-toplevel)/venv/bin/activate"
    else
        source venv/bin/activate
    fi
}

#------------------------------------------------
# Find Aliases
#------------------------------------------------
alias findn='find . -name'
alias findf='find . -type f -name'
alias findd='find . -type d -name'
alias findsize='find . -size +1M'
# find files based on modification time, respect .gitignore
findmtime() {
    if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
        git ls-files --exclude-standard --directory | xargs -I {} find {} -type f -mtime "$@"
    else
        find . -type f -mtime "$@" | grep -v -f ~/.gitignore
    fi
}

#------------------------------------------------
# Utility Aliases
#------------------------------------------------
# Ubuntu calls bat "batcat"
(( $+commands[batcat] )) && BAT=batcat || BAT=bat
alias cat="$BAT --theme=gruvbox-dark"
alias c="clear"
alias e="exit"

#------------------------------------------------
# Grep Aliases
#------------------------------------------------
grepm() {
    # grep multiple
    grep -rnl $1 | xargs grep -rnl $2
}

# Launch VSCode if in VSCode, otherwise launch Neovim with session setup
v() {
    if [ "$IN_VSCODE" = "true" ]; then
        code "$@"
    else
        src
        nvim "$@"
    fi
}
alias vim="nvim"
copydir() {
    if [[ $OSTYPE == darwin* ]]; then
        echo -n "$PWD" | pbcopy
    else
        echo -n "$PWD" | xclip -selection clipboard
    fi
}
# open current dir in file explorer
if [[ $OSTYPE == darwin* ]]; then
    alias exp="open ."
elif [[ $(grep -i Microsoft /proc/version) ]]; then
    alias exp="explorer.exe ."
else
    alias exp="xdg-open ."
fi


#------------------------------------------------
# Python related autocompletion
#------------------------------------------------
[ -f ~/.completion_pytest.zsh ] && source ~/.completion_pytest.zsh

#------------------------------------------------
# Zoxide
#------------------------------------------------
eval "$(zoxide init zsh)"

#------------------------------------------------
# FZF
#------------------------------------------------
[ -f ~/.fzf.zsh ] && source ~/.fzf.zsh
export FZF_DEFAULT_OPTS="--height 70% --layout=reverse --border
    --color fg:#ebdbb2,bg:#282828,hl:#fabd2f,fg+:#ebdbb2,bg+:#3c3836,hl+:#fabd2f
    --color info:#83a598,prompt:#bdae93,spinner:#fabd2f,pointer:#83a598,marker:#fe8019,header:#665c54
"
# use ripgrep as the default command
export FZF_DEFAULT_COMMAND="rg --files --hidden"
# to apply the command to CTRL-T as well
export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"

#------------------------------------------------
# FZF-TAB | replaces zsh default tab completion with FZF
#------------------------------------------------
zstyle ":fzf-tab:*" fzf-flags --height=70% --layout=reverse --border \
    --color "fg:#ebdbb2,bg:#282828,hl:#fabd2f,fg+:#ebdbb2,bg+:#3c3836,hl+:#fabd2f" \
    --color "info:#83a598,prompt:#bdae93,spinner:#fabd2f,pointer:#83a598,marker:#fe8019,header:#665c54"
source ~/.fzf-tab/fzf-tab.plugin.zsh

#------------------------------------------------
# Interactive grep with FZF
#------------------------------------------------
search() {
    RG_PREFIX="rg --column --line-number --no-heading --color=always --smart-case "
    INITIAL_QUERY="${*:-}"
    # Check if in VSCode and set editor command accordingly
    if [ "$IN_VSCODE" = "true" ]; then
        EDITOR_COMMAND="code -r -g {1}:{2}"
    else
        EDITOR_COMMAND="nvim {1} +{2}"
    fi
    : | fzf --ansi --disabled --query "$INITIAL_QUERY" \
    --bind "start:reload:$RG_PREFIX {q}" \
    --bind "change:reload:sleep 0.1; $RG_PREFIX {q} || true" \
    --delimiter : \
    --preview "$BAT --color=always {1} --highlight-line {2}" \
    --preview-window "right,40%,border-bottom,+{2}+3/3,~3" \
    --bind "enter:become($EDITOR_COMMAND)"
}
# Define widget and bind CTRL-SHIFT-G to it (the terminals send this code for it)
zle -N search search
bindkey "^[[103;6u" search

#------------------------------------------------
# Node version manager (NVM)
#------------------------------------------------
export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"  # This loads nvm
[ -s "$NVM_DIR/bash_completion" ] && \. "$NVM_DIR/bash_completion"  # This loads nvm bash_completion

# ------------------------------------------------
# Load machine-specific configuration
# ------------------------------------------------
non_encrypted_machine_config="$HOME/.machine_config"
if [ -f "$non_encrypted_machine_config" ]; then
    source "$non_encrypted_machine_config"
fi

encrypted_machine_config="$HOME/.machine_config_encrypted"
if [ -f "$encrypted_machine_config" ]; then
    # Decrypt the encrypted configuration file
    decrypted_data=$(gpg --quiet --decrypt "$encrypted_machine_config")
    eval "$decrypted_data"
fi

# ------------------------------------------------
# Edit terminal command in NeoVim
# ------------------------------------------------
bindkey "^g" edit-command-line

# ------------------------------------------------
# Exa | ls alternative (eza, its maintained fork, on macOS)
# ------------------------------------------------
(( $+commands[exa] )) && EXA=exa || EXA=eza
alias l.="$EXA -a | grep -E '^\.'"
alias l="$EXA -F --icons --color=always --group-directories-first"
alias la="$EXA -a --icons --color=always --group-directories-first"
alias ll="$EXA -alF --icons --color=always --group-directories-first"
alias ls="$EXA --icons --color=always --group-directories-first"
lt() {
    # # Check if the first argument is a number
    if [[ $1 =~ ^[0-9]+$ ]]; then
        level=$1
        target_path=$2
    else
        level=2
        target_path=$1
    fi
    $EXA --tree --level="$level" --icons --color=always --group-directories-first $target_path
}


#PYENV
export PYENV_ROOT="$HOME/.pyenv"
[[ -d $PYENV_ROOT/bin ]] && export PATH="$PYENV_ROOT/bin:$PATH"
eval "$(pyenv init -)"
eval "$(pyenv virtualenv-init -)"

# Function to open VS Code in the current window, with WSL compatibility
code() {
    if grep -qi "microsoft" /proc/version &> /dev/null; then
        # If running in WSL, set VSCODE_IPC_HOOK_CLI for code command
        export VSCODE_IPC_HOOK_CLI=$(lsof | grep $USER | grep vscode-ipc | awk '{print $(NF-1)}' | head -n 1)
    fi
    command code -r "$@"
}

# Set blinking cursor style only if inside VS Code
if [ "$IN_VSCODE" = "true" ]; then
    echo '\e[5 q'
fi
# Claude Code in tmux: ctrl+g (prompt) and ctrl+o, v (conversation) open neovim in a pane below
claude() {
    if [ -n "$TMUX" ]; then
        VISUAL="$HOME/dotfiles/scripts/claude-editor/code" command claude "$@"
    else
        command claude "$@"
    fi
}
# Claude Code agents get the plain tools; your own terminal keeps eza and bat (13 Dec 2026)
[[ -n "$CLAUDECODE" ]] && unalias ls l la ll l. cat 2>/dev/null

