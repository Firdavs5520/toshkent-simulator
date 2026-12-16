#!/usr/bin/env python3
"""Writes scripts/static_vars.json: every top-level `static var` per script, for StaticCache.clear_all() at quit.
Run after adding a static var; tests/unit/core/test_static_vars.gd fails when the file is out of date."""
import json, os, re, sys
root = os.path.join(os.path.dirname(__file__), "..", "..")
out = {}
for dp, dn, fn in os.walk(os.path.join(root, "scripts")):
    for f in sorted(fn):
        if not f.endswith(".gd"):
            continue
        p = os.path.join(dp, f)
        names = re.findall(r"^static var (\w+)", open(p, encoding="utf-8").read(), re.M)
        if names:
            out["res://" + os.path.relpath(p, root).replace(os.sep, "/")] = names
data = json.dumps(out, indent=1, sort_keys=True) + "\n"
dst = os.path.join(root, "scripts", "static_vars.json")
if "--check" in sys.argv:
    sys.exit(0 if os.path.exists(dst) and open(dst).read() == data else 1)
open(dst, "w").write(data)
print(len(out), "scripts,", sum(len(v) for v in out.values()), "static vars")
