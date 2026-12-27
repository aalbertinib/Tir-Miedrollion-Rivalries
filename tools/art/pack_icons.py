#!/usr/bin/env python3
"""Icon pack → assets/icons/<icon of the game>.png: stray specks removed, empty margins cut, made square,
blue cloth dyed red (dark blue is lost on the game's slate).

  python3 -I tools/art/pack_icons.py <pack folder>

Needs Pillow. Nothing is scaled: Icons.tex does it for the screen.
"""
import sys
from pathlib import Path

from PIL import Image

OUT = Path(__file__).resolve().parents[2] / "assets/icons"
NAMES = {
    "Attack": "attack", "Banner": "banner", "CardAttack": "card_attack", "CardDefence": "card_defence", "Coin": "coin",
    "Dice": "dice", "Diplomacy": "letter", "Duel": "duel", "Ether": "ether", "Eye": "eye", "Flag_Down": "flag_down",
    "Game": "game", "Garrison": "garrison", "Heart": "heart", "HelmCombatSkill": "helm", "Heroes": "heroes", "Hide": "hide",
    "Home": "home", "IconFont": "diamond", "Hourglass": "hourglass", "Influence02": "influence", "Influence_fill": "influence_fill",
    "Kingdom02": "crown", "Lock": "lock", "Map": "map", "Move": "move", "Orders": "orders", "Prestige": "prestige",
    "Quest": "quest", "Recruitement": "recruit", "Rules": "rules", "Supply": "supply", "Tutorial": "tutorial", "Warn": "warn",
}  # not used: Coin_02
SEEN = 24     # alpha from which a pixel counts
SPECK = 0.04  # smaller than this share of the largest patch: removed

DYE = {"flag_down": (1.3, 0.34, 0.28)}  # blue cloth → its light × this


def dye(im: Image.Image, to: tuple[float, float, float]) -> Image.Image:
    px = im.load()
    for x in range(im.width):
        for y in range(im.height):
            r, g, b, a = px[x, y]
            blue = min(max((max(g, b) - r) / max(g, b, 1) * 5.0, 0.0), 1.0)
            light = max(g, b)
            px[x, y] = (*(min(round(c + (light * k - c) * blue), 255) for c, k in zip((r, g, b), to)), a)
    return im


def patches(im: Image.Image) -> list[set[tuple[int, int]]]:
    a = im.getchannel("A").load()
    left = {(x, y) for x in range(im.width) for y in range(im.height) if a[x, y] > SEEN}
    out = []
    while left:
        todo = [left.pop()]
        patch = set(todo)
        while todo:
            x, y = todo.pop()
            for q in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if q in left:
                    left.remove(q)
                    patch.add(q)
                    todo.append(q)
        out.append(patch)
    return out


def clean(im: Image.Image) -> Image.Image:
    found = patches(im)
    most = max(map(len, found))
    kept = set().union(*(p for p in found if len(p) >= most * SPECK))
    near = {(x + i, y + j) for x, y in kept for i in range(-3, 4) for j in range(-3, 4)}
    px = im.load()
    for x in range(im.width):
        for y in range(im.height):
            if (x, y) not in near:
                px[x, y] = (0, 0, 0, 0)
    xs, ys = [p[0] for p in kept], [p[1] for p in kept]
    cut = im.crop((max(min(xs) - 1, 0), max(min(ys) - 1, 0), min(max(xs) + 2, im.width), min(max(ys) + 2, im.height)))
    side = max(cut.size)
    out = Image.new("RGBA", (side, side))
    out.paste(cut, ((side - cut.width) // 2, (side - cut.height) // 2))
    return out


def main() -> None:
    OUT.mkdir(exist_ok=True)
    for src, name in NAMES.items():
        im = clean(Image.open(Path(sys.argv[1]) / f"{src}.png").convert("RGBA"))
        if name in DYE:
            im = dye(im, DYE[name])
        im.save(OUT / f"{name}.png", optimize=True)


if __name__ == "__main__":
    main()
