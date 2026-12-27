---
paths:
  - "scripts/**/*.gd"
  - "locale/**"
  - "tools/extract_texts.py"
---
# Tir-Miedrollion : Rivalries — player texts

_Last verified: 2026-12-27._

- Every text the player sees goes through `tr("…")`; in a `static func` (no object), `Lang.t("…")`. The French text is the source: write it in the call, as a constant string (the extractor reads only constant strings).
- A count goes through `tr_n("%d compagnie", "%d compagnies", n) % n` (`Lang.tn` in static code), never `"s" if n > 1`. French counts 0 as singular; Godot falls back to the English rule for a plural it does not find, so `locale/fr.po` must list it: rerun the extractor.
- A whole sentence per case, placeholders inside it; no sentence glued from pieces.
- Not through `tr()`: ids, keys, rule section names used to find a section (`rule_tile`, `open_rule`), theme names, node names, comparisons. A constant list of texts is translated where it is shown (`tr(OPT[k][i][1])`), since `tr()` cannot run in a `const`.
- Journal lines and popups (`Game.log_msg`, `Game.popup`) are saved and sent online as finished French sentences: left as they are until a second language is really added (then: template + arguments, translated when shown).
- After adding or changing a text: `python -I tools/extract_texts.py` (CI fails on a stale `locale/texts.pot` or `locale/fr.po`); `--report` lists strings that look like player text and are not in `tr()`.
- `Platform.words()` rewrites « Cliquez » into « Touchez » for phones: French only.
