# Cursor adapters

Reusable instruction text lives in `~/git/agents`. This folder holds always-on rules for Cursor. Skills are shared by all agents and live in `agent-skills/`.

## Layout

| Path in dotfiles | Installed to | Purpose |
|------------------|--------------|---------|
| `agent-skills/` | `~/.claude/skills/`, `~/.agents/skills/` | Skills for Claude, Codex and other agents. Each `SKILL.md` points at `~/git/agents` |
| `cursor/rules/` | `~/git/.cursor/rules/` | Always-on Cursor rules that point at `~/git/agents` |
| `openclaw/workspace/` | `~/.openclaw/workspace/` | OpenClaw workspace adapter (see [../openclaw/README.md](../openclaw/README.md)) |

## Install

**One command (any machine):**

```bash
bash ~/git/dotfiles/scripts/link_ai_markdown.sh
```

`~/git/agents` must already be checked out. The linker does not copy instruction text.

**Agent chat:** *symlink the AI markdown files from dotfiles* (runs the
`link-ai-markdown` skill → same script).

**Ansible:**

```bash
cd ~/git/dotfiles/scripts
ansible-playbook playbook.yml --tags=agent-skills --ask-become-pass
# stow tag also runs apply_stow.py, which calls the same linker at the end
ansible-playbook playbook.yml --tags=stow --ask-become-pass
```

`link_cursor_rules.sh` is a thin alias for `link_ai_markdown.sh`.

## Why a link script?

`~/.claude/skills/` and `~/.openclaw/workspace/` already exist with other
content, so GNU stow cannot own those trees. The script symlinks each managed
entry individually and backs up colliding real files under
`~/dotfiles-backup/ai-markdown/`.

Claude loads skills from `~/.claude/skills/`; Codex and other agents use `~/.agents/skills/`. Rules apply when the workspace root is
`~/git`. OpenClaw reads `~/.openclaw/workspace/`.

## Usage

```text
implement TJW-242
```

→ **vikunja-ticket** adapter, which follows `~/git/agents/tools/vikunja-ticket.md`.

```text
symlink the AI markdown files from dotfiles
```

→ **link-ai-markdown** skill.
