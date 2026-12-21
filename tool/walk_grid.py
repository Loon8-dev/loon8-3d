# SPDX-FileCopyrightText: Copyright Logically Magic Inc. <hello@logicallymagic.com>
# SPDX-FileCopyrightText: Copyright Hamid Jahanzad <Hamid@Jahanzad.com>
# SPDX-FileCopyrightText: Copyright Contributors to the Loon8:3D
# SPDX-License-Identifier: Apache-2.0
"""Measure the collision grid from the branch model's own geometry.

The walk is a 47 x 42 grid of 0.5 m cells over the hall floor (origin
-10.5, -11.75): 0 is walkable, 1 is blocked by anything standing on the floor
(walls, desks, chairs, the reception island, planters). Run it when the model
changes and paste the rows into ``lib/stations.dart`` (``WalkGrid.rows``):

    make grid          # runs blender -b --factory-startup -P tool/walk_grid.py

A cell is blocked when solid geometry stands in the visitor's body band
(0.35 m to 1.85 m above the floor) at the cell's centre or its four
quarter-points, so a chair, a desk, a wall or the island all stop the walk.
The floor slab and the raised plinth top sit below the band and do not block.
The visitor's own fixtures (the cards) are not in the model, so they never
appear here.

Nothing is hidden: the grid matches what the visitor actually sees. If the
app ever hides a model node again, list it in HIDDEN so the grid follows.
"""

import sys

import bpy
from mathutils import Vector

OX, OZ, ST = -10.5, -11.75, 0.5
COLS, ROWS = 42, 47
BODY_LOW = 0.35
BODY_HIGH = 1.85

# Nothing is hidden: everything the model contains is shown. Keep this set
# empty unless the app hides a model node (then list it here so the grid
# matches what the visitor sees).
HIDDEN = set()


def main() -> None:
    glb = sys.argv[sys.argv.index("--") + 1]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=glb)
    scene = bpy.context.scene
    dg = bpy.context.evaluated_depsgraph_get()

    for obj in list(scene.objects):
        base = obj.name.split('.')[0]
        if base in HIDDEN:
            obj.hide_viewport = True

    def solid_at(x: float, z: float) -> bool:
        # Sample the visitor's body band downward at (x, z); a hit between the
        # floor and the head means something solid stands there.
        for y in (BODY_LOW, 0.7, 1.1, 1.5):
            hit, loc, normal, _, _, _ = scene.ray_cast(
                dg, Vector((x, -z, BODY_HIGH)), Vector((0, 0, -1)),
                distance=BODY_HIGH - BODY_LOW,
            )
            if hit:
                return True
        return False

    # Four quarter offsets plus the centre: blocks when any sample is inside
    # the solid body band.
    offsets = [(0.0, 0.0), (0.22, 0.22), (-0.22, 0.22), (0.22, -0.22), (-0.22, -0.22)]
    rows = []
    for r in range(ROWS):
        row = []
        for c in range(COLS):
            x = OX + (c + 0.5) * ST
            z = OZ + (r + 0.5) * ST
            blocked = any(solid_at(x + dx, z + dz) for dx, dz in offsets)
            row.append("1" if blocked else "0")
        rows.append("".join(row))
    for row in rows:
        print(row)


if __name__ == "__main__":
    main()
