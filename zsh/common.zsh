#!/bin/zsh

# ----------------------
# EXPORTS
# ----------------------

# Directory paths
setopt cdablevars
export notes=$HOME/syncthing/notes
export docs=$HOME/syncthing/notes/docs
export work=$HOME/syncthing/notes/work
export workt=$HOME/syncthing/notes/work/todo.md
export logpath=$HOME/syncthing/log
export log=$logpath/cabinet/$(date +%Y-%m-%d)/LOG_DAILY_$(date +%Y-%m-%d).log

# NNN exports
if [[ " ${DOTFILES_OPTS[@]} " =~ " nnn " ]]; then
    export NNN_OPTS="eH"
    export NNN_PLUG="f:fzcd"
    export NNN_OPENER="$HOME/.config/nnn/nvim-opener.sh"
fi

# expand aliases to sudo
alias sudo='sudo '

# Editor configuration
export EDITOR='nvim'

# Ensure cursor is visible (fix for terminals that hide cursor)
if [[ -t 1 ]]; then
    tput cnorm 2>/dev/null || printf '\033[?25h' >&2
fi

# Git configuration
git config --global push.default current

# show git branch info in prompt (skip when vcs_info module isn't installed, e.g. iSH)
() {
  local dir
  for dir in $fpath; do
    [[ -r "$dir/vcs_info" ]] || continue
    autoload -Uz vcs_info
    precmd() { vcs_info } # launcher-hidden
    zstyle ':vcs_info:git:*' formats '%b'
    break
  done
}

# Set up the prompt (with git branch name)
setopt PROMPT_SUBST

PROMPT='%m -> %1~%F{green}${vcs_info_msg_0_:+(${vcs_info_msg_0_})}%F{white}$ '

# ----------------------
# AUTOTAB (history Tab completion)
# ----------------------
# Tab fills the current line from the most recent matching shell history entry
# (e.g. `git co` + Tab -> `git commit -am "Fixes"`). Press Tab again to cycle
# older matches with the same prefix; falls back to normal completion when none.

HISTFILE=${HISTFILE:-$HOME/.zsh_history}
HISTSIZE=${HISTSIZE:-50000}
SAVEHIST=${SAVEHIST:-50000}
setopt EXTENDED_HISTORY INC_APPEND_HISTORY SHARE_HISTORY HIST_IGNORE_ALL_DUPS HIST_REDUCE_BLANKS

autoload -Uz compinit
compinit -C

autotab_command_from_fc_line() {
  local line="$1" cmd="$1"
  if [[ "$line" == *";"* ]]; then
    cmd="${line#*;}"
  elif [[ $line =~ '^[[:space:]]*[0-9]+[[:space:]]+(.*)$' ]]; then
    cmd="$match[1]"
  else
    return 1
  fi
  print -r -- "$cmd"
}

