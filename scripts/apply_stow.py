#!/usr/bin/env python3
"""
Apply stow configuration.

This script manages dotfiles using GNU stow and handles conflicts by moving
them to a backup directory. BetterTouchTool is handled separately; see
bettertouchtool/README.md.
"""
import subprocess
import re
import os
import shutil
from pathlib import Path

# Config
HOME = Path.home()
DOTFILES = HOME / "git" / "dotfiles"
BACKUP_DIR = HOME / "dotfiles-backup"

# Find stow in common locations (needed for cron jobs with limited PATH)
STOW_PATHS = [
    "/opt/homebrew/bin/stow",  # Apple Silicon Mac (Homebrew)
    "/usr/local/bin/stow",  # Intel Mac (Homebrew)
    "/usr/bin/stow",  # Linux (apt/yum/dnf)
    "stow",  # Fallback to PATH
]


def get_stow_path():
    """Find the stow executable in common locations."""
    for path in STOW_PATHS:
        if path == "stow":
            # Check if it's in PATH
            found = shutil.which("stow")
            if found:
                return found
        elif os.path.exists(path):
            return path
    return None


STOW_EXECUTABLE = get_stow_path()
STOW_CMD = [
    STOW_EXECUTABLE if STOW_EXECUTABLE else "stow",
    "-v",
    "--dotfiles",
    f"--target={HOME}",
    "--restow",
    "--ignore=^\\.git(ignore|config)?$",
    "--ignore=BetterTouchTool",
    ".",
]

# Ensure backup directory exists
BACKUP_DIR.mkdir(exist_ok=True)


def check_stow_available():
    """Check if stow command is available."""
    return STOW_EXECUTABLE is not None


def run_stow():
    """Run stow and return its stdout+stderr text."""
    try:
        result = subprocess.run(
            STOW_CMD,
            cwd=DOTFILES,
            text=True,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            check=False,
        )
        return result.stdout
    except FileNotFoundError:
        return None


def parse_conflicts(output):
    """Extract conflicted file paths from stow output."""
    pattern = re.compile(r"over existing target ([^ ]+)")
    return pattern.findall(output)


def move_conflicts(conflicts):
    """Move conflicting files to backup dir, preserving relative paths."""
    moved = []
    for rel_path in conflicts:
        src = HOME / rel_path
        dest = BACKUP_DIR / rel_path
        if src.exists():
            dest.parent.mkdir(parents=True, exist_ok=True)
            src.rename(dest)
            moved.append(rel_path)
    return moved


def configure_iterm2():
    """
    Configure iTerm2 to load preferences from ~/git/dotfiles/iterm2.
    Uses iTerm2's supported custom preferences folder (not symlinked plist).
    Only runs on macOS (Darwin).
    """
    if os.uname().sysname != "Darwin":
        return None

    iterm2_prefs_dir = str(DOTFILES / "iterm2")
    if not (DOTFILES / "iterm2").exists():
        return None

    # Remove symlink if present (migration from old stow-based setup)
    plist_path = HOME / "Library" / "Preferences" / "com.googlecode.iterm2.plist"
    if plist_path.exists() and plist_path.is_symlink():
        plist_path.unlink()

    try:
        subprocess.run(
            [
                "defaults",
                "write",
                "com.googlecode.iterm2",
                "PrefsCustomFolder",
                "-string",
                iterm2_prefs_dir,
            ],
            check=True,
            capture_output=True,
        )
        subprocess.run(
            [
                "defaults",
                "write",
                "com.googlecode.iterm2",
                "LoadPrefsFromCustomFolder",
                "-bool",
                "true",
            ],
            check=True,
            capture_output=True,
        )
        print("✓ iTerm2 configured to load preferences from ~/git/dotfiles/iterm2")
        return True
    except subprocess.CalledProcessError as e:
        print(f"✗ Failed to configure iTerm2: {e}")
        return False


def main():
    """Main function to apply stow and handle conflicts."""
    # Check if stow is available
    if not check_stow_available():
        print("✗ Error: stow command not found")
        print("Please install GNU stow:")
        print("  - macOS: brew install stow")
        print("  - Ubuntu/Debian: sudo apt-get install stow")
        print("  - Fedora: sudo dnf install stow")
        return 1

    all_moved = []
    while True:
        output = run_stow()
        if output is None:
            print("✗ Error: Failed to run stow command")
            return 1
        conflicts = parse_conflicts(output)
        if not conflicts:
            break
        moved = move_conflicts(conflicts)
        all_moved.extend(moved)

    if all_moved:
        print("Moved the following conflicting files to ~/dotfiles-backup:\n")
        for f in all_moved:
            print(f"  {f}")
    else:
        print("No conflicts found. Stow completed cleanly.")

    # Configure iTerm2 custom preferences folder (macOS only)
    configure_iterm2()

    # Agent skills + OpenClaw AI markdown (see README.md, openclaw/README.md)
    link_script = DOTFILES / "scripts" / "link_ai_markdown.sh"
    if link_script.is_file():
        subprocess.run(["bash", str(link_script)], check=False)

    return 0


if __name__ == "__main__":
    import sys

    sys.exit(main())
