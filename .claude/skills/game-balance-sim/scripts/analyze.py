"""analyze.py <res-dir> <name>...: one line per run (victory types, house/profile win rates, spec win rate with Wilson 95% CI)."""
import json, math, sys, collections as C

HOUSES = ["ceste", "pertuisane", "contus", "bravecoeur", "framee"]  # GameData.PLAYERS; spec seat = HOUSES[(seed//7919-1)%5]


def wilson(k, n, z=1.96):
    if n == 0:
        return (0, 0, 0)
    p = k / n; d = 1 + z * z / n; c = (p + z * z / (2 * n)) / d
    h = z * math.sqrt(p * (1 - p) / n + z * z / (4 * n * n)) / d
    return p, c - h, c + h


def load(f):
    return [json.loads(l) for l in open(f)]


def summary(G):
    n = len(G)
    why = C.Counter(g["why"] for g in G)
    hw = C.Counter(g["winner"] for g in G)
    seats, wins, src, tot = C.Counter(), C.Counter(), C.Counter(), 0
    for g in G:
        for h, d in g["houses"].items():
            seats[d["ai"]] += 1
            wins[d["ai"]] += g["winner"] == h
        if g["winner"]:
            w = g["houses"][g["winner"]]
            src.update(w["src"]); tot += w["pr"]
    house = {h: wilson(hw[h], n) for h in HOUSES}
    return {"n": n, "why": {k: v / n for k, v in why.items()}, "house": house,
            "spread": max(v[0] for v in house.values()) - min(v[0] for v in house.values()),
            "seat": {i: wilson(sum(1 for g in G if g["winner"] and g["order"].index(g["winner"]) == i), n)[0] for i in range(5)},
            "prof": {p: wilson(wins[p], seats[p]) for p in seats},
            "war_share": (src["Batailles"] + src["Capitales"]) / tot if tot else 0}


def spec(G):
    k = sum(1 for g in G if g["winner"] == HOUSES[(g["seed"] // 7919 - 1) % 5])
    return wilson(k, len(G))


if __name__ == "__main__":
    res = sys.argv[1]
    for name in sys.argv[2:]:
        s = summary(load(f"{res}/{name}.jsonl"))
        line = f"{name:14} n={s['n']} " + " ".join(f"{k[:12]}={v:.3f}" for k, v in s["why"].items())
        line += f" war={s['war_share']:.2f} spread={s['spread']:.3f} | " + " ".join(f"{h[:4]}={v[0]:.3f}" for h, v in s["house"].items())
        line += " | " + " ".join(f"{p[:4]}={v[0]:.3f}" for p, v in s["prof"].items())
        try:
            w = spec(load(f"{res}/{name}_spec.jsonl")); line += f" | spec={w[0]:.3f} [{w[1]:.3f}-{w[2]:.3f}]"
        except FileNotFoundError:
            pass
        print(line)
