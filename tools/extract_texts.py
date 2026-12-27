"""Collect the player texts into locale/texts.pot, and the French plural forms into locale/fr.po.

French is the source language: the texts stay in the code, written in French.
- scripts/**/*.gd (scripts/dev/ left out): the constant strings of tr("…"[, "context"]) and
  tr_n("…", "…", n[, "context"]), and of Lang.t() / Lang.tn() (the same, in static functions); a « # NO_TRANSLATE » comment on the line drops it,
  « # TRANSLATORS: … » on the line or the line above becomes a note for the translator.
- const lists of the other scripts: the strings that read as French sentences or names
  (accents, several words), dictionary keys left out.
- scripts/data/data.gd, flavour.gd, rules_data.gd: every string that reads as text (ids,
  colours and keys of one lowercase word are left out). These are shown through tr() where used.
- locale/fr.po holds only the plural forms: Godot falls back to the English rule (n != 1)
  for a plural it does not find, French counts 0 as one (n > 1).

Usage (from the project root):
  python -I tools/extract_texts.py           write both files
  python -I tools/extract_texts.py --check   exit 1 if they are not up to date
  python -I tools/extract_texts.py --report  list the strings of scripts/ that look like
                                             player text and are not in tr() yet
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCRIPTS = ROOT / "scripts"
POT = ROOT / "locale" / "texts.pot"
FR = ROOT / "locale" / "fr.po"
DATA = ["scripts/data/data.gd", "scripts/data/flavour.gd", "scripts/data/rules_data.gd"]
SKIP_DIRS = ["scripts/dev/"]

STRING = re.compile(r'"((?:[^"\\\n]|\\.)*)"')
CALL = re.compile(r'(?<![\w])(Lang\.tn|Lang\.t|tr_n|tr)\(')
ESCAPES = {"n": "\n", "t": "\t", "r": "\r", '"': '"', "'": "'", "\\": "\\"}


def unescape(s):
    out, i = [], 0
    while i < len(s):
        c = s[i]
        if c == "\\" and i + 1 < len(s):
            n = s[i + 1]
            if n == "u":
                out.append(chr(int(s[i + 2:i + 6], 16)))
                i += 6
                continue
            out.append(ESCAPES.get(n, n))
            i += 2
            continue
        out.append(c)
        i += 1
    return "".join(out)


def code_part(line):
    """The line without its comment (a # outside a string)."""
    in_str = False
    i = 0
    while i < len(line):
        c = line[i]
        if c == "\\" and in_str:
            i += 2
            continue
        if c == '"':
            in_str = not in_str
        elif c == "#" and not in_str:
            return line[:i], line[i:]
        i += 1
    return line, ""


def call_args(text, start):
    """Arguments of the call opened at text[start] = '(': each a decoded string or None."""
    args, depth, i, cur = [], 0, start + 1, ""
    while i < len(text):
        c = text[i]
        if c == '"':
            m = STRING.match(text, i)
            if not m:
                return args
            cur += m.group(0)
            i = m.end()
            continue
        if c in "([{":
            depth += 1
        elif c in ")]}":
            if depth == 0:
                args.append(cur.strip())
                break
            depth -= 1
        elif c == "," and depth == 0:
            args.append(cur.strip())
            cur = ""
            i += 1
            continue
        cur += c
        i += 1
    out = []
    for a in args:
        m = STRING.fullmatch(a)
        out.append(unescape(m.group(1)) if m else None)
    return out


def is_text(s):
    if len(s) < 2 or s.startswith(("#", "res://", "user://", "%")) and " " not in s:
        return False
    if re.fullmatch(r"[a-z0-9_]+", s) or re.fullmatch(r"[A-Z0-9_]+", s):
        return False
    return bool(re.search(r"[A-Za-zÀ-ÿ]", s))


class Catalog:
    def __init__(self):
        self.items = {}   # (ctx, msgid, plural) -> {"refs": [], "notes": []}

    def add(self, msgid, ref, ctx="", plural="", note=""):
        if msgid == "":
            return
        e = self.items.setdefault((ctx, msgid, plural), {"refs": [], "notes": []})
        if ref not in e["refs"]:
            e["refs"].append(ref)
        if note and note not in e["notes"]:
            e["notes"].append(note)


def rel(p):
    return p.relative_to(ROOT).as_posix()


def scan_calls(cat, path):
    lines = path.read_text(encoding="utf-8").splitlines()
    for n, line in enumerate(lines, 1):
        code, comment = code_part(line)
        if "NO_TRANSLATE" in comment:
            continue
        note = ""
        for c in (comment, code_part(lines[n - 2])[1] if n > 1 else ""):
            if "TRANSLATORS:" in c:
                note = c.split("TRANSLATORS:", 1)[1].strip()
                break
        for m in CALL.finditer(code):
            a = call_args(code, m.end() - 1)
            ref = "%s:%d" % (rel(path), n)
            kind = {"Lang.t": "tr", "Lang.tn": "tr_n"}.get(m.group(1), m.group(1))
            if kind == "tr" and a and a[0] is not None:
                cat.add(a[0], ref, a[1] if len(a) > 1 and a[1] else "", note=note)
            elif kind == "tr_n" and len(a) >= 2 and a[0] is not None and a[1] is not None:
                cat.add(a[0], ref, a[3] if len(a) > 3 and a[3] else "", plural=a[1], note=note)


def scan_data(cat, path):
    for n, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        code, comment = code_part(line)
        if "NO_TRANSLATE" in comment or code.lstrip().startswith(("##", "#")):
            continue
        for m in STRING.finditer(code):
            s = unescape(m.group(1))
            if is_text(s):
                cat.add(s, "%s:%d" % (rel(path), n))


CONST_TEXT = re.compile(r"[éèàùêâôîçûœÉÈÀÇÊÔ«»’]|[A-Za-z]{2,} [A-Za-zÀ-ÿ]")


def scan_consts(cat, path):
    """Texts written in const lists of other scripts (shown through tr() where they are used)."""
    depth = 0
    for n, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        code, comment = code_part(line)
        if depth == 0 and not code.startswith("const "):
            continue
        depth = max(0, depth + sum(code.count(c) for c in "[{(") - sum(code.count(c) for c in "]})"))
        if "NO_TRANSLATE" in comment:
            continue
        for m in STRING.finditer(code):
            s = unescape(m.group(1))
            if is_text(s) and CONST_TEXT.search(s) and not re.match(r"\s*:(?!=)", code[m.end():]) and not s.startswith(("^", "(?")):
                cat.add(s, "%s:%d" % (rel(path), n))


def gd_files():
    for p in sorted(SCRIPTS.rglob("*.gd")):
        if not any(rel(p).startswith(d) for d in SKIP_DIRS):
            yield p


def build():
    cat = Catalog()
    for p in gd_files():
        scan_calls(cat, p)
        if rel(p) not in DATA:
            scan_consts(cat, p)
    for d in DATA:
        scan_data(cat, ROOT / d)
    return cat


def po_str(s):
    s = s.replace("\\", "\\\\").replace('"', '\\"').replace("\t", "\\t").replace("\r", "\\r")
    parts = s.split("\n")
    if len(parts) == 1:
        return '"%s"' % parts[0]
    lines = ['""'] + ['"%s\\n"' % p for p in parts[:-1]]
    if parts[-1]:
        lines.append('"%s"' % parts[-1])
    return "\n".join(lines)


HEADER = ('msgid ""\nmsgstr ""\n"Project-Id-Version: Tir-Miedrollion : Rivalries\\n"\n'
          '"MIME-Version: 1.0\\n"\n"Content-Type: text/plain; charset=UTF-8\\n"\n"Content-Transfer-Encoding: 8-bit\\n"\n')


def write_pot(cat):
    out = ["# Player texts of Tir-Miedrollion : Rivalries, French source.",
           "# GENERATED by tools/extract_texts.py: do not edit, rerun it.", HEADER]
    order = sorted(cat.items.items(), key=lambda kv: (kv[1]["refs"][0].split(":")[0], int(kv[1]["refs"][0].split(":")[1]), kv[0]))
    for (ctx, msgid, plural), e in order:
        for note in e["notes"]:
            out.append("#. %s" % note)
        out.append("#: " + " ".join(e["refs"]))
        if ctx:
            out.append("msgctxt " + po_str(ctx))
        out.append("msgid " + po_str(msgid))
        if plural:
            out.append("msgid_plural " + po_str(plural))
            out.append('msgstr[0] ""\nmsgstr[1] ""')
        else:
            out.append('msgstr ""')
        out.append("")
    return "\n".join(out)


def write_fr(cat):
    out = ["# French plural forms: French is in the code, this file only gives Godot the French rule",
           "# (0 and 1 singular) for each tr_n() text. GENERATED by tools/extract_texts.py: do not edit.",
           HEADER + '"Language: fr\\n"\n"Plural-Forms: nplurals=2; plural=(n > 1);\\n"\n']
    for (ctx, msgid, plural), e in sorted(cat.items.items()):
        if not plural:
            continue
        if ctx:
            out.append("msgctxt " + po_str(ctx))
        out.append("msgid " + po_str(msgid))
        out.append("msgid_plural " + po_str(plural))
        out.append("msgstr[0] " + po_str(msgid))
        out.append("msgstr[1] " + po_str(plural))
        out.append("")
    return "\n".join(out)


def report(cat):
    known = {k[1] for k in cat.items} | {k[2] for k in cat.items}
    accent = re.compile(r"[éèàùêâôîçÉÀ«»]")
    count = 0
    for p in gd_files():
        if rel(p) in DATA:
            continue
        for n, line in enumerate(p.read_text(encoding="utf-8").splitlines(), 1):
            code, comment = code_part(line)
            if "NO_TRANSLATE" in comment:
                continue
            for m in STRING.finditer(code):
                s = unescape(m.group(1))
                if s not in known and (accent.search(s) or re.search(r"[A-Za-z]+ [a-z]+", s)) and len(s) > 2:
                    print("%s:%d: %s" % (rel(p), n, s[:80].replace("\n", "\\n")))
                    count += 1
    print("%d strings not in tr()" % count)


def main(argv):
    cat = build()
    if "--report" in argv:
        report(cat)
        return 0
    files = {POT: write_pot(cat), FR: write_fr(cat)}
    if "--check" in argv:
        stale = [rel(p) for p, text in files.items() if not p.exists() or p.read_text(encoding="utf-8") != text]
        if stale:
            print("Out of date, run python -I tools/extract_texts.py: " + ", ".join(stale))
            return 1
        print("texts up to date: %d entries" % len(cat.items))
        return 0
    POT.parent.mkdir(exist_ok=True)
    for p, text in files.items():
        p.write_text(text, encoding="utf-8", newline="\n")
    print("%s: %d entries, %s: %d plurals" % (rel(POT), len(cat.items), rel(FR), sum(1 for k in cat.items if k[2])))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
