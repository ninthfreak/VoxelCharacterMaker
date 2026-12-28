"""The starter textures (assets/materials/), pulled out of the game's old voxel blocks (owner, 2026-12: "We need
some starter textures for the game"). Each old block was a GLB of colored squares, one a texel of a 32x32 picture
(docs/voxel-renderer-rework.md in the game: the old 32x32 art can stand in until new textures are made). Every face of a cube
holds the same picture, turned; the front (+z in the GLB, Godot's axes), upright, is kept.

    python3 -I tools/old_block_art.py <the game's checkout>

reads `blocks/<material>.cube.glb` from the game's git (its main branch, so files since deleted are read from git)
and writes assets/materials/<material>.png. Birch and oak have no cube (only trunk shapes) and are left out.
Run once; the pictures are the starting point, edited and replaced by hand after (the Materials page)."""
import json, struct, sys
from collections import defaultdict

def read_glb(path):
    b = open(path, 'rb').read()
    _, _, _ = struct.unpack_from('<III', b, 0)
    off = 12; js = None; bin_ = None
    while off < len(b):
        n, kind = struct.unpack_from('<II', b, off); off += 8
        if kind == 0x4E4F534A: js = json.loads(b[off:off+n])
        elif kind == 0x004E4942: bin_ = b[off:off+n]
        off += n
    return js, bin_

COMP = {5126: ('f', 4), 5121: ('B', 1), 5123: ('H', 2), 5125: ('I', 4)}
NUM = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}

def accessor(js, bin_, i):
    a = js['accessors'][i]; v = js['bufferViews'][a['bufferView']]
    fmt, size = COMP[a['componentType']]; n = NUM[a['type']]
    start = v.get('byteOffset', 0) + a.get('byteOffset', 0); stride = v.get('byteStride', size * n)
    out = []
    for k in range(a['count']):
        vals = struct.unpack_from('<' + fmt * n, bin_, start + k * stride)
        if a.get('normalized') and fmt != 'f':
            vals = tuple(x / (255.0 if fmt == 'B' else 65535.0) for x in vals)
        out.append(vals)
    return out

def faces(path, res=32):
    js, bin_ = read_glb(path)
    grids = defaultdict(dict)
    for mesh in js['meshes']:
        for prim in mesh['primitives']:
            pos = accessor(js, bin_, prim['attributes']['POSITION'])
            col = accessor(js, bin_, prim['attributes']['COLOR_0'])
            idx = [i[0] for i in accessor(js, bin_, prim['indices'])] if 'indices' in prim else list(range(len(pos)))
            lo = [min(p[a] for p in pos) for a in range(3)]; hi = [max(p[a] for p in pos) for a in range(3)]
            for t in range(0, len(idx), 3):
                tri = [pos[idx[t + j]] for j in range(3)]
                c = [sum(col[idx[t + j]][a] for j in range(3)) / 3 for a in range(len(col[0]))]
                u = [tri[1][a] - tri[0][a] for a in range(3)]; w = [tri[2][a] - tri[0][a] for a in range(3)]
                nrm = [u[1]*w[2]-u[2]*w[1], u[2]*w[0]-u[0]*w[2], u[0]*w[1]-u[1]*w[0]]
                ax = max(range(3), key=lambda a: abs(nrm[a]))
                cen = [sum(p[a] for p in tri) / 3 for a in range(3)]
                if abs(cen[ax] - (hi[ax] if nrm[ax] > 0 else lo[ax])) > 1e-3:
                    continue                                   # not on the cube's outside
                key = ('+' if nrm[ax] > 0 else '-') + 'xyz'[ax]
                others = [a for a in range(3) if a != ax]
                t2 = [tuple((p[a] - lo[a]) / (hi[a] - lo[a]) * res for a in others) for p in tri]
                rgb = tuple(round(x * 255) for x in c) + ((255,) if len(c) == 3 else ())
                xs = [q[0] for q in t2]; ys = [q[1] for q in t2]
                for i in range(max(0, int(min(xs))), min(res, int(max(xs)) + 1)):
                    for j in range(max(0, int(min(ys))), min(res, int(max(ys)) + 1)):
                        if inside(t2, (i + 0.5, j + 0.5)):
                            grids[key][(i, j)] = rgb
    return grids


def inside(t, p):
    def side(a, b):
        return (b[0] - a[0]) * (p[1] - a[1]) - (b[1] - a[1]) * (p[0] - a[0])
    d = [side(t[0], t[1]), side(t[1], t[2]), side(t[2], t[0])]
    return all(x >= -1e-9 for x in d) or all(x <= 1e-9 for x in d)


MATERIALS = ["asphalt", "brick", "brick-grey", "brick-yellow", "cobble", "concrete", "concrete-block", "dirt", "grass",
             "gravel", "ice", "leaves", "mud", "oak-plank", "sand", "slate", "snow", "steel", "steel-corrugated",
             "steel-rusted", "stone", "stone-block", "stone-flecked-coal", "stone-flecked-copper", "stone-flecked-gold",
             "stone-flecked-iron", "water", "wood"]
RENAMED = {"brick-grey": "brick-gray"}                   # American spelling (CLAUDE.md)


def picture(glb_bytes):
    import io, tempfile, os
    from PIL import Image
    with tempfile.NamedTemporaryFile(suffix=".glb", delete=False) as f:
        f.write(glb_bytes)
    try:
        cells = faces(f.name)["+z"]
    finally:
        os.unlink(f.name)
    im = Image.new("RGBA", (32, 32), (0, 0, 0, 0))     # a texel no square covers is see-through (the leaves' holes)
    for (x, y), c in cells.items():
        im.putpixel((x, 31 - y), c)
    return im


if __name__ == "__main__":
    import os, subprocess
    game = sys.argv[1]
    out = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "materials")
    os.makedirs(out, exist_ok=True)
    for m in MATERIALS:
        glb = subprocess.run(["git", "-C", game, "show", f"origin/main:blocks/{m}.cube.glb"], capture_output=True,
                             check=True).stdout
        name = RENAMED.get(m, m)
        picture(glb).save(os.path.join(out, name + ".png"), optimize=True)
        print(name)
