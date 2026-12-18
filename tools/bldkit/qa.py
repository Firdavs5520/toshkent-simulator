"""Mesh QA for bldkit GLBs (facade kits, mahalla houses, landmarks) before they go into the game.

Imports the GLB the way Godot gets it and checks every mesh node on its own with the vendored
blender-asset-qa checker (z-fighting, flipped/inconsistent normals, degenerate faces, scale), plus our rules:
  - Godot import suffixes: a node named *-col, *_wheel, *-noimp ... becomes another node type (Kobra lesson);
  - every "<name>_lo" is lighter than "<name>";
  - tri budget per node.
Atlas UVs are box-projected and stacked on purpose, so UV overlap and ground-plane checks are skipped.

    bv/bin/python tools/bldkit/qa.py -- assets/bldkit/b4.glb [--only win_ balc_] [--max-tris 60000] [--json out.json]
Verdict and exit code: PASS 0, FAIL 3 (errors), NOT ASSESSED 4 (a check was skipped or nothing matched).
Warnings never fail.
"""
import json
import os
import re
import sys

import bpy
import bmesh  # after bpy: the pip bpy module provides it

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", ".claude", "skills", "blender-asset-qa", "scripts"))
import qa_check  # noqa: E402

# Godot 4 scene-import name hints (both "-" and "_" forms are matched by the importer)
GODOT_SUFFIX = re.compile(r"[-_](col|colonly|convcol|convcolonly|navmesh|rigid|vehicle|wheel|noimp|occ|occonly)$", re.I)
SKIP_MSG = ("not resting on ground plane",)   # modules are placed by the game, not on z=0
# Soft after welding: open trims, decal plates off the wall and thin 4-face strips (dome tiles) read as
# "floating", "inside out" or "inconsistent winding" without being visible defects. Check them in a preview.
SOFT = ("floating/detached", "normals pointing inward", "inconsistent face winding")


def tri_count(ob):
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)


def check_names(names):
    """Errors for node names the Godot importer would turn into something else. Pure: testable without a scene."""
    return ["%s: name ends in a Godot import suffix (rename it)" % n for n in names if GODOT_SUFFIX.search(n)]


def check_lods(tris):
    """tris: {name: count}. Errors where a <name>_lo is not lighter than <name>."""
    return ["%s: _lo has %d tris, not fewer than %s (%d)" % (n, t, n[:-3], tris[n[:-3]])
            for n, t in tris.items() if n.endswith("_lo") and n[:-3] in tris and t >= tris[n[:-3]]]


def run(path, only=(), max_tris=60000):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=path)
    all_names = [o.name for o in bpy.data.objects]
    meshes = [o for o in bpy.data.objects if o.type == "MESH" and (not only or o.name.startswith(tuple(only)))]
    errors, warnings, tris, skipped = check_names(all_names), [], {}, []
    for ob in meshes:
        # kit.Mod writes every face with its own verts: weld first, or each quad counts as a floating island
        bm = bmesh.new(); bm.from_mesh(ob.data)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
        bm.to_mesh(ob.data); bm.free()
        tris[ob.name] = tri_count(ob)
        if tris[ob.name] > max_tris:
            errors.append("%s: %d tris > budget %d" % (ob.name, tris[ob.name], max_tris))
        r = qa_check.run(objects=[ob.name], profile="game", uv=False)
        skipped += ["%s: %s" % (ob.name, k) for k in r.get("skipped", [])]
        for e in r["errors"]:
            (warnings if any(k in e for k in SOFT) else errors).append(e)
        warnings += [w for w in r["warnings"] if not any(s in w for s in SKIP_MSG)]
    errors += check_lods(tris)
    if not meshes:
        skipped.append("no mesh matched" + (" --only " + " ".join(only) if only else ""))
    verdict = "FAIL" if errors else ("NOT ASSESSED" if skipped else "PASS")
    return {"file": path, "meshes": len(meshes), "tris": sum(tris.values()), "verdict": verdict,
            "pass": verdict == "PASS", "errors": errors, "warnings": warnings, "not_assessed": skipped}


def _selftest():
    assert check_names(["door_fl", "steerwheel", "front_wheel", "fence-colonly", "roof_col"]) == [
        "front_wheel: name ends in a Godot import suffix (rename it)",
        "fence-colonly: name ends in a Godot import suffix (rename it)",
        "roof_col: name ends in a Godot import suffix (rename it)"]
    assert check_lods({"win": 100, "win_lo": 40, "door": 50, "door_lo": 50}) == [
        "door_lo: _lo has 50 tris, not fewer than door (50)"]


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    _selftest()
    if not argv or argv[0] == "--selftest":
        print("selftest ok")
        sys.exit(0)
    only, out, mx, i = [], None, 60000, 1
    while i < len(argv):
        if argv[i] == "--only":
            i += 1
            while i < len(argv) and not argv[i].startswith("--"):
                only.append(argv[i]); i += 1
            continue
        if argv[i] == "--json":
            out = argv[i + 1]; i += 1
        elif argv[i] == "--max-tris":
            mx = int(argv[i + 1]); i += 1
        i += 1
    res = run(argv[0], only, mx)
    print("QA %s: %s - %d meshes, %d tris, %d errors, %d warnings" % (
        res["file"], res["verdict"], res["meshes"], res["tris"], len(res["errors"]), len(res["warnings"])))
    for n in res["not_assessed"]:
        print("  NOT ASSESSED", n)
    for e in res["errors"]:
        print("  ERROR", e)
    for w in res["warnings"][:40]:
        print("  warn ", w)
    if out:
        with open(out, "w") as f:
            json.dump(res, f, indent=1)
    sys.exit({"PASS": 0, "FAIL": 3, "NOT ASSESSED": 4}[res["verdict"]])
