# MakeHuman (MPFB2, CC0) hero sample -> render check. Run: bv/bin/python mhs/mk.py
import bpy, sys, os, json
bpy.ops.preferences.addon_enable(module='bl_ext.user_default.mpfb')
from bl_ext.user_default.mpfb.services.humanservice import HumanService
OUT = "/home/claude/mh/out"
cfg = json.loads(sys.argv[sys.argv.index("--")+1]) if "--" in sys.argv else {}
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.preferences.addon_enable(module='bl_ext.user_default.mpfb')
info = HumanService._create_default_human_info_dict()
info["phenotype"].update(cfg.get("ph", {"gender": 1.0, "age": 0.5, "muscle": 0.55, "weight": 0.5, "height": 0.55}))
info["phenotype"]["race"] = cfg.get("race", {"asian": 0.45, "caucasian": 0.55, "african": 0.0})
info["rig"] = "game_engine"
info["eyes"] = "high-poly/high-poly.mhclo"
info["eyebrows"] = cfg.get("brows", "eyebrow001/eyebrow001.mhclo")
info["eyelashes"] = cfg.get("lash", "eyelashes02/eyelashes02.mhclo")
info["teeth"] = "teeth_base/teeth_base.mhclo"
info["tongue"] = "tongue01/tongue01.mhclo"
info["hair"] = cfg.get("hair", "short02/short02.mhclo")
info["clothes"] = cfg.get("clothes", ["male_casualsuit01/male_casualsuit01.mhclo", "shoes01/shoes01.mhclo"])
info["skin_mhmat"] = cfg.get("skin", "young_caucasian_male/young_caucasian_male.mhmat")
info["skin_material_type"] = "GAMEENGINE"
info["alternative_materials"] = {}
info["targets"] = cfg.get("targets", [{"target": "mouth-angles-up", "value": 0.18}])
s = HumanService.get_default_deserialization_settings()
s["override_skin_model"] = "GAMEENGINE"
s["subdiv_levels"] = 1
bm = HumanService.deserialize_from_dict(info, s)
for extra in cfg.get("extra", []):   # qo'shimcha sochlar/kiyimlar: alohida qismlar sifatida eksport qilinadi
    from bl_ext.user_default.mpfb.services.assetservice import AssetService
    sub = extra.split("/")[0]
    kind = "hair" if sub in ("short01", "short03", "short04", "afro01", "bob01", "bob02", "long01", "ponytail01", "braid01", "short02") else "clothes"
    HumanService.add_mhclo_asset(AssetService.find_asset_absolute_path(extra, asset_subdir=kind), bm, asset_type=kind, subdiv_levels=1, material_type="GAMEENGINE")
# Ko'zgu yuz surgichlari: har biri ikki shakl (fs_<kalit>- / fs_<kalit>+), fit.py ularni glTF morph qilib saqlaydi
from bl_ext.user_default.mpfb.services.targetservice import TargetService
FS = {"jaw": [["chin-bones-decr"], ["chin-bones-incr"]], "chin_l": [["chin-height-decr"], ["chin-height-incr"]],
    "chin_f": [["chin-prognathism-decr"], ["chin-prognathism-incr"]], "chin_w": [["chin-width-decr"], ["chin-width-incr"]],
    "cheekbone": [["l-cheek-bones-decr", "r-cheek-bones-decr"], ["l-cheek-bones-incr", "r-cheek-bones-incr"]],
    "cheek": [["l-cheek-volume-decr", "r-cheek-volume-decr"], ["l-cheek-volume-incr", "r-cheek-volume-incr"]],
    "nose_len": [["nose-scale-depth-decr"], ["nose-scale-depth-incr"]], "nose_w": [["nose-scale-horiz-decr"], ["nose-scale-horiz-incr"]],
    "nose_bridge": [["nose-hump-decr"], ["nose-hump-incr"]], "nose_h": [["nose-scale-vert-decr"], ["nose-scale-vert-incr"]],
    "mouth_w": [["mouth-scale-horiz-decr"], ["mouth-scale-horiz-incr"]],
    "lips": [["mouth-upperlip-volume-decr", "mouth-lowerlip-volume-decr"], ["mouth-upperlip-volume-incr", "mouth-lowerlip-volume-incr"]],
    "ears": [["l-ear-scale-decr", "r-ear-scale-decr"], ["l-ear-scale-incr", "r-ear-scale-incr"]],
    "smile": [["mouth-angles-down"], ["mouth-angles-up"]]}
if cfg.get("face_keys", True):
    for key, (neg, pos) in FS.items():
        for sign, lst in (("-", neg), ("+", pos)):
            for i, t in enumerate(lst):
                TargetService.load_target(bm, TargetService.target_full_path(t), weight=0.0, name="fs_%s%s|%d" % (key, sign, i))
print("HUMAN", bm.name, [o.name for o in bpy.data.objects])
bpy.ops.wm.save_as_mainfile(filepath=OUT + "/" + cfg.get("name", "hero") + ".blend")
