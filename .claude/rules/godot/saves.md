---
paths:
  - "scripts/core/game.gd"
  - "scripts/app/save_store.gd"
  - "scripts/app/save_migrate.gd"
  - "scripts/data/*.gd"
  - "tests/saves/**"
---
# Tir-Miedrollion : Rivalries — save compatibility

_Last verified: 2026-12-23._

Goal: a new version opens every save of an older one. Before 1.0 a break is allowed when there is no other way (the user says so); after 1.0, never.

**How it works.** A save (`SaveStore.pack`) carries `"v"` (format written, `SaveStore.SAVE_V`) and `"rv"` (oldest format a reader needs, `SAVE_READ_V`). `SaveStore.read_path` refuses `rv > SAVE_V`, runs `SaveMigrate.upgrade` (one step per version, `_vN_to_vN+1`) up to `SAVE_V`, then `valid()`. A newer save with an allowed `rv` opens as is: `Game.load_saved` keeps its unknown state keys in `Game.extra` and `to_state` writes them back, and unknown fields inside units, heroes, players or provinces survive because those dicts are copied whole.

**Changing what the state holds** (`Game.STATE_KEYS`, unit, hero, player, province dicts):
- **Add, don't change.** A new key or field is read with `.get(k, default)` everywhere, so a save without it still plays. That alone needs no format bump.
- **Rename, remove, change the type or meaning** of a key: bump. Same for renaming any id a save stores: house ids, unit types, hero types, item names, province names (`GameData`, `MapData`). The step maps old to new.
- **Map change** (provinces added, removed, renamed): `state_ok` refuses a save whose provinces differ, so the step must remap by name.
- New data goes inside `state`. Top-level save keys other than the known ones are not kept on re-save.

**Bumping:** `SAVE_V += 1`; add the step in `SaveMigrate._step`. A step only adds or maps, never overwrites a key already there (`merge(.., false)`): it must give the same result run twice, because an older game re-saving a newer save writes its own `v`. Raise `SAVE_READ_V` to `SAVE_V` only when an older game would misplay or lose data with the new save (it ignores what it does not know); otherwise keep it, so older games still open new saves.

**Fixtures** (`tests/saves/v<format>_<version>.save`, not exported): `--savetest` reads each, checks steps are idempotent, resumes it, plays it to the end, re-saves it. Add one from the published build for every release that changes the format (after 1.0: every release): `godot --headless --path . -s tools/make_save_fixture.gd -- tests/saves/v<SAVE_V>_<version>.save` on the release commit. A published fixture is never edited, regenerated or deleted. One made from an unpublished branch is regenerated before that release ships.

**Never** delete a step after 1.0. Before 1.0, dropping old formats (raising the minimum `v` in `readable()`, deleting their fixtures and steps) needs the user's OK.

`NET_PROTOCOL` (`.claude/rules/net/online.md`) is separate: two games online must match exactly; a save only has to be readable.
