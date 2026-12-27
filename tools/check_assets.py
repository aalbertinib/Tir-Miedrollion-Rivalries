#!/usr/bin/env python3
"""Every image, sound, font, shader, icon, sound effect and drawing script of the game has a row in docs/assets.csv.

  python3 -I tools/check_assets.py

Lists what has no row (exit 1) and the rows whose file or entry is gone.
"""
import csv
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
EXT = {".png", ".ico", ".svg", ".jpg", ".webp", ".wav", ".mp3", ".ogg", ".ttf", ".otf", ".gdshader"}
DRAW = re.compile(r"\bdraw_(?!set_transform|\w*_mode\b)\w+\(")
NO_ROW = {"icons.gd", "look.gd", "render_warm.gd"}  # icon table, house shapes (icon:em_*), invisible warm-up


def keys(path: str, table: str, line: str) -> set[str]:
    body = (ROOT / path).read_text(encoding="utf-8").split(f"const {table} := {{", 1)[1].split("\n}", 1)[0]
    return set(re.findall(line, body, re.M))


def main() -> int:
    rows = list(csv.DictReader((ROOT / "docs/assets.csv").open(encoding="utf-8")))
    ids = {r["id"] for r in rows}
    files = {p for p in [*(ROOT / "assets").rglob("*"), *ROOT.glob("icon.*")] if p.suffix in EXT}
    entries = {"icon:" + k for k in keys("scripts/ui/theme/icons.gd", "SHAPES", r'^\t"(\w+)":')}
    entries |= {"icon:" + k for k in keys("scripts/ui/theme/icons.gd", "ART", r'"(\w+)": Art\.')}
    entries |= {"sound:" + k for k in keys("scripts/ui/fx/sfx.gd", "MIX", r'"(\w+)": \[')}
    files |= {p for p in (ROOT / "scripts/ui").rglob("*.gd") if p.name not in NO_ROW and DRAW.search(p.read_text(encoding="utf-8"))}
    listed: set[Path] = set()
    gone = sorted(i for i in ids if i.startswith(("icon:", "sound:")) and i not in entries)
    for r in rows:
        for pattern in r["file"].split("; "):
            found = set(ROOT.glob(pattern))
            listed |= found
            if not found:
                gone.append(f"{r['id']} ({pattern})")
    missing = sorted(str(p.relative_to(ROOT)) for p in files - listed) + sorted(entries - ids)
    print("No row in docs/assets.csv:", ", ".join(missing) or "none")
    print("Row without its asset (removed, or on another branch):", ", ".join(gone) or "none")
    return 1 if missing else 0


if __name__ == "__main__":
    sys.exit(main())
