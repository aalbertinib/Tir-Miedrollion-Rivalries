"""Copy the unit sprites (unpacked « GdG units » archive) into assets/units/.

  uv run --no-project --with pillow --with numpy python tools/import_units.py "<GdG units folder>"

Output: assets/units/<colour>/<key>.png (RGBA 55×55) and assets/units/pnj/<key>.png.
The sets listed in recolour_units.py are then recoloured from « yellow ».
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

import recolour_units

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "units"

SETS = ["BLUE", "DGREEN", "GRAY", "GREEN", "LBLUE", "LGREEN", "ORANGE", "PINK", "RED", "VIOLET", "YELLOW"]
KEYS = {
    "levee": "Levee", "dhuir": "HommesDarmes", "arch": "ArcherLibre", "garde": "GardesSaigdhuir02",
    "varh": "Varrhliges", "curie": "DhuirsCurie",
    "dip_m": "DiplomateM", "dip_f": "DiplomateF", "str_m": "StrategeM02", "str_f": "StrategeF",
    "cha_m": "ChampionM", "cha_f": "ChampionF",
}
PNJ = {"rout": "Routiers 00", "freohild": "Freohild Hautecime", "reynalt": "Reynalt Carmes", "veinhild": "Veinhild Lucerne"}


def find(folder: Path, base: str) -> Path:
    for f in folder.glob("*.png"):
        if f.stem.split(" ")[0].lower() == base.lower():
            return f
    raise SystemExit(f"introuvable : {folder.name}/{base}")


def load(p: Path) -> np.ndarray:
    return np.array(Image.open(p).convert("RGBA"))


def main() -> None:
    src = Path(sys.argv[1])
    for s in SETS:
        d = OUT / s.lower()
        d.mkdir(parents=True, exist_ok=True)
        for k, base in KEYS.items():
            Image.fromarray(load(find(src / s, base))).save(d / f"{k}.png")
    recolour_units.main()
    d = OUT / "pnj"
    d.mkdir(parents=True, exist_ok=True)
    for k, name in PNJ.items():
        Image.fromarray(load(src / "PNJ" / f"{name}.png")).save(d / f"{k}.png")
    print("ok :", OUT)


if __name__ == "__main__":
    main()
