#!/usr/bin/env bash
# Export or import the shared BetterTouchTool preset. See bettertouchtool/README.md.
set -euo pipefail

PRESET_NAME="${BTT_PRESET_NAME:-Universal-Tyler-BTT}"
PRESET_UUID="C0D4530F-C2F7-438B-9155-F2C6162CE72A"
PRESET_FILE="$(cd "$(dirname "$0")/.." && pwd)/bettertouchtool/shared.bttpreset"

die() { echo "✗ $*" >&2; exit 1; }

# Values are passed as arguments so they are never parsed as AppleScript.
btt() {
    osascript - "$@" <<'APPLESCRIPT'
on run argv
    with timeout of 30 seconds
        tell application "BetterTouchTool"
            if item 1 of argv is "details" then
                return get_preset_details (item 2 of argv)
            else if item 1 of argv is "export" then
                return export_preset (item 2 of argv) outputPath (item 3 of argv) compress false includeSettings false
            else
                return import_preset (item 2 of argv)
            end if
        end tell
    end timeout
end run
APPLESCRIPT
}

# Fail unless the file is a preset with triggers; print how many it has.
count_triggers() {
    python3 -I - "$1" <<'PYTHON'
import json, sys
try:
    with open(sys.argv[1], encoding="utf-8") as f:
        apps = json.load(f).get("BTTPresetContent", [])
except (OSError, ValueError, AttributeError) as e:
    sys.exit(f"unreadable preset: {e}")
count = sum(len(app.get("BTTTriggers", [])) for app in apps)
if not count:
    sys.exit("preset has no triggers")
print(count)
PYTHON
}

# BetterTouchTool picks one silently when several presets share a name, so
# anything but a single match is an error.
require_one_preset() {
    btt details "$PRESET_NAME" | python3 -I -c '
import json, sys
name = sys.argv[1]
try:
    data = json.load(sys.stdin)
except ValueError:
    data = []
data = data if isinstance(data, list) else [data]
found = sum(1 for p in data if p.get("name") == name)
if found != 1:
    sys.exit(f"Need exactly one preset named \"{name}\", found {found}.")' "$PRESET_NAME"
}

# Exports carry a random preset UUID, and every import assigns a new one. Write a
# fixed one so diffs stay small. Imports replace the preset with the same name.
set_uuid() {
    python3 -I - "$1" "$PRESET_UUID" <<'PYTHON'
import re, sys
path, uuid = sys.argv[1:]
with open(path, encoding="utf-8") as f:
    text = f.read()
text, n = re.subn(r'("BTTPresetUUID"\s*:\s*")[^"]*"', lambda m: m[1] + uuid + '"', text)
if n != 1:
    sys.exit(f"expected one BTTPresetUUID, found {n}")
with open(path, "w", encoding="utf-8") as f:
    f.write(text)
PYTHON
}

[ "$(uname)" = "Darwin" ] || die "BetterTouchTool only runs on macOS."
case "${1:-}" in export | import) ;; *) die "usage: $0 export|import" ;; esac
pgrep -xq BetterTouchTool || die "Open BetterTouchTool first."

if [ "$1" = export ]; then
    require_one_preset || die "Not exporting."
    tmp="$(mktemp -d)"
    trap 'rm -rf "$tmp"' EXIT
    btt export "$PRESET_NAME" "$tmp/shared.bttpreset" >/dev/null
    count="$(count_triggers "$tmp/shared.bttpreset")" || die "Export failed; kept the existing file."
    set_uuid "$tmp/shared.bttpreset" || die "Export failed; kept the existing file."
    mv "$tmp/shared.bttpreset" "$PRESET_FILE"
    echo "✓ Exported $count triggers to $PRESET_FILE"
    echo "  This repo is public: check git diff for private data before committing."
else
    [ -f "$PRESET_FILE" ] || die "No preset at $PRESET_FILE. Run export first."
    count="$(count_triggers "$PRESET_FILE")" || die "Not importing."
    btt import "$PRESET_FILE" >/dev/null
    echo "✓ Sent $count triggers to BetterTouchTool (takes a few seconds to apply)"
fi
