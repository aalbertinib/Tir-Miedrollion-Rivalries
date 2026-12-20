#!/usr/bin/env python3
"""After merging branches into one: every line a branch added (GDScript) must still be in the result.
Type annotations are ignored, so a typing pass merged on top does not count as a loss.
Usage: tools/check_merge.py <base> <branch>... [--into <ref>]   (default ref: HEAD). Exit 1 if a line is gone."""
import re, subprocess, sys

def git(*a):
    return subprocess.run(["git", *a], capture_output=True, text=True, check=True).stdout

TYPES = re.compile(r"(\w|\))\s*:\s*(?:[A-Z]\w*|int|float|bool|void)(?:\[[\w.]+\])?")

def norm(l):
    l = re.sub(r"->\s*[\w.]+(\[[\w.]+\])?", "", l)
    l = TYPES.sub(r"\1", l)
    l = l.replace(":=", "=")
    return re.sub(r"\s+", "", l)

def main():
    args = sys.argv[1:]
    into = "HEAD"
    if "--into" in args:
        i = args.index("--into"); into = args[i + 1]; del args[i:i + 2]
    if len(args) < 2:
        print(__doc__); return 2
    base, branches = args[0], args[1:]
    lost = 0
    for b in branches:
        diff = git("diff", "-U0", f"{base}...{b}", "--", "*.gd")
        cur, files = None, {}
        for line in diff.splitlines():
            if line.startswith("+++ "):
                cur = line[6:] if line != "+++ /dev/null" else None
            elif line.startswith("+") and cur:
                n = norm(line[1:])
                if len(n) >= 12:
                    files.setdefault(cur, []).append((n, line[1:].strip()))
        for f, lines in files.items():
            try:
                have = {norm(x) for x in git("show", f"{into}:{f}").splitlines()}
            except subprocess.CalledProcessError:
                have = set()
            for n, raw in lines:
                if n not in have:
                    lost += 1
                    print(f"{b}: {f}: gone: {raw[:140]}")
    print("check_merge: %s" % ("ok" if lost == 0 else f"{lost} line(s) gone"))
    return 1 if lost else 0

sys.exit(main())
