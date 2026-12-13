# Kobra (Cobalt-like sedan) built from scratch

Procedural Blender model, no downloaded assets. Real dimensions: 4479 x 1735 x 1514 mm, wheelbase 2620, tyres 185/75 R14.
No real brand badges or names: the game puts its own emblem on the front bar, trunk and steering hub.

    python3.11 -m venv v && v/bin/pip install bpy      # Blender 5.0 as a Python module
    v/bin/python tools/carmodel/build.py -- interior export assets/cars/kobra.glb [fl side rl cabin]   # views = Cycles previews in /tmp/cv

Nodes the game uses (car_factory.gd MODEL_FIX "kobra"): wheel_fl/fr/rl/rr (steer) > wheel_xx_spin (roll),
door_fl/fr/rl/rr (Node3D at the hinge, rotate .y; driver door = door_fl, +X), steerwheel (rotate .z).
Avoid node names ending in _wheel, _col etc.: Godot import suffixes turn them into other node types.
Front of the car = +Z (game coords), driver on +X.
