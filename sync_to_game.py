#!/usr/bin/env python
"""Sync mod files from the git repo to the installed game mod directory."""
import shutil
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parent
GAME = Path("E:/Call of Duty 2/mods/hitindicator")
SKIP = {".git", ".vscode", "__pycache__"}


def main() -> None:
    if not GAME.is_dir():
        sys.exit(f"Game mod dir not found: {GAME}")

    for item in sorted(REPO.iterdir()):
        if item.name in SKIP:
            continue
        dst = GAME / item.name
        if item.is_dir():
            shutil.copytree(
                item, dst,
                ignore=shutil.ignore_patterns(*SKIP, "*.pyc"),
                dirs_exist_ok=True,
            )
        else:
            shutil.copy2(item, dst)
        print(f"  -> {item.name}")

    print(f"Synced to {GAME}")


if __name__ == "__main__":
    main()
