"""Recolour the unit sprites of the house colours that have no drawing of their own.

  uv run --no-project --with pillow --with numpy python tools/recolour_units.py

Reads the hues from SETS in scripts/ui/theme/look.gd. The pixels that differ between the yellow
and red sets are the cloth: they take the new hue at the light and shade of the yellow set.
"""
import re
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "units"
RECOLOURED = ["gray", "lblue", "pink", "violet", "lgreen", "olive", "dgreen", "brown"]
LUMA = np.array([0.3, 0.59, 0.11])
DARK = 0.2   # hue darker than this: lifted more, so the folds still show


def hues() -> dict:
    src = (ROOT / "scripts/ui/theme/look.gd").read_text(encoding="utf-8")
    return dict(re.findall(r'"(\w+)": "#(\w{6})"', src.split("const SETS := {")[1].split("}")[0]))


def load(p: Path) -> np.ndarray:
    return np.array(Image.open(p).convert("RGBA"))


def main() -> None:
    hue = hues()
    for s in RECOLOURED:
        c = np.array([int(hue[s][i:i + 2], 16) for i in (0, 2, 4)]) / 255
        c = np.clip(c * 1.45 + 0.07 if c @ LUMA < DARK else c * 1.25 + 0.04, 0, 1)
        (OUT / s).mkdir(parents=True, exist_ok=True)
        for f in sorted((OUT / "yellow").glob("*.png")):
            y, r = load(f), load(OUT / "red" / f.name)
            cloth = (np.abs(y[..., :3].astype(int) - r[..., :3].astype(int)).sum(axis=2) > 30) & (y[..., 3] > 0)
            k = np.clip(y[cloth][:, :3] @ LUMA / 255 / 0.82, 0.25, 1.15)[:, None]
            y[cloth, :3] = np.clip((c * np.minimum(k, 1) + np.maximum(k - 1, 0) * 1.2) * 255, 0, 255).astype(np.uint8)
            Image.fromarray(y).save(OUT / s / f.name)
    print("ok :", ", ".join(RECOLOURED))


if __name__ == "__main__":
    main()
