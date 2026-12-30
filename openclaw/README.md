# OpenClaw workspace (versioned in dotfiles)

OpenClaw bootstrap files and plugin skills live here and are linked into
`~/.openclaw/workspace/` by `scripts/link_ai_markdown.sh`.

Reusable instructions (safety, homelab docs, host SSH, closing Mac apps) live in
`~/git/agents`. `workspace/AGENTS.md` points at those files and does not copy them.

## Layout

| Path | Linked to | Notes |
|------|-----------|-------|
| `workspace/AGENTS.md` | `~/.openclaw/workspace/AGENTS.md` | Behavior / diary / food / heartbeat |
| `workspace/SOUL.md` | `~/.openclaw/workspace/SOUL.md` | Persona |
| `workspace/IDENTITY.md` | `~/.openclaw/workspace/IDENTITY.md` | Name / vibe |
| `workspace/USER.md` | `~/.openclaw/workspace/USER.md` | Stable user directives |
| `workspace/skills/*` | `~/.openclaw/workspace/skills/*` | OpenClaw skills (diary, food, words, amazon-grocery, etsy, …) |

**Not versioned here:** `DREAMS.md`, `MEMORY.md`, `memory/`, runtime config under
`~/.openclaw/openclaw.json` (secrets).

Plugin **code** stays in `~/git/tools/openclaw/` (diary, food, words). After a plugin
install, re-run `link_ai_markdown.sh` so workspace skills stay pointed at
dotfiles.

## Apply

```bash
bash ~/git/dotfiles/scripts/link_ai_markdown.sh
```

Or ask your agent: *“symlink the AI markdown files from dotfiles”* (skill
`link-ai-markdown`).
