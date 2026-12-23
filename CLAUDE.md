# Tir-Miedrollion : Rivalries

_Last verified: 2026-12-15 (structure table and test commands). If something here contradicts reality, reality wins — fix this file._

*Tir-Miedrollion : Rivalries — le trône vacant d'Almyr*: a turn-based strategy game prototype in Godot 4.7 (GDScript),
French text. **You are a senior Godot 4 / GDScript developer here**; do not explain the engine basics.

**Before acting, restate the task** — objective, deliverable, boundaries, inputs, and **what done
looks like**. If one is missing, say which and ask. Protocol: `.ai_workspace/references/prompt-and-role.md`.

This file is a **router**. Conventions live in `.claude/rules/` and load with a matching file.

## Routing

| Task | Go to |
|---|---|
| Ordinary work — a fix, a small change, a refactor | just do it; the matching rule loads itself |
| A new rule or mechanic | `.ai_workspace/feature/` — its spec stage reads the game aid first |
| A bug whose cause is not obvious | `.ai_workspace/bugfix/` |
| A deliberate pass over one area | `.ai_workspace/code-health/` |
| Specs from the existing code, or are they still true | `/icm-extract` (`.ai_workspace/brownfield/`) |
| What the rules are meant to be | `docs/Tir-Miedrollion, aide de jeu.html` (the game aid `data.gd` cites; `docs/tir-miedrollion-aide-de-jeu.html` is a shorter version, without Registre, Calculs, Table, Journal) |
| How the code fits together, script by script | `docs/architecture.md` |
| A diagram of the code (architecture, flow, PR walkthrough) | `archify` / `archify-pr` skills (`.claude/skills/`); Repowise stays the code index |
| Add, replace or remove an image, icon, sound, font, shader | its row in `docs/assets.csv` (origin, author, licence), then `python -I tools/check_assets.py` |
| Unsure what to run next | `/icm-help` |
| Context stale after a change | `/icm-verify` |
| A correction that should become a rule | `/rule-capture` |
| Is a victory type, house or AI style balanced; what rule change fixes it | `/game-balance-sim` (AI-vs-AI sims, scripts in its folder) |
| A session that went wrong: fix the setup | `/icm-improve` |
| How this setup works | `.ai_workspace/README.md` |

Most work needs no stage: do not invent one.

## Structure

| Path | What it holds |
|---|---|
| `scripts/data/` | `data.gd` (`GameData`: houses, units, regions from the game aid); GENERATED `map_data.gd`, `rules_data.gd` (`tools/extract_*.py`); `flavour.gd` (mood lines under popups) |
| `scripts/core/` | `game.gd` (`Game`, rules engine, `RefCounted`, `to_state`/`load_state`), `ai.gd` (`AI`) |
| `scripts/app/main.gd` | composition root: state (`game`, selection, `house_control`, `settings`), screens (`start_game`, `build_game_ui`), the order gateway `act()` and `refresh()`; holds one component per concern (members listed in `docs/architecture.md` §4) |
| `scripts/app/` | game flow: `turn_flow.gd` (end of turn, computer turns), `map_orders.gd` (map clicks, march, attack), `input_router.gd` (shortcuts, Escape, menu), `undo_stack.gd`, `dice_flow.gd`, `learning_game.gd` (learning game, tutorial steps), `settings_controller.gd` (settings.cfg); `save_store.gd`, `save_migrate.gd` (old save formats brought up to date), `keybinds.gd` (InputMap), `updater.gd`, `licenses.gd`, `crash_report.gd`, `user_migration.gd` (copies the old « Caringie » user folder once) |
| `scripts/net/` | `net.gd` (ENet lobby, RPC), `net_link.gd` (invite codes, addresses; static), `online_session.gd` (host/join/resume, seats, player gone), `net_sync.gd` (host order checks, state sync), `relay.gd`, `relay_server.gd`, `version.gd`, `auto_reconnect.gd` |
| `scripts/ui/windows/` | one component per window, each `RefCounted` with `main` and its own state: `setup_screen`, `lobby_card`, `selection_card` (province, hero, orders, recap), `influence_window`, `end_screen`, `game_info_window`, `rules_window`, `settings_window`, `keybinds_window`, `journal_panel`, `game_master_panel`, `todo_menu`, `title_menu`, `error_window`; plus `pause_menu`, `saves_menu`, `tutorial`, `stats_view`, `dice_table` |
| `scripts/ui/components/`, `scripts/ui/map/`, `scripts/ui/theme/`, `scripts/ui/fx/` | `widgets.gd` (static label/btn/card…), `hud_panel.gd`, `panel_layout.gd` (side columns), `window_manager.gd` (panels, centre windows, interface.cfg), `notifications.gd` (popups, toasts, bell list), `rule_hints.gd` (rule-term tooltips, dotted rule links, rich text), `command_bar.gd` (bottom bar), `snackbar.gd` (short messages as closable notification cards), `players_table.gd`, `top_bar.gd`, `hero_bar.gd`, drawings `turn_bar.gd`, `prestige_chart.gd`, `influence_bar.gd`; `map_view.gd`; `ui_theme.gd` (`UITheme`), `look.gd`, `icons.gd`; `fx.gd`, `sfx.gd`, `turn_feedback.gd` (marches, bursts, voices, banners), `title_backdrop.gd` |
| `scripts/dev/` | `dev_modes.gd` (flag table `MODES`, dispatch), `dev_shots.gd` (`--shot*`), `dev_ui_tests.gd` (windowed tests), `dev_game_tests.gd` (auto/tuto/life/update tests), `dev_net_tests.gd` (`--nettest-*`), `trailer.gd` (`--trailer*` presentation videos) |
| `tools/` | Python generators, `bench.gd`, relay notes, trailer scripts, `refactor/` (split main.gd into components, check no string changed) (ignored by Godot, not exported) |
| `tests/saves/` | saves written by past versions, read by `--savetest` (not exported; never edit a published one) |
| `docs/`, `.github/workflows/` | game aid, architecture, audits; CI (load + autotest), release, pages. Releases and the invite page go to the **public** repo `aalbertinib/Tir-Miedrollion-Rivalries-Releases` (var `RELEASES_REPO`, secret `RELEASES_TOKEN`); this code repo is meant to go private. Its README is `docs/releases-repo/README.md` |
| `main.tscn`, `project.godot` | main scene, project settings |

