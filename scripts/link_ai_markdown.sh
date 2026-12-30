#!/usr/bin/env bash
# Symlink shared agent skills + OpenClaw adapters from ~/git/dotfiles.
# Instruction text lives in ~/git/agents. Adapters point at that checkout.
#
# Usage (any machine with the repo checked out):
#   bash ~/git/dotfiles/scripts/link_ai_markdown.sh
#   DOTFILES=~/git/dotfiles bash ~/git/dotfiles/scripts/link_ai_markdown.sh --dry-run
#
# Agents: when Tyler asks to "symlink the AI markdown files from
# dotfiles", run this script (see agent-skills/link-ai-markdown).
set -euo pipefail

DOTFILES="${DOTFILES:-$HOME/git/dotfiles}"
AGENTS_REPO="${AGENTS_REPO:-$HOME/git/agents}"
GIT_ROOT="${GIT_ROOT:-$HOME/git}"
OPENCLAW_HOME="${OPENCLAW_HOME:-$HOME/.openclaw}"
BACKUP_DIR="${AI_MARKDOWN_BACKUP:-$HOME/dotfiles-backup/ai-markdown}"
DRY_RUN=0

usage() {
  cat <<'EOF'
Usage: link_ai_markdown.sh [--dry-run] [--help]

Symlinks agent skills and OpenClaw adapters from DOTFILES into the live paths.
Instruction text is read from AGENTS_REPO (default: ~/git/agents).

  Agent skills    $DOTFILES/agent-skills/*  ->  ~/.claude/skills/ (Claude)
                  and ~/.agents/skills/ (Codex and other agents)
  Cursor rules    $DOTFILES/cursor/rules/*.mdc ->  $GIT_ROOT/.cursor/rules/
  OpenClaw docs   $DOTFILES/openclaw/workspace/{AGENTS,SOUL,IDENTITY,USER}.md
                  ->  ~/.openclaw/workspace/
  OpenClaw skills $DOTFILES/openclaw/workspace/skills/*  ->  ~/.openclaw/workspace/skills/

Env:
  DOTFILES           default: ~/git/dotfiles
  AGENTS_REPO        default: ~/git/agents
  GIT_ROOT           default: ~/git
  OPENCLAW_HOME      default: ~/.openclaw
  AI_MARKDOWN_BACKUP default: ~/dotfiles-backup/ai-markdown
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run) DRY_RUN=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "unknown arg: $1" >&2; usage >&2; exit 2 ;;
  esac
done

if [[ ! -d "$DOTFILES" ]]; then
  echo "error: DOTFILES not found: $DOTFILES" >&2
  exit 1
fi

if [[ ! -d "$AGENTS_REPO/common" || ! -d "$AGENTS_REPO/tools" ]]; then
  echo "error: agents repo not found at $AGENTS_REPO" >&2
  echo "Clone https://github.com/tylerjwoodfin/agents to ~/git/agents" >&2
  exit 1
fi

run() {
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "dry-run: $*"
  else
    "$@"
  fi
}

backup_if_real() {
  # If path exists and is not already a symlink, move it aside once.
  local path="$1"
  if [[ -e "$path" || -L "$path" ]]; then
    if [[ -L "$path" ]]; then
      return 0
    fi
    local stamp
    stamp="$(date +%Y%m%d-%H%M%S)"
    local dest="$BACKUP_DIR/${stamp}-$(basename "$path")"
    run mkdir -p "$BACKUP_DIR"
    echo "backup $path -> $dest"
    run mv "$path" "$dest"
  fi
}

link_path() {
  local src="$1" dest="$2"
  # mode: symlink (default) | copy
  # OpenClaw bootstrap files must be regular files. It rejects symlinks
  # ("symlink path component not allowed") and hardlinks
  # ("path must not be hardlinked").
  local mode="${3:-symlink}"
  if [[ ! -e "$src" ]]; then
    echo "skip missing source: $src" >&2
    return 0
  fi
  run mkdir -p "$(dirname "$dest")"
  if [[ "$mode" == "copy" ]]; then
    if [[ -e "$dest" && ! -L "$dest" ]]; then
      if [[ "$src" -ef "$dest" ]]; then
        # Replace a hardlink with an independent copy of the same bytes.
        run rm -f "$dest"
      elif cmp -s "$src" "$dest"; then
        # Already up to date: no backup, so the nightly run does not report a change.
        echo "ok $dest"
        return 0
      else
        backup_if_real "$dest"
      fi
    elif [[ -L "$dest" ]]; then
      run rm -f "$dest"
    fi
    run cp -p "$src" "$dest"
    echo "copied $dest"
    return 0
  fi
  # If a parent of dest already links into the source tree, src and dest are the
  # same item. Linking would replace the source with a link to itself.
  if [[ ! -L "$dest" && "$src" -ef "$dest" ]]; then
    echo "ok $dest (same item as source)"
    return 0
  fi
  if [[ -e "$dest" || -L "$dest" ]]; then
    if [[ -L "$dest" ]]; then
      local current
      current="$(readlink "$dest" || true)"
      if [[ "$current" == "$src" ]]; then
        echo "ok $dest"
        return 0
      fi
    else
      backup_if_real "$dest"
    fi
  fi
  run ln -sfn "$src" "$dest"
  echo "linked $dest -> $src"
}

link_children() {
  local src_dir="$1" dest_dir="$2" label="$3"
  if [[ ! -d "$src_dir" ]]; then
    echo "skip $label: missing $src_dir" >&2
    return 0
  fi
  run mkdir -p "$dest_dir"
  local linked=0
  local item name
  for item in "$src_dir"/*; do
    [[ -e "$item" ]] || continue
    name="$(basename "$item")"
    # Skip hidden / backup noise
    [[ "$name" == .* ]] && continue
    link_path "$item" "$dest_dir/$name"
    linked=$((linked + 1))
  done
  if [[ "$linked" -eq 0 ]]; then
    echo "no entries to link under $src_dir" >&2
  fi
}

echo "==> Agent skills"
link_children "$DOTFILES/agent-skills" "$HOME/.claude/skills" "claude skills"
link_children "$DOTFILES/agent-skills" "$HOME/.agents/skills" "shared agent skills"

echo "==> Cursor workspace rules"
if [[ -d "$DOTFILES/cursor/rules" ]]; then
  run mkdir -p "$GIT_ROOT/.cursor/rules"
  for rule in "$DOTFILES/cursor/rules"/*.mdc; do
    [[ -f "$rule" ]] || continue
    name="$(basename "$rule")"
    link_path "$rule" "$GIT_ROOT/.cursor/rules/$name"
  done
fi

echo "==> OpenClaw workspace markdown"
OC_SRC="$DOTFILES/openclaw/workspace"
OC_DEST="$OPENCLAW_HOME/workspace"
if [[ -d "$OC_SRC" ]]; then
  run mkdir -p "$OC_DEST"
  # Regular copies: the gateway rejects both symlinks and hardlinks.
  for name in AGENTS.md SOUL.md IDENTITY.md USER.md; do
    if [[ -f "$OC_SRC/$name" ]]; then
      link_path "$OC_SRC/$name" "$OC_DEST/$name" copy
    fi
  done
  echo "==> OpenClaw workspace skills"
  link_children "$OC_SRC/skills" "$OC_DEST/skills" "openclaw skills"
else
  echo "skip openclaw: missing $OC_SRC" >&2
fi

echo "done."
