---
name: link-ai-markdown
description: >-
  Symlink shared agent skills (Claude, Codex, others) and OpenClaw workspace AI markdown from
  ~/git/dotfiles onto this machine. Use when the user says symlink the AI
  markdown files from dotfiles, link AI skills, apply agent skills from
  dotfiles, wire OpenClaw AGENTS.md, or similar.
---

# Link AI markdown from dotfiles

Reusable instruction text lives in **`~/git/agents`**. This repo owns the shared agent skills, the OpenClaw adapters, and the linker. Live paths are symlinks to those adapters.

## Do this

1. Confirm both repos exist. If missing, clone them first (Tyler's GitHub: `tylerjwoodfin/dotfiles`, `tylerjwoodfin/agents`). `agents` must be at `~/git/agents`.
2. Run:

```bash
bash ~/git/dotfiles/scripts/link_ai_markdown.sh
```

Optional dry run:

```bash
bash ~/git/dotfiles/scripts/link_ai_markdown.sh --dry-run
```

3. Show the user what was linked (script stdout). Do not invent alternate destinations.

## What it links

| Source in dotfiles | Destination |
|--------------------|-------------|
| `agent-skills/*` | `~/.claude/skills/` (Claude) and `~/.agents/skills/` (Codex and other agents) |
| `agent-rules/AGENTS.md` | `~/.claude/rules/dotfiles.md` and `~/.codex/AGENTS.md` (always-on rules) |
| `openclaw/workspace/{AGENTS,SOUL,IDENTITY,USER}.md` | `~/.openclaw/workspace/` (regular copies — OpenClaw rejects symlink and hardlink bootstrap files) |
| `openclaw/workspace/skills/*` | `~/.openclaw/workspace/skills/` (symlinks) |

Existing **real files** at a destination are moved once under `~/dotfiles-backup/ai-markdown/` before linking. Already-correct links are left alone.

## Do not

- Edit or commit skills that an agent installs itself (such as `~/.claude/skills/synced/` or `~/.codex/skills/.system/`).
- Commit secrets (`openclaw.json`, bot tokens, API keys).
- Copy files instead of running the script (breaks the single-source model).
- Link `DREAMS.md`, `MEMORY.md`, or `memory/` (machine-local / generated).

## After linking

OpenClaw may need a gateway restart only if skills were missing before; usually not required for markdown-only updates:

```bash
~/git/tools/openclaw/openclaw-gateway gateway restart
```

(Only if the user wants a restart.)
