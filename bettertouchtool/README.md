# BetterTouchTool

Gestures and shortcuts are shared between Macs as one exported preset, [shared.bttpreset](shared.bttpreset). Nothing syncs automatically: export on the Mac where you made the change, import on the others.

The preset is called `Universal-Tyler-BTT` in BetterTouchTool. The script finds it by that name, so keep the name the same on every Mac.

## After changing a gesture or shortcut

On the Mac where you made the change, with BetterTouchTool open:

```bash
cd ~/git/dotfiles
git pull
bash scripts/btt_preset.sh export
git diff bettertouchtool/
```

This repo is public, so check the diff for anything private (passwords, text snippets, scripts) before you commit and push.

## Re-import on another Mac

With BetterTouchTool open, in a terminal on that Mac (not over SSH):

```bash
cd ~/git/dotfiles
git pull
bash scripts/btt_preset.sh import
```

- This replaces everything in that Mac's `Universal-Tyler-BTT` preset. Export first if it has changes you want to keep.
- It takes a few seconds to apply.
- If macOS asks whether the terminal may control BetterTouchTool, allow it. If the command times out, look for that prompt.

To import by hand, double-click `shared.bttpreset`.

## First time on a Mac

1. In BetterTouchTool's settings, turn off iCloud sync.
2. If your gestures are already there under another preset name, such as `Default`, rename that preset to `Universal-Tyler-BTT`. Otherwise both presets can be active and gestures may fire twice.
3. Run the import above.

Only triggers are exported. General settings and the license are not.

## Why not iCloud sync or a folder copy?

- **iCloud sync** got stuck merging on two Macs at once and used a full CPU core on each (TJW-499). To check for it: `top -o cpu`.
- **`apply_stow.py`** used to copy the whole live folder in whichever direction looked newer, so a `git pull` could overwrite newer settings.
