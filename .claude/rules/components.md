---
paths:
  - "scripts/**/*.gd"
---

# Tir-Miedrollion : Rivalries — UI components

_Last verified: 2026-12-23._ The layout and script list are in `CLAUDE.md` (Structure) and `docs/architecture.md`; this file only holds the conventions for adding a component.

- **Composition first.** `scripts/app/main.gd` (`Main`) owns the game state and holds one instance of each component. Four base classes only: `GameScreen` (full screen), `BookPage` (chapter of the book), `FrontPage` (before the game), `KitButton` (anything drawn and pressed).
- **A screen is a `GameScreen`** (`RefCounted`) in `scripts/ui/screens/`, `book/` or `front/`: `fill()` lays it out from `main.game` with the bricks of the base class (`page`, `column`, `row`, `flow`, `text`, `line`), and runs again after every change. It keeps no node after `closed()`. It is registered by key in `Main._register_screens` and opened with `main.windows.open(key, arg)`. Any game order goes through `main.act(method, args)`, never the engine directly.
- **On the map** each part is a `Control` of `scripts/ui/hud/`, placed by `Hud.place()` and refilled by `Hud.fill()`.
- **Drawn pieces** go in `scripts/ui/kit/`; they know neither `main` nor the game. A minimum size that depends on a variable calls `update_minimum_size()` when it changes.
- **Every command** has an icon, a name under it and a bubble (`say(title, text)`); out of reach it carries the engine's reason. One wax seal per screen, for what cannot be taken back.
- **An order of the player** is an `Order` in `scripts/app/order_list.gd`, so the ring and « Ordres encore possibles » show the same one.
- **Data** (`scripts/data/`) is `const` only: `GameData` from the game aid, generated `map_data.gd` / `rules_data.gd`, `Flavour` (mood lines under popups, no rule).
- **Not only windows:** game flow, input and services are components too (`main.turns`, `main.orders`, `main.shortcuts`, `main.windows`, `main.notifs`, `main.prefs`…: `docs/architecture.md` §4). A new concern gets its own component in the matching folder, a typed member in `main.gd` (`var x := X.new(self)`), and is called as `main.x.method()`. Members of `main` or of a component that other scripts call are public (no leading `_`).
- **No reference cycles.** A component keeps `main` (a node), never another RefCounted that keeps it back (a cycle leaks at exit): reach siblings through `main.<field>`.
- **Freed nodes.** Godot 4.7.1 crashes on a method call on a freed node. A node kept across an `await`, a timer or `call_deferred` is checked first (`x == null` is true for a freed object; `is_instance_valid`); a coroutine compares `main.game` with the game it started on before going on.
- **Rules stay in `scripts/core/game.gd`** (`*_reason()` + action); `AI` (`scripts/core/ai.gd`) plays through the same functions, with weights from `AI.PROFILES`.
- **Static typing.** `project.godot` makes an untyped declaration (variable, parameter, return, `for` variable, lambda) a parse error. Type everything; `Variant` is explicit and only for values that can be null or are decoded (JSON, `get_var`, config, `callv`). `game.gd` params reached by online orders stay loose where the wire may send floats or untyped arrays.
- **Naming:** files snake_case, `class_name` PascalCase matching the file, variables and functions snake_case, signals snake_case.
- Player text French (vous), comments English — see `.claude/rules/godot/gdscript.md`; floating cards — `.claude/rules/godot/ui-layout.md`.
