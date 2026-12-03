if [[ -t 0 ]]; then
  export GPG_TTY=$(tty)
fi

if ! brew_bin=$(whence -p brew); then
  for candidate in /opt/homebrew/bin/brew /usr/local/bin/brew; do
    if [[ -x "$candidate" ]]; then
      brew_bin=$candidate
      break
    fi
  done
  unset candidate
fi

typeset -U path fpath
brew_prefix=
if [[ -n "$brew_bin" ]]; then
  if brew_prefix=$("$brew_bin" --prefix) && [[ -n "$brew_prefix" && -d "$brew_prefix/bin" ]]; then
    export HOMEBREW_PREFIX="$brew_prefix"
    path=("$brew_prefix/bin" "$brew_prefix/sbin" "${path[@]}")
    if [[ -d "$brew_prefix/share/zsh/site-functions" ]]; then
      fpath=("$brew_prefix/share/zsh/site-functions" "${fpath[@]}")
    fi
  else
    print -u2 -- "Could not determine Homebrew's prefix using $brew_bin."
    brew_prefix=
  fi
fi
unset brew_bin

# Enable Powerlevel10k instant prompt. Should stay close to the top of ~/.zshrc.
# Initialization code that may require console input (password prompts, [y/n]
# confirmations, etc.) must go above this block; everything else may go below.
if [[ -n "$brew_prefix" && -r "$brew_prefix/share/powerlevel10k/powerlevel10k.zsh-theme" ]]; then
  if [[ -r "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh" ]]; then
    source "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh"
  fi

  source "$brew_prefix/share/powerlevel10k/powerlevel10k.zsh-theme"
  # To customize prompt, run `p10k configure` or edit ~/.p10k.zsh.
  [[ ! -r ~/.p10k.zsh ]] || source ~/.p10k.zsh
fi

# import zsh aliases
source ~/.config-files/aliases/zsh_aliases

# import git aliases
source ~/.config-files/aliases/git_aliases

if [[ -n "$brew_prefix" ]]; then
  for plugin in \
    zsh-autosuggestions/zsh-autosuggestions.zsh \
    zsh-fast-syntax-highlighting/fast-syntax-highlighting.plugin.zsh \
    zsh-history-substring-search/zsh-history-substring-search.zsh \
    forgit/forgit.plugin.zsh; do
    [[ ! -r "$brew_prefix/share/$plugin" ]] || source "$brew_prefix/share/$plugin"
  done
  unset plugin
fi

PROMPT='%3~ %# '
export HISTTIMEFORMAT='%F, %T '
export HISTSIZE=50000
export HISTFILESIZE=50000

# android path
export ANDROID_HOME=$HOME/Library/Android/sdk
export PATH=$PATH:$ANDROID_HOME/emulator
export PATH=$PATH:$ANDROID_HOME/platform-tools

path+=(/usr/local/sbin)
export LANGUAGE='en_US.UTF-8 git'
if (( $+commands[nvim] )); then
  export EDITOR="${EDITOR:-nvim}"
else
  export EDITOR="${EDITOR:-vim}"
fi
export HOMEBREW_EDITOR="${HOMEBREW_EDITOR:-$EDITOR}"

if [[ -n "$brew_prefix" && -d "$brew_prefix/opt/ruby/bin" ]]; then
  path=("$brew_prefix/opt/ruby/bin" "${path[@]}")
fi
unset brew_prefix

if (( $+commands[zoxide] )); then
  source <(zoxide init --cmd cd zsh)
fi
if (( $+commands[fzf] )); then
  source <(fzf --zsh)
fi
if (( $+commands[rbenv] )); then
  source <(rbenv init - zsh)
fi

export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
if [[ -s "$NVM_DIR/nvm.sh" ]]; then
  source "$NVM_DIR/nvm.sh"
  [[ ! -s "$NVM_DIR/bash_completion" ]] || source "$NVM_DIR/bash_completion"
fi

export AWS_REGION="eu-central-1"
