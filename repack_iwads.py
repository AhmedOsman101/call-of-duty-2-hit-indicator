#!/usr/bin/env python
"""Repack localized_english_iw15.iwd from the repo's localizedstrings/*.str files."""
import sys
import zipfile
from pathlib import Path

REPO = Path(__file__).resolve().parent
IWD = REPO / "localized_english_iw15.iwd"
STR_DIR = REPO / "localizedstrings"


def main() -> None:
    if not STR_DIR.is_dir():
        sys.exit(f"No localizedstrings dir at {STR_DIR}")

    strs = sorted(STR_DIR.glob("*.str"))
    if not strs:
        sys.exit(f"No .str files in {STR_DIR}")

    with zipfile.ZipFile(IWD, "w", compression=zipfile.ZIP_DEFLATED) as z:
        for p in strs:
            arcname = f"localizedstrings/{p.name}"
            z.write(p, arcname)
            print(f"  + {arcname} ({p.stat().st_size} bytes)")

    print(f"Repacked {IWD.name} ({IWD.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
