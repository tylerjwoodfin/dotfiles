---
name: life-ops
description: >-
  Use Tyler's life-ops MCP tools (Cabinet, RemindMail, foodlog, milestone,
  Immich) instead of ad-hoc shell. Trigger when the user asks to get/set Cabinet
  config, save a reminder, log food, add a milestone, or search Immich photos.
---

# Life-ops

Follow `~/git/agents/tools/life-ops.md`.

These tools come from the `life-ops` MCP server. Find them with whatever tool discovery your agent provides (search for `life-ops`, `cabinet_get`, or `remind_save`) and check their schemas before calling them.

If the server is not connected, say so and point to `~/git/tools/lifeops-mcp/README.md` for setup.
