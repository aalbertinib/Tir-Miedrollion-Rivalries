---
name: game-balance-sim
description: Balance check of Tir-Miedrollion victory conditions, houses and AI styles via mass AI-vs-AI headless sims, restricted play and parameter sensitivity; FR report.
---

# Game balance by simulation (Tir-Miedrollion)

Use when asked: is a victory type, house, AI style or strategy too strong or too weak, or what rule change would fix it. Read-only on the game: never change `scripts/` for the study; tweaks live in a throwaway copy. Code changes only when the user asks.

## Tooling (`scripts/` next to this file)

- `setup.sh <sim-dir>` (needs `GODOT`): copies the repo, applies `game.gd.diff` + `ai.gd.diff`, adds `sim.gd`, imports.
  - `game.gd.diff` adds `Game.T` tunables: `cap`, `dem`, `bat`, `bat_cap`, `ally`, `lose`, `q1`, `q2`, `dq`, `maj`, `ally_round`, `inf10_pr`, `curie10_pr`, `diplo_win`, `pr_win`, `quest_every`, `extra` / `nextra` (start units per house / neutral).
  - `ai.gd.diff` adds profile `pur_diplo` (influence first, attacks only with edge 3).
  - Diffs made on v0.6.1 (develop 99ba562). If `patch` fails, redo the tunables by hand: every `_gain_pr(` and `CAPITAL_MAJORITY` in `scripts/core/game.gd`.
- `sim.gd`: `--design=random|same:<profile>|spec:<profile>:<field|random>`, `--n`, `--start`, `--tune=<json>`, `--out`. One JSON line per game (winner, why, order, per house: ai, pr, pr_src, cap, prov, allies, integ, r, units, home, tally; fallen, capown). `spec` puts the specialist on `GameData.PLAYERS[i % 5]`.
- `run.sh <name> <design> <n> [tune]` (needs `SIM`, `GODOT`; `OUT`, `JOBS`=4): ≈1000 games/min on 4 cores.
- `analyze.py <res-dir> <name>...`: victory types, Prestige war share, house and profile win rates, house spread, spec win rate, Wilson 95% intervals. Run with `python3 -I`.
- Long batches: a bash script under `nohup bash x.sh &` (not `sh`), wait in the background.
- Godot 4.7.1 linux: github.com/godotengine/godot/releases/download/4.7.1-stable/Godot_v4.7.1-stable_linux.x86_64.zip

## Process

1. Read the victory rules and every Prestige source: `scripts/core/game.gd` (`end_turn`, `_final_scoring`, `_gain_pr(`), `scripts/core/ai.gd` (`PROFILES`, `step`), `scripts/data/data.gd`, the game aid's barème.
2. Baseline designs:
   - `random`, 4000 games: house, seat, style, victory type, the winner's Prestige sources;
   - `same:<profile>` ×4, 1000 each: house effect alone;
   - restricted play `spec:<strategy>:random`, 1000: a strategy is viable near 1/players (20 %).
3. Structural ceiling by hand: the most Prestige each path can give, against the winner's median. It does not depend on the AI.
4. Sensitivity: one parameter at a time, then combinations; 2000 `random` + 1000 `spec` each. Watch the house spread too: rule changes can widen it.
5. Every rate with its Wilson interval (±1.3 pts at 4000 games, ±2.5 at 1000). Say what is inferred (map causes) and what is measured.
6. French Claude Doc: En bref, Méthode, Types de victoire et sources du Prestige, Maisons / ordre / styles, Pourquoi (plafond), Variantes testées (tableau), Propositions classées, Limites, Sources. Key numbers into project memory.

## Last results (2026-12-16, v0.6.1)

Report: https://claude.ai/artifact/URfdhcsnoijNA6UqrYpk6X. 85 % of the winner's Prestige is war; pure diplomacy wins 2.4 %; peaceful ceiling 33 vs winner median 39; Framée 32 %, Pertuisane 12 %; Pertuisane +1 Dhuir: spread 19 → 10 pts. Rerun the baseline after any rule change and compare.

## Limits to state every time

- AI games, not humans: trends, not exact values. The specialist AI is written for the test.
- House-gap causes are inferred from the map unless measured.

## Sources (checked by search 2026-12-16; full text not reread)

- Jaffe et al., "Evaluating Competitive Game Balance with Restricted Play", AIIDE 2012: https://ojs.aaai.org/index.php/AIIDE/article/view/12513
- de Mesentier Silva, Lee, Togelius, Nealen, "AI-based playtesting of contemporary board games", FDG 2017: https://dblp.uni-trier.de/rec/conf/fdg/SilvaLTN17.html
- de Mesentier Silva et al., "Exploring Gameplay With AI Agents", arXiv 1811.06962
- Holmgård et al., "Automated Playtesting with Procedural Personas through MCTS with Evolved Heuristics", arXiv 1802.06881
- Schreiber, Romero, *Game Balance*, CRC Press: https://www.routledge.com/9781498799577
- Sirlin, "Balancing Multiplayer Games": https://www.sirlin.net/articles/balancing-multiplayer-games-part-1-definitions
- Wilson, "Probable Inference, the Law of Succession, and Statistical Inference", JASA 1927

Add a source only after a search found it or you opened it; never from memory.