Do not read: `.godot/` (editor cache), `.ai_workspace/.generated/`.

## Build and verify

| Purpose | Command |
|---|---|
| **Run the tests: use the runner**, one Godot process per mode in parallel (own user dir each, xvfb for windowed ones, per-mode timing, logs in `.test_logs/`, exit 1 on a failure). `quick` (default: autotest, tutotest, lifetest, paneltest, watchtest + the windowed `--*test`), `full` (+ `--shot*` + 3 online scenarios), `net`, or mode names (`animtest`); `-j N` jobs. 4 cores: quick ≈ 2 min (sequential ≈ 5.5), full ≈ 4 min (sequential ≈ 8.5). Run one mode alone only to debug it | `GODOT=<exe> tools/run_tests.sh [quick\|full\|net\|<mode>…] [-j N]` |
| After merging several branches into one: every GDScript line each branch added is still there (type annotations ignored); lists the lines gone, exit 1 if any. A line rewritten on purpose shows up too: read the list | `tools/check_merge.py <base> <branch>… [--into <ref>]` |
| Load headless; script errors print | `godot --headless --path . --quit` |
| Play | `godot --path .` |
| Smoke test: 5 seeded AI-only games, prints stats and wins per AI profile (CI runs it; `--autotest-seeds=20` for more) | `godot --headless --path . -- --autotest` |
| Tutorial stress test on the learning game (gestures out of order, dialogs, menu, theme, quit and resume, end of turn, free game after); prints failures, exit 1 if any | `godot --headless --path . -- --tutotest` |
| Real mouse clicks on the bottom bar's pop-ups, toggles, chips and menus (open, close, reopen, on the bar's top line), every dotted top bar label opens its rule; exit 1 on a failure. Needs a window (xvfb) | `godot --path . -- --clicktest` |
| March arrows: every 1- and 2-province march stays on its provinces' land, off mountains, no loop; shot_routes*.png; exit 1 on a failure. Needs a window (xvfb) | `godot --path . -- --routetest` |
| Map edges: westmost, eastmost, northmost, southmost province glide to the free area's centre at zoom 1 and 2.5 in every panel layout; shot_edge_*.png; exit 1 on a failure. Needs a window (xvfb) | `godot --path . -- --edgetest` |
| Panels overlay the map: opening or closing Sélection, Héros, Journal in every layout leaves the map rect, camera centre, zoom and board position unchanged; exit 1 on a failure. Needs a window (xvfb) | `godot --path . -- --stilltest` |
| Notifications and short-message cards keep clear of every open bar menu (Recruter, orders, heroes ring, Fenêtres, bell list) at 3 sizes × 2 scales, stay off a centre window, close by cross / click / right click, rule words in a notification open the rule and keep the card; shot_toasts_*.png; exit 1 on a failure. Needs a window (xvfb) | `godot --path . -- --toasttest` |
| Animations: a closed window leaves a fading copy, bar menus and the veil fade in, province hover tint eases in and out; shot_anim_*.png; exit 1 on a failure. Needs a window (xvfb) | `godot --path . -- --animtest` |
| Dotted means clickable: in 7 game states (capital, hero, enemy province, bell list, rules, Partie, Influence) every `[hint]` of a rich text sits in a link a real click reaches, every control drawing dots opens a rule; shot_dots_*.png; exit 1 on a failure. Needs a window (xvfb) | `godot --path . -- --dottest` |
| Rule links focus their passage: every rule term (stat, unit, aid term) opens the rules on a highlighted line citing it; exit 1 on a miss. Needs a window (xvfb) | `godot --path . -- --focustest` |
| Screen lifecycle: solo games started, left mid computer turn, resumed, palette/layout changed mid-game, 3 rounds in one run; a stale node from an old screen crashes it. Online: host `--nettest-host=2,quit` leaves at turn 4, the client must survive | `godot --headless --path . -- --lifetest` |
| Saves: written to a checked `.tmp` then swapped in, previous kept as `.bak` and read when the save is cut short or gone; missing keys, unreadable newer format, other map, mistyped state are refused; a newer save its `rv` allows opens and keeps unknown keys; every `tests/saves/` fixture (saves of past versions) is migrated, resumed, played to the end and re-saved (compatibility rules: `.claude/rules/godot/saves.md`); exit 1 on a failure | `godot --headless --path . -- --savetest` |
| Self-update unpack: an archive replaces a test folder's files (old ones as `.old`, cleanup list), an unpack cut short is rolled back at launch; exit 1 on a failure | `godot --headless --path . -- --unpacktest` |
| Hand-edited settings and layout: a text setting outside its choices is refused, a panel state with wrong types keeps sane values; exit 1 on a failure | `godot --headless --path . -- --cfgtest` |
| No human house: every house to the computer, the game plays to the end of turn 20 without stopping; exit 1 otherwise | `godot --headless --path . -- --watchtest` |
| Outside your turn, by real keys and clicks: Entrée, N, A, B, Ctrl+Z, a map click and an exchange window left open play nothing; back on your turn B and Entrée work; exit 1 on a failure. Needs a window (xvfb) | `godot --path . -- --turnlocktest` |
| Rules of 0.7.0 on a bare game: garrison, items, potion and swap, third hero, command cap, truce, pact, sales, stranded army, neutral attack; exit 1 on a failure | `godot --headless --path . -- --ruletest` |
| Side panel settings « Ouverture » / « Fermeture » (select, manual; button, right click, deselect); exit 1 on a failure | `godot --headless --path . -- --paneltest` |
| Other houses' pace: the same seeded computer round at every « Vitesse des autres maisons »; length matches the glides and pauses of its visible orders, the camera ends centred and zoomed on each, Instantané is near instant and leaves the camera; exit 1 on a failure. Timed on the game clock: `--fixed-fps 20` (the runner adds it) keeps it independent of machine load. Needs a window (xvfb) | `godot --fixed-fps 20 --path . -- --followtest` |
| Screenshots / layout overflow at ×1 and ×1.5 / palette catalogue / map « Carte » presets / march hints only (other paths, barred, too far) / learning game, every tutorial step / rules window (overview, section, search, term) / your own settings and layout, read only (`user://shot_mine.png`) (user data dir) | `godot --path . -- --shot` / `--shot-sizes`, `--shot-panels` / `--shot-catalog` / `--shot-look` / `--shot-march` / `--shot-tuto` (also checks every step at 5 window sizes × 2 scales) / `--shot-rules` / `--shot-mine` / 0.7 panels (hero sheet, capital, Armées, exchange, enemy province, Beuvron, outside your turn): `--shot-armies` |
| Online, relay, resume and self-update tests | in `.claude/rules/net/online.md` |
| **Any windowed run (`--shot*`, `--trailer`, `--nettest*` without `--headless`)** | `GODOT=<exe> tools/godot_quiet.sh -- <args>`: the window never takes focus and opens on the second monitor (`QUIET_SCREEN=<n>` picks another; off-screen with one monitor). Never launch a window with plain `godot`. |
`godot` stands for your Godot 4.7 executable (not on PATH here). `--autotest` ran clean with 4.7.1 on 2026-11-29 (5 games to turn 20, exit 0); the others were not tried.

## Working agreements

- **Never publish unasked.** Exports and uploads need the user's explicit request.
- **Long runs: keep going** until blocked on a decision, before anything destructive, or at a stage
  gate. Checklist in a file. End with **Blocked on me, Changed, Found**.
- **Short by default.** Lead with the result; no preamble, no recap of a visible change. No flattery. Hold ground.
- **Read narrowly**: `game.gd` is 1,900 lines, `main.gd` 1,300, `net.gd` 1,200, `map_view.gd` 1,300 — use offset/limit.
- **No hallucination.** Verify against the source or a run; say "unverified" plainly, and where you
  looked. Before claiming done: `.ai_workspace/references/verification.md`.
- **No secrets or machine-local data in a tracked file** (`.claude/rules/general/secrets-and-privacy.md`).

## Compact instructions

Preserve: the task and its acceptance criteria, the task-list file, files modified and why, the
user's decisions, open questions. Drop: exploration logs, listings, superseded tool output.
