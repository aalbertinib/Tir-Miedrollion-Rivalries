# Tir-Miedrollion : Rivalries

_Last verified: 2026-12-24 (structure table and test commands). If something here contradicts reality, reality wins — fix this file._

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
| Add, replace or remove an image, icon, sound, font, shader, script that draws | its row in `docs/assets.csv` (origin, author, licence), then `python -I tools/check_assets.py` |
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
| `scripts/app/` | game flow: `turn_flow.gd` (end of turn, computer turns), `map_orders.gd` (map clicks, march, attack), `input_router.gd` (shortcuts, Escape, menu), `undo_stack.gd`, `dice_flow.gd`, `fight_dice.gd` (battle and duel dice on screen), `learning_game.gd` (learning game, tutorial steps), `settings_controller.gd` (settings.cfg); `save_store.gd`, `save_migrate.gd` (old save formats brought up to date), `keybinds.gd` (InputMap), `updater.gd`, `licenses.gd`, `crash_report.gd`, `user_migration.gd` (copies the old « Caringie » user folder once); what the interface says: `order.gd`, `order_list.gd` (orders of the selection, shown by the ring and « Ordres encore possibles »), `explain.gd` (sentences behind the numbers), `brief.gd` (a long text in blocks), `recap.gd` |
| `scripts/net/` | `net.gd` (ENet lobby, RPC), `net_link.gd` (invite codes, addresses; static), `online_session.gd` (host/join/resume, seats, player gone), `net_sync.gd` (host order checks, state sync), `relay.gd`, `relay_server.gd`, `version.gd`, `auto_reconnect.gd` |
| `scripts/ui/kit/` | everything drawn, « La table d'Almyr »: `kit_button.gd` (base of what is pressed), `command_tile`, `wax_seal`, `house_banner`, `dyed_band`, `ribbon`, `unit_card`, `card_slot`, `card_row`, `vellum`, `mark`, `outcome_dice`, `favour_track`, `pick_row`, `favour_row`, `odds_bar`, `brief_view` (every long text drawn from its `Brief`: result first, figures, notes), `tip_layer` (hover bubbles, Alt names)…; knows nothing of `main` |
| `scripts/ui/hud/` | what lies on the map: `hud.gd` places `purse`, `herald`, `turn_track`, `rank_banners`, `place_sheet`, `hero_stage` (chosen hero, large on the map), `hero_veil` (the dimming round them), `hero_turns` (arrows between heroes of one region), `order_ring`, `company_hand`, `foe_cards`, `hero_bench` (line of heroes, `hero_figure`), `turn_corner`, `screen_bar` (screens of your house in one press), `halt_notice`; `phone/` (phone only: `rank_pill`, `peek_line` (name under the hero, on the map), `more_orders`) |
| `scripts/ui/screens/`, `scripts/ui/book/` | full screens over the map, one at a time: `game_screen.gd` (base), `ask_sheet` (questions, events), `quest_sheet` (a quest clicked on the map), battle, duel, camp, favours, embassy, exchange, quest, lenses, pause, game master, end; the book (`book_page.gd` base): chronicle, realm, accounts (one sheet: `stat_view` cursor, `stat_chart`, `stat_radar`, `turn_table`), rules, saves, settings, keys, look, credits |
| `scripts/ui/front/` | before the game: `title_menu`, `setup_screen` (choices; steps `house_page`, `rivals_page`, `join_page`, `table_page`) |
| `scripts/ui/dice/` | dice in relief: `dice_table` (turn order), `fight_throw` (battles, duels), `die`, `die_throw`, `die_form`, `die_cube`, `die_ten` |
| `scripts/ui/components/`, `scripts/ui/map/`, `scripts/ui/theme/`, `scripts/ui/fx/` | `window_manager.gd` (opens a screen by key), `notifications.gd` (events, notices, news), `snackbar.gd` (short messages), `rule_hints.gd` (rule words, rich text), `widgets.gd`; `todo_menu.gd`, `tutorial.gd`, `error_window.gd`; `map_view.gd`, `map_tokens.gd` (heroes and companies drawn on the map); `ui_theme.gd` (`UITheme`: tokens, slate and vellum themes), `look.gd`, `icons.gd`; `fx.gd`, `button_fx.gd` (ripple, sheen, breath inside themed buttons), `sfx.gd`, `turn_feedback.gd` (marches, bursts, voices, ribbons) |
| `scripts/dev/` | `dev_modes.gd` (flag table `MODES`, dispatch), `dev_shots.gd` (`--shot*`), `dev_ui_tests.gd` (windowed tests), `dev_game_tests.gd` (auto/tuto/life/save/update tests), `dev_rule_tests.gd` (`--ruletest`), `dev_net_tests.gd` (`--nettest-*`), `trailer.gd` (`--trailer*` presentation videos) |
| `tools/` | Python generators, `bench.gd`, relay notes, trailer scripts, `art/` (wax seals, icon pack), `refactor/` (split main.gd into components, check no string changed) (ignored by Godot, not exported) |
| `locale/` | `texts.pot` (every player text, French source: the template a translator copies to `<lang>.po`), `fr.po` (French plural rule only); both GENERATED by `tools/extract_texts.py`; `scripts/app/lang.gd` (`Lang`) sets the language at launch |
| `tests/saves/` | saves written by past versions, read by `--savetest` (not exported; never edit a published one); `tests/locale/zz.po` is the test language of `--langtest` |
| `docs/`, `.github/workflows/` | game aid, architecture, audits; CI (load + autotest), release, pages. Releases and the invite page go to the **public** repo `aalbertinib/Tir-Miedrollion-Rivalries-Releases` (var `RELEASES_REPO`, secret `RELEASES_TOKEN`); this code repo is meant to go private. Its README is `docs/releases-repo/README.md` |
| `main.tscn`, `project.godot` | main scene, project settings |