autotab() {
  emulate -L zsh
  local prefix="$LBUFFER"

  if [[ -z "$prefix" ]]; then
    zle expand-or-complete
    return
  fi

  if [[ "$AUTOTAB_PREFIX" != "$prefix" ]]; then
    typeset -g AUTOTAB_PREFIX="$prefix"
    typeset -g AUTOTAB_INDEX=0
    typeset -ga AUTOTAB_MATCHES
    AUTOTAB_MATCHES=()

    local line cmd
    local -a hist_lines
    hist_lines=(${(f)"$(fc -l 1 2>/dev/null)"})
    local i
    for (( i = $#hist_lines; i >= 1; i-- )); do
      cmd="$(autotab_command_from_fc_line "${hist_lines[i]}")" || continue
      [[ "$cmd" == "$prefix"* ]] && AUTOTAB_MATCHES+=("$cmd")
    done
  fi

  if (( ${#AUTOTAB_MATCHES[@]} == 0 )); then
    zle expand-or-complete
    return
  fi

  (( AUTOTAB_INDEX = (AUTOTAB_INDEX % ${#AUTOTAB_MATCHES[@]}) + 1 ))
  BUFFER="${AUTOTAB_MATCHES[AUTOTAB_INDEX]}"
  CURSOR=$#BUFFER
  zle redisplay
}

zle -N autotab

zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}' 'r:|=*' 'l:|=* r:|=*'

# ----------------------
# COMMAND NOT FOUND (offer an alias)
# ----------------------
# A mistyped command asks what was meant and saves the answer as an alias.
# Aliases are kept per machine in this file; edit it to change or remove one.
TYPO_ALIASES_FILE=${TYPO_ALIASES_FILE:-$HOME/.zsh_typo_aliases}

# zsh runs this handler in a subshell, so an alias set here would be lost.
# It is written to TYPO_ALIASES_FILE, which load_typo_aliases reads back.
# launcher-hidden
command_not_found_handler() {
    emulate -L zsh
    local typo="$1" target
    print -ru2 -- "zsh: command not found: $typo"

    # Only ask about commands typed at the prompt, not ones missing inside a
    # function, sourced file, pipeline, or script.
    [[ -o interactive && -t 0 && -t 1 && -t 2 ]] || return 127
    (( ${#funcstack} == 1 )) || return 127

    print -r -- $'\n'"What did you mean by '$typo'? (default: do nothing)"
    read -r "target?> " || return 127
    [[ -n "$target" ]] || return 127

    if ! whence -- "${target%% *}" >/dev/null; then
        print -r -- "${target%% *} is not a command either; no alias created."
        return 127
    fi

    print -r -- "alias -- ${(q)typo}=${(qq)target}" >> "$TYPO_ALIASES_FILE" || return 127
    local green=$'\e[32m' reset=$'\e[0m'
    print -r -- $'\n'"${green}${typo}${reset} is now aliased to ${green}${target}${reset}."
    return 127
}

# launcher-hidden
load_typo_aliases() {
    [[ -r "$TYPO_ALIASES_FILE" ]] && source "$TYPO_ALIASES_FILE"
}
typeset -gaU precmd_functions
precmd_functions+=(load_typo_aliases)

# NNN configuration
if [[ " ${DOTFILES_OPTS[@]} " =~ " nnn " ]]; then
    BOOKMARKS_FILE="$HOME/syncthing/network/bookmarks.md"

    # Generate NNN_BMS variable from the file with $HOME expansion
    if [[ -f "$BOOKMARKS_FILE" ]]; then
        export NNN_BMS=$(awk -F':' -v HOME="$HOME" '{
            gsub("\\$HOME", HOME, $2);          # Replace $HOME with actual home path
            gsub("^~", HOME, $2);              # Replace ~ with home path
            printf("%s:%s;", $1, $2);
        }' "$BOOKMARKS_FILE")
    else
        echo "Bookmarks file not found: $BOOKMARKS_FILE"
    fi
fi

# ----------------------
# FUNCTIONS
# ----------------------

# Directory navigation
# change dir and list
cdl() { cd "$a"; ls; }

# Git functions
function git() {
    # Check for prohibited patterns in files being committed
    function check_commit_files() {
        [[ "$1" == "commit" ]] || return 0

        local root
        root=$(command git rev-parse --show-toplevel 2>/dev/null) || return 0

        # -a, --all, and combined short options such as -am
        local has_a_flag=false arg
        for arg in "$@"; do
            [[ "$arg" == "--" ]] && break
            if [[ "$arg" == "--all" || "$arg" == "-a" ]]; then
                has_a_flag=true
            elif [[ "$arg" == -* && "$arg" != --* && "$arg" == *a* ]]; then
                has_a_flag=true
            fi
        done

        # NUL-delimited names, read from the repo root. An unquoted
        # command substitution is one word in zsh, so a plain for-loop
        # greps a single bogus path whenever more than one file is staged.
        local file
        while IFS= read -r -d '' file; do
            [[ -n "$file" && -f "$root/$file" ]] || continue
            if grep -qE '^\s*# DEBUG|^\s*# debug' -- "$root/$file"; then
                echo "Commit blocked: '$file' contains '# DEBUG' or '# debug'."
                return 1
            fi
        done < <(
            if $has_a_flag; then
                command git -C "$root" diff --name-only -z
            fi
            command git -C "$root" diff --cached --name-only -z
        )
        return 0
    }

    # Run all checks
    check_commit_files "$@" || return 1

    # Execute the actual git command
    command git "$@"
}

# git commit with branch name
function gcam() {
    branch=$(git symbolic-ref --short HEAD)
    branch=${branch#*/}
    git add -A && git commit -m "$branch: $*"
}

# git create release branch
function gbr() {
  if [ -z "$1" ]; then
    echo "Usage: gbr <release_branch_name>"
    return 1
  fi
  local release_branch="$1"
  echo "Switching to main and pulling latest changes..."
  git checkout main && git pull origin main || { echo "Error updating main"; return 1; }
  echo "Creating and pushing release branch: $release_branch"
  git checkout -b "$release_branch" && git push -u origin "$release_branch" || { echo "Error creating or pushing release branch"; return 1; }
  echo "Release branch '$release_branch' created and pushed successfully."
}

# pull every git repo in ~/git to latest main
function pullall() {
  local git_root="$HOME/git"

  for repo_dir in "$git_root"/*(N/); do
    [[ -d "$repo_dir/.git" ]] || continue

    local repo_name="${repo_dir:t}"
    local branch
    branch=$(command git -C "$repo_dir" symbolic-ref --short HEAD 2>/dev/null) || {
      echo "Error: ~/git/${repo_name} cannot be pulled because it is not on a branch."
      return 1
    }

    if [[ -n $(command git -C "$repo_dir" status --porcelain) ]]; then
      echo "Error: ~/git/${repo_name} cannot be pulled because there are changes not yet committed in ${branch}. Exiting."
      return 1
    fi

    local unpushed=0
    if command git -C "$repo_dir" rev-parse --abbrev-ref @{u} >/dev/null 2>&1; then
      unpushed=$(command git -C "$repo_dir" rev-list --count @{u}..HEAD 2>/dev/null || echo 0)
    elif command git -C "$repo_dir" rev-parse --verify "origin/${branch}" >/dev/null 2>&1; then
      unpushed=$(command git -C "$repo_dir" rev-list --count "origin/${branch}..HEAD" 2>/dev/null || echo 0)
    elif [[ "$branch" != "main" ]] && command git -C "$repo_dir" rev-parse --verify main >/dev/null 2>&1; then
      unpushed=$(command git -C "$repo_dir" rev-list --count main..HEAD 2>/dev/null || echo 0)
    fi

    if [[ $unpushed -gt 0 ]]; then
      echo "Error: ~/git/${repo_name} cannot be pulled because ${branch} has ${unpushed} commit(s) not on its remote. Exiting."
      return 1
    fi

    if ! command git -C "$repo_dir" checkout main 2>/dev/null; then
      echo "Error: ~/git/${repo_name} cannot be pulled because checkout main failed. Exiting."
      return 1
    fi

    if ! command git -C "$repo_dir" pull origin main; then
      echo "Error: ~/git/${repo_name} cannot be pulled because git pull failed. Exiting."
      return 1
    fi

    command git -C "$repo_dir" branch --merged \
      | command egrep -v '(^\*|master|dev|main)' \
      | xargs -r git -C "$repo_dir" branch -d

    echo "Pulled ~/git/${repo_name}"
  done
}

# git create and push tag
function gtag() {
  tag="$1"

  # Checkout main or master
  if git rev-parse --verify main >/dev/null 2>&1; then
    git checkout main
  else
    git checkout master
  fi

  git pull

  if [ -z "$tag" ]; then
    if [ -f package.json ]; then
      tag=$(jq -r .version package.json)
    elif [ -f setup.cfg ]; then
      tag=$(grep -E "^version\s*=" setup.cfg | head -n1 | awk -F= "{print \$2}" | xargs)
    else
      echo "No tag provided and neither package.json nor setup.cfg found."
      return 1
    fi
  fi

  git tag -a "$tag" -m "Release $tag"
  git push --tags
}

# if you've committed to the wrong branch, this will help you fix it
function wrong-branch() {
    
    # Get current branch name
    local old_branch=$(git symbolic-ref --short HEAD)
    
    # Check if upstream branch exists
    if git rev-parse --abbrev-ref @{u} >/dev/null 2>&1; then
        # Upstream exists, count commits ahead of upstream
        local unpushed_count=$(git rev-list --count @{u}..HEAD)
        if [[ $unpushed_count -eq 0 ]]; then
            echo "No unpushed commits found on branch '$old_branch'."
            return 1
        else
            echo "Found $unpushed_count unpushed commit(s) on branch '$old_branch'."
            read "correct_branch?Enter the correct branch name: "
        fi
    else
        # No upstream branch - check if there are any commits on this branch
        # by comparing to main/master
        local base_branch=""
        if git rev-parse --verify main >/dev/null 2>&1; then
            base_branch="main"
        elif git rev-parse --verify master >/dev/null 2>&1; then
            base_branch="master"
        fi
        
        if [[ -n "$base_branch" ]]; then
            local commit_count=$(git rev-list --count ${base_branch}..HEAD 2>/dev/null || echo "0")
            if [[ $commit_count -eq 0 ]]; then
                echo "No commits found on branch '$old_branch' (compared to $base_branch)."
                return 1
            else
                echo "Found $commit_count commit(s) on branch '$old_branch' (not on $base_branch)."
                read "correct_branch?Enter the correct branch name: "
            fi
        else
            # Can't determine base branch, just ask
            echo "Branch '$old_branch' has no upstream. Unable to determine commit count."
            read "correct_branch?Enter the correct branch name: "
        fi
    fi
    
    # Validate input
    if [[ -z "$correct_branch" ]]; then
        echo "No branch name provided. Aborting."
        return 1
    fi
    
    # Create new branch with correct name from current position
    echo "Creating new branch '$correct_branch' with your commits..."
    git branch "$correct_branch" || { echo "Error creating branch"; return 1; }
    
    # Switch to new branch
    echo "Switching to '$correct_branch'..."
    git checkout "$correct_branch" || { echo "Error switching branches"; return 1; }
    
    # Ask if user wants to reset the old branch
    echo ""
    read "reset_old?Do you want to reset '$old_branch' to match remote? (y/n): "
    if [[ "$reset_old" == "y" ]]; then
        git checkout "$old_branch" || { echo "Error switching back to old branch"; return 1; }
        git reset --hard @{u} || { echo "Error resetting branch"; return 1; }
        git checkout "$correct_branch"
        echo "Successfully moved commits to '$correct_branch' and reset '$old_branch'."
    else
        echo "Successfully moved commits to '$correct_branch'. Old branch '$old_branch' left unchanged."
    fi
}

# Note editing
# edit note file
vn() {
    [[ $# -eq 0 ]] && return

    filename="$*"
    filename="${filename%%.md}"

    if [[ "$(uname)" == "Darwin" ]]; then
        home_prefix_to_replace="/home/"
        home_prefix_replacement="/Users/"
    else
        home_prefix_to_replace="/Users/"
        home_prefix_replacement="/home/"
    fi

    if [[ "$filename" == /* ]]; then
        local_path="${filename/$home_prefix_to_replace/$home_prefix_replacement}.md"
    else
        local_path="$notes/$filename.md"
    fi

    if [[ -f "$local_path" ]]; then
        nvim "$local_path"
    else
        case "$HOST" in
            cloud)
                fallback="rainbow"
                ;;
            *)
                fallback="cloud"
                ;;
        esac
        echo "Checking $fallback..."
        $fallback vn "$*"
    fi
}

# Utility functions

# learn about a command
cheat() { 
  local query="$*"
  local encoded_query=$(echo "$query" | sed 's/ /%20/g')
  curl "cheat.sh/$encoded_query"
}

# Remind functions
# First unalias all functions that might conflict with aliases
unalias rmm rmmt rmmy rmmty rmml plex shorten v mp3 2>/dev/null || true

# reminder
rmm() {
    local save=""
    if [[ "$1" == "--save" ]]; then
        save="--save"
        shift
    fi

    local full_input="$*"
    local when=""
    local title=""
    local extra_args=()
    local current_flag=""

    if [[ "$full_input" == *,* ]]; then
        when="${full_input%%,*}"
        full_input="${full_input#*,}"
        when="${when#"${when%%[![:space:]]*}"}"
        when="${when%"${when##*[![:space:]]}"}"
    fi

    local -a words
    local current_word=""
    local in_quotes=false

    for (( i=0; i < ${#full_input}; i++ )); do
        char="${full_input:$i:1}"
        if [[ "$char" == '"' ]]; then
            in_quotes=!$in_quotes
            current_word+="$char"
        elif [[ "$char" == " " && "$in_quotes" == "false" ]]; then
            if [[ -n "$current_word" ]]; then
                words+=("$current_word")
                current_word=""
            fi
        else
            current_word+="$char"
        fi
    done
    if [[ -n "$current_word" ]]; then
        words+=("$current_word")
    fi

    local is_reading_title=true
    for word in "${words[@]}"; do
        if [[ "$word" == --* ]]; then
            is_reading_title=false
            if [[ -n "$current_flag" ]]; then
                extra_args+=("$current_flag")
            fi
            current_flag="$word"
        else
            if $is_reading_title; then
                title+="$word "
            else
                if [[ -n "$current_flag" ]]; then
                    extra_args+=("$current_flag" "\"$word\"")
                    current_flag=""
                else
                    extra_args[-1]="${extra_args[-1]%\"} $word\""
                fi
            fi
        fi
    done

    if [[ -n "$current_flag" ]]; then
        extra_args+=("$current_flag")
    fi

    title="${title#"${title%%[![:space:]]*}"}"
    title="${title%"${title##*[![:space:]]}"}"

    local cmd=("remind")
    [[ -n $save ]] && cmd+=("$save")
    [[ -n $when ]] && cmd+=("--when" "\"$when\"")
    [[ -n $title ]] && cmd+=("--title" "\"$title\"")

    cmd+=("${extra_args[@]}")

    local cmd_string="${cmd[@]}"

    eval $cmd_string
}

# reminder for tomorrow (saved); call remind directly so commas in titles work
rmmty() {
    remind --save --title "$*" --when "tomorrow"
}

# reminder for tomorrow
rmmt() {
    remind --title "$*" --when "tomorrow"
}

# save reminder
rmmy() {
    rmm --save "$@"
}

# reminder for later
rmml() {
    remind --title "$*" --when "later"
}

# download yt to plex
plex() {
    python3 ~/git/tools/youtube/main.py video "$@" -d ~/syncthing/video/YouTube
}

# Vikunja Kanban: `v ls` lists open tickets; other args create a task on TJW
v() {
    if [[ "$1" == "ls" ]]; then
        shift
        python3 ~/git/tools/vikunja/main.py --ls "$@"
        return
    fi
    local -a title_parts=()
    local -a extra=()
    for arg in "$@"; do
        if [[ ${#extra[@]} -gt 0 || "$arg" == --* ]]; then
            extra+=("$arg")
        else
            title_parts+=("$arg")
        fi
    done
    local title="${title_parts[*]}"
    if [[ -n "$title" ]]; then
        python3 ~/git/tools/vikunja/main.py --name "$title" --description "$title" "${extra[@]}"
    else
        python3 ~/git/tools/vikunja/main.py "${extra[@]}"
    fi
}

# Ollama
# run llama model
llama() {
  local input="$*"
  ollama run llama3:latest "$input"
}

# URL shortening
# shorten url
shorten() {
  # Read at use time so the token never sits in a dotfile or the environment
  local token body
  token=$(cabinet -g keys shorten 2>/dev/null)
  if [[ ! "$token" =~ '^[0-9a-f]{64}$' ]]; then
    echo "shorten: no token in Cabinet (keys -> shorten) on this machine" >&2
    return 1
  fi
  if [ -z "$1" ]; then
    echo "usage: short <url> [slug]" >&2
    return 1
  fi
  local endpoint="https://tyler.cloud/s/api/shorten"
  if [ -n "$2" ]; then
    body="{\"url\":\"$1\",\"slug\":\"$2\"}"
  else
    body="{\"url\":\"$1\"}"
  fi
  curl -fsS -X POST "$endpoint" \
    -H @<(print -r -- "Authorization: Bearer $token") \
    -H "Content-Type: application/json" \
    -d "$body"
}

# ----------------------
# ALIASES
# ----------------------

# System aliases
alias ls='ls -hal --color' # list
alias cal='cal -B1 -A1; echo -e "\nUse ncal to display horizontally"' # calendar
alias ncal='cal -3' # calendar horizontal
# use nvim editor
alias vim='nvim' # launcher-hidden
# exit shell
alias x='exit' # launcher-hidden
# clear screen
alias cc='clear' # clear
# go back directory
alias b='cd ../' # back

# Directory navigation aliases
alias cdh='cd ~' # home
alias cdg='cd ~/git' # git
alias cdc='cd ~/git/cabinet' # cabinet
alias cddo='cd ~/git/dotfiles' # dotfiles
alias cdrm='cd ~/git/remindmail' # remindmail
alias cdto='cd ~/git/tools' # tools
alias cdw='cd ~/git/tyler.cloud' # tyler.cloud
alias cdbe='cd ~/git/backend' # backend
alias cds='cd ~/syncthing' # syncthing
alias cdd='cd ~/git/docker' # docker

# Git aliases
alias glog='git log --graph --pretty=format:"%Cred%h%Creset %an: %s - %Creset %C(yellow)%d%Creset %Cgreen(%cr)%Creset" --abbrev-commit --date=relative' # git log
alias gcm='git commit -m' # git commit
alias gch='git fetch && git checkout' # git fetch/checkout
alias gb='git checkout -b' # git new branch
alias gs='git status' # git status
alias gclean='git branch --merged | egrep -v "(^\*|master|dev|main)" | xargs -r git branch -d' # remove old branches
alias gd='git diff' # git diff
alias gdd='git diff develop' # git diff develop
alias gp='git pull' # git pull

# Tool script aliases
alias diary='python3 ~/git/tools/diary/main.py' # diary
alias yt='python3 ~/git/tools/youtube/main.py' # youtube downloader
alias pitest='python3 ~/git/testfolder/test.py' # test python
alias notes='nnn ~/syncthing/notes' # open notes
alias docs='nnn ~/syncthing/notes/docs' # open docs
alias work='nnn ~/syncthing/notes/work' # open work
alias lofi='zsh ~/git/tools/lofi.sh' # 🎧
alias bluesky='python3 ~/git/tools/bluesky/main.py' # start post
alias lifelog='python3 ~/git/tools/lifelog/main.py' # log event
alias foodlog='python3 ~/git/tools/foodlog/main.py' # log food
alias milestone='python3 ~/git/tools/milestone/main.py' # log milestone
alias cabbie='python3 ~/git/tools/cabbie/main.py' # ai commands
alias backloggist='python3 ~/git/backloggist/automation/fixer.py' # vikunja ticket fixer
alias amazon='python3 ~/git/tools/amazon/main.py' # amazon order (playwright)
alias syncsure='~/git/docker/sure.am/scripts/sync-category-rules.sh'
alias vocab='python3 ~/git/tools/vocab/main.py' # Cherry vocabulary

# Navidrome library: yt-dlp → ~/syncthing/music/inbox (see docker/music-stack)
mp3() {
    command "$HOME/git/docker/music-stack/scripts/mp3" "$@"
}

# launcher function
unalias l 2>/dev/null || true
l() {
    local cmd_file chosen rc
    cmd_file=$(mktemp) || return 1
    LAUNCHER_DOTFILES_OPTS="${(j: :)DOTFILES_OPTS}" \
        python3 "$HOME/git/dotfiles/launcher.py" --cmd-file "$cmd_file" "$@"
    rc=$?
    if [[ -f "$cmd_file" && -s "$cmd_file" ]]; then
        chosen=$(<"$cmd_file")
        rm -f "$cmd_file"
        if [[ -n "$chosen" ]]; then
            eval "$chosen"
            return $?
        fi
    else
        rm -f "$cmd_file"
    fi
    return $rc
}

# These are now functions, not aliases
alias rmmsl='rmm --later' # remind later
alias rmme='remind --edit' # edit reminders
alias rmmst='remind --show-tomorrow' # show tomorrow
alias rmmsw='remind --show-week' # show week
alias one-hour-of-distraction='python3 /home/tyler/git/tools/pihole/one_hour_of_distraction.py' # unblock pihole

# 'not-cloud' aliases
if [[ " ${DOTFILES_OPTS[@]} " =~ " not-cloud " ]]; then
    cloud_commands=(
        "shorten" \
        "diary" "n" "v" "one-hour-of-distraction" \
        "plex" "bluesky" "mp3" \
        "backloggist" "cabbie" "syncsure"
    )

    # additional cloud commands for ice and icecream
    () {
        local remind_host="${HOST:-}"
        [[ -z "$remind_host" ]] && remind_host="$(hostname -s 2>/dev/null || hostname)"
        remind_host="${remind_host%%.*}"
        if [[ ! " icecream ice " =~ " $remind_host " ]]; then
            cloud_commands+=(
                "remind" "rmm" "rmmst" "rmmt" "rmmy" "rmmty" "rmml" "rmmsl" "milestone" \
                "notes" "foodlog" "diary" "docs" "work" "lifelog" "vocab"
            )
        fi
    }

    for cmd in "${cloud_commands[@]}"; do
        alias "$cmd"="cloud $cmd" # launcher-hidden
    done
fi

# 'phone' aliases
if [[ " ${DOTFILES_OPTS[@]} " =~ " phone " ]]; then
    alias cal="cloud cal" # launcher-hidden
    alias llama="cloud llama" # launcher-hidden
fi

# Enable grep colors
if [ -x /usr/bin/dircolors ]; then
    test -r ~/.dircolors && eval "$(dircolors -b ~/.dircolors)" || eval "$(dircolors -b)"
    alias grep='grep --color=auto'
    alias fgrep='fgrep --color=auto'
    alias egrep='egrep --color=auto'
fi

# fix VS Code terminal shortcut issue - https://github.com/microsoft/vscode-docs/issues/5221
set -o emacs
bindkey '^I' autotab

# source other files - keep on the bottom
for opt in "${DOTFILES_OPTS[@]}"; do
    if [[ $opt == "network" ]]; then
        file="$HOME/git/backend/zsh/network.zsh"
    elif [[ "$opt" == "common" ]]; then
        continue
    else
        file="$HOME/git/dotfiles/zsh/$opt"
    fi

    if [[ -f $file ]]; then
        source "$file"
    fi
done
