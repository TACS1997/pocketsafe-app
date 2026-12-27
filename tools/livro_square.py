#!/usr/bin/env python3
"""The account book look: square corners everywhere. Turns every Radius.circular(...) of the app into 0. Run from the repo root
after adding a page or a widget."""
import re, sys
from pathlib import Path
rx, n = re.compile(r"\b(Radius|BorderRadius|BorderRadiusDirectional)\.circular\("), 0
for p in Path("budget/lib").rglob("*.dart"):
    t = p.read_bytes().decode(); out, i = [], 0
    for m in rx.finditer(t):
        if m.start() < i: continue
        depth, j = 1, m.end()
        while depth: depth += {"(": 1, ")": -1}.get(t[j], 0); j += 1
        if t[m.end():j - 1].strip() != "0": n += 1
        out += [t[i:m.end()], "0)"]; i = j
    new = "".join(out) + t[i:]
    if new != t: p.write_bytes(new.encode())
print("squared", n)