Do not read: `.godot/` (editor cache), `.ai_workspace/.generated/`.

## Build and verify

| Purpose | Command |
|---|---|
| **Run the tests: use the runner**, one Godot process per mode in parallel (own user dir each, xvfb for windowed ones, per-mode timing, logs in `.test_logs/`, exit 1 on a failure). `quick` (default: autotest, tutotest, lifetest, paneltest, watchtest + the windowed `--*test`), `full` (+ `--shot*` + 3 online scenarios), `net`, or mode names (`animtest`); `-j N` jobs. `net` holds 3 phone cross-play scenarios (`net-cross*`: phone host, phone back mid-game, phone through the relay). 4 cores: quick ≈ 1.5 min, full ≈ 3.5 min (`shot-sizes` is split in 4 side by side). Windowed tests that save no picture run with `--norender --fixed-fps 20` (nothing drawn; `main.dev.grab()` / `snap` draw on demand); a test that awaits `frame_post_draw` (animtest) must not. Modes start longest first; a script parse error at import stops the run. Windows (Git Bash, separate checkout, real windows on the 2nd monitor): `GODOT_EXE=<console exe> tools/local/run.sh <checkout> quick -j 6`. The picture modes play the same game every run (`--game-seed=N`, default 11); before a release run `tools/run_tests.sh seeds` (picture modes on seeds 3 7 19 42, ≈ 6 min; `SEEDS="5 6"` for others; a failure shows as `mode@seed`, replay with `tools/run_tests.sh phone-small@42`). Run one mode alone only to debug it | `GODOT=<exe> tools/run_tests.sh [quick\|full\|net\|<mode>…] [-j N]` |
| After merging several branches into one: every GDScript line each branch added is still there (type annotations ignored); lists the lines gone, exit 1 if any. A line rewritten on purpose shows up too: read the list | `tools/check_merge.py <base> <branch>… [--into <ref>]` |
| Load headless; script errors print | `godot --headless --path . --quit` |
| Play | `godot --path .` |
| Smoke test: 5 seeded AI-only games, prints stats and wins per AI profile (CI runs it; `--autotest-seeds=20` for more) | `godot --headless --path . -- --autotest` |
| Tutorial on the learning game: 3 chapters, 12 steps; 2 opening pages (« Retour », « Passer »), « Pourquoi » open, in the guided chapter only what breaks the lesson refused and an order spending the battle's Action undone, a hint shown in the free chapter, bubble shown and clear of its target at each step, « Retour » undoes a step, quit and resume, free goals in any order with « Montrer », free game after; prints failures, exit 1 if any | `godot --headless --path . -- --tutotest` |
| Real mouse clicks: tiles, coins, cards, orders of the ring, screens opened and closed by button, Escape and right click, title and table; exit 1 on a failure. Needs a window (xvfb) | `godot --path . -- --clicktest` |
| Companies on the map: a bar names each group (under a hero, no hero, garrison), chosen companies offer the places they can go to, a click sends them there for free, their card glides and flashes and the bar pulses; exit 1 on a failure. Needs a window (xvfb) | `godot --path . -- --zonetest` |
| « Armées »: a company card really dragged (by finger in `phone-drag`): rows that can't take it are greyed with their reason and refuse it, the others take it; shot_camp_*.png; exit 1 on a failure. Needs a window (xvfb) | `godot --path . -- --dragtest` |
| March arrows: every 1- and 2-province march stays on its provinces' land, off mountains, no loop; shot_routes*.png; exit 1 on a failure. Needs a window (xvfb) | `godot --path . -- --routetest` |
| Map edges: westmost, eastmost, northmost, southmost province glide to the free area's centre at zoom 1 and 2.5; shot_edge_*.png; exit 1 on a failure. Needs a window (xvfb) | `godot --path . -- --edgetest` |
| The interface lies on the map: choosing a place or a hero, opening and closing screens leaves the map rect, camera centre, zoom and board position unchanged; exit 1 on a failure. Needs a window (xvfb) | `godot --path . -- --stilltest` |
| Notices and short messages keep clear of the cards, the line of heroes, the sheet and each other at 3 sizes × 2 scales, stay off an open screen, close by cross / click / right click, rule words open the rule; shot_toasts_*.png; exit 1 on a failure. Needs a window (xvfb) | `godot --path . -- --toasttest` |
| Animations: screens and sheets fade in and out, another page of the book is there at once, without a blink, the house and heroes chosen for a new game move into place, province hover tint eases in and out, the map never blinks round a chosen hero (also in `phone-touch`), thrown dice bounce and stop flat on their given face, a battle or duel shows the rules' dice then the result; shot_anim_*.png; exit 1 on a failure. Needs a window (xvfb) | `godot --path . -- --animtest` |
| Hover bubbles, on every screen: each command has a name and a bubble, by mouse and by keyboard focus, a refused one says why; every underlined word is clickable; exit 1 on a failure. Needs a window (xvfb) | `godot --path . -- --tiptest` |
| Rule links focus their passage: every rule term (stat, unit, aid term) opens the rules on a highlighted line citing it; exit 1 on a miss. Needs a window (xvfb) | `godot --path . -- --focustest` |
| Screen lifecycle: solo games started, left mid computer turn, resumed, window resized mid-game, 3 rounds in one run; a stale node from an old screen crashes it. Online: host `--nettest-host=2,quit` leaves at turn 4, the client must survive | `godot --headless --path . -- --lifetest` |
| Saves: written to a checked `.tmp` then swapped in, previous kept as `.bak` and read when the save is cut short or gone; missing keys, unreadable newer format, other map, mistyped state are refused; a newer save its `rv` allows opens and keeps unknown keys; every `tests/saves/` fixture (saves of past versions) is migrated, resumed, played to the end and re-saved (compatibility rules: `.claude/rules/godot/saves.md`); exit 1 on a failure | `godot --headless --path . -- --savetest` |
| Self-update unpack: an archive replaces a test folder's files (old ones as `.old`, cleanup list), an unpack cut short is rolled back at launch; the signature (`docs/update-signing.md`) passes only with the right key on the unchanged archive; exit 1 on a failure | `godot --headless --path . -- --unpacktest` |
| Texts: French at launch, the French plural rule (0 and 1 singular), French unchanged by `tr()`, a test translation (`tests/locale/zz.po`) that loads and goes away; exit 1 on a failure | `godot --headless --path . -- --langtest` |
| Texts template: `locale/texts.pot` and `locale/fr.po` match the code (`--report` lists strings that look like player text and are not in `tr()` yet); exit 1 if stale. In the runner as `texts` | `python -I tools/extract_texts.py --check` |
| Hand-edited settings: a value of the wrong type or outside its choices is refused; exit 1 on a failure | `godot --headless --path . -- --cfgtest` |
| No human house: every house to the computer, the game plays to the end of turn 20 without stopping; exit 1 otherwise | `godot --headless --path . -- --watchtest` |
| Outside your turn, by real keys and clicks: Entrée, N, A, B, Ctrl+Z, a map click and an exchange window left open play nothing; back on your turn B and Entrée work; exit 1 on a failure. Needs a window (xvfb) | `godot --path . -- --turnlocktest` |
| Rules of 0.7.0 on a bare game: garrison, items, potion and swap, third hero, command cap, truce, pact, sales, stranded army, neutral attack; exit 1 on a failure | `godot --headless --path . -- --ruletest` |
| Random player: seeded clicks, keys, drags, resizes on whatever is on screen, in a game (`--monkey-seed=N`, a multiple of 4 starts at the title; `--monkey-steps=N`, 400); prints each gesture; a script error, a blank screen, a broken state or a frozen turn fails it. Try several seeds after a UI change. Needs a window (xvfb) | `godot --fixed-fps 20 --path . -- --monkeytest` |
| The sheet of the chosen place: opens with the choice, closed by Escape, orders locked outside your turn; exit 1 on a failure | `godot --headless --path . -- --paneltest` |
| Other houses' pace: the same seeded computer round at every « Vitesse des autres maisons »; length matches the glides and pauses of its visible orders, the camera ends centred and zoomed on each, Instantané is near instant and leaves the camera; exit 1 on a failure. Timed on the game clock: `--fixed-fps 20` (the runner adds it) keeps it independent of machine load. Needs a window (xvfb) | `godot --fixed-fps 20 --path . -- --followtest` |
| Screenshots of every screen, title to end, with overlaps and overflows counted; `--only=map,battle` keeps some steps / the same at 4 window sizes (`--size=0..3` for one) / contrast of every text role / map « Carte » presets / march hints only (other paths, barred, too far, truce, marks over every house colour; also with `--mobile`) / learning game, every lesson at 5 window sizes × 2 scales / your own settings, read only (`user://shot_mine.png`) (user data dir) | `godot --path . -- --shot` / `--shot-sizes` / `--shot-catalog` / `--shot-look` / `--shot-march` / `--shot-tuto` / `--shot-mine` |
| Phone (Android layout on a computer: `--mobile --dpi=400`, `--cutout=L,T,R,B` fakes a notch and gesture bar, `--camera=X,Y,W,H` the camera hole itself, `--ui=1.0` the interface size instead of 0.8): `phone-touch` (pinch, map edges pulled to the middle, long press, back, a journey by touch and by dragging the hero, slides on the name, sheet and book, « Plus », recruiting) in quick, `phone-shot` (every screen; also fails when a main screen or map panel scrolls, or a page shrinks below ×0.86), `phone-small` (the same on a very small phone), `phone-tuto` (every lesson there) and `phone-play` (`--playtest`: a game played by fingers, 5 turns, 20 without `--turns`; pictures `play_*.png`) in full | `tools/run_tests.sh phone-touch phone-shot phone-small phone-tuto phone-play` |
| Online, relay, resume and self-update tests | in `.claude/rules/net/online.md` |
| **Any windowed run (`--shot*`, `--trailer`, `--nettest*` without `--headless`)** | `GODOT=<exe> tools/godot_quiet.sh -- <args>`: the window never takes focus and opens on the second monitor (`QUIET_SCREEN=<n>` picks another; off-screen with one monitor). Never launch a window with plain `godot`. |
`godot` stands for your Godot 4.7 executable (not on PATH here). `--autotest` ran clean with 4.7.1 on 2026-11-29 (5 games to turn 20, exit 0); the others were not tried.

## Working agreements

- **Never publish unasked.** Exports and uploads need the user's explicit request.
- **Long runs: keep going** until blocked on a decision, before anything destructive, or at a stage
  gate. Checklist in a file. End with **Blocked on me, Changed, Found**.
- **Short by default.** Lead with the result; no preamble, no recap of a visible change. No flattery. Hold ground.
- **Read narrowly**: `game.gd` is 2,850 lines, `main.gd` 1,000, `net.gd` 1,200, `map_view.gd` 1,300 — use offset/limit.
- **No hallucination.** Verify against the source or a run; say "unverified" plainly, and where you
  looked. Before claiming done: `.ai_workspace/references/verification.md`.
- **No secrets or machine-local data in a tracked file** (`.claude/rules/general/secrets-and-privacy.md`).

## Compact instructions

Preserve: the task and its acceptance criteria, the task-list file, files modified and why, the
user's decisions, open questions. Drop: exploration logs, listings, superseded tool output.
