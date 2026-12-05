# Convierte los .glb del pack de barras (FolkPullupPack, en _recursos/) en cajas de colores
# (Parts) para el rincón de lectura: las mallas del pack están en la cuenta de su autor y
# Roblox no deja cargarlas en este juego.
# Uso: blender -b --factory-startup --python tools/voxelize_pullups.py -- <voxel> <out.luau>
import bpy, bmesh, os, sys, json, math
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

argv = sys.argv[sys.argv.index("--") + 1:]
VOX = float(argv[0])           # tamaño del vóxel en unidades del glb
OUT = argv[1]
KIT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "_recursos", "FolkPullupPack", "kit")
BARS = {
    "Oakgrip": ["OakgripMedal"],
    "Blossom": ["BlossomCanopy"],
    "Lantern": ["LanternCluster"],
    "Clocktower": ["ClocktowerHands", "ClocktowerGearL", "ClocktowerGearR"],
    "Voidgate": ["VoidgateVoid", "VoidgateGem"],
    "Aurora": ["AuroraRibbons", "AuroraCrystal"],
}

def load(name):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(KIT, name + ".glb"))
    return [o for o in bpy.context.scene.objects if o.type == "MESH"]

img_cache = {}
def image_of(mat):
    for n in mat.node_tree.nodes:
        if n.type == "TEX_IMAGE" and n.image:
            im = n.image
            if im.name not in img_cache:
                w, h = im.size
                px = np.array(im.pixels[:], dtype=np.float32).reshape(h, w, 4)
                img_cache[im.name] = px
            return img_cache[im.name]
    return None

def base_color(mat):
    for n in mat.node_tree.nodes:
        if n.type == "BSDF_PRINCIPLED":
            c = n.inputs["Base Color"].default_value
            return (c[0], c[1], c[2])
    return (1, 1, 1)

def lin2srgb(c):
    return [12.92 * v if v <= 0.0031308 else 1.055 * v ** (1 / 2.4) - 0.055 for v in c]

FINE = 0.3  # rejilla de las mallas originales (los detalles van pintados en su textura)

def voxelize(obj, glow):
    """Rasteriza cada cara (siempre alineada a los ejes) en la capa de celdas finas que hay justo
    detrás, con el color de la textura en ese punto; luego baja a la rejilla VOX (color mayoritario).
    Devuelve dict (i,j,k)->color (srgb 0..1) en coordenadas de Roblox (x, y arriba, z)."""
    me = obj.data
    bm = bmesh.new(); bm.from_mesh(me); bm.transform(obj.matrix_world)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bm.faces.ensure_lookup_table()
    uvl = bm.loops.layers.uv.active
    mat = me.materials[0] if me.materials else None
    img = image_of(mat) if mat else None
    bc = lin2srgb(base_color(mat)) if mat else (1, 1, 1)
    fine = {}
    for f in bm.faces:
        n = f.normal
        k = max(range(3), key=lambda i: abs(n[i]))
        if abs(n[k]) < 0.5:
            continue
        u, v = [i for i in range(3) if i != k]
        vs = [l.vert.co.copy() for l in f.loops]
        uvs = [l[uvl].uv.copy() for l in f.loops] if uvl else None
        plane = sum(x[k] for x in vs) / 3
        ck = round(plane / FINE) - 1 if n[k] > 0 else round(plane / FINE)
        P = [(x[u], x[v]) for x in vs]
        (x0, y0), (x1, y1), (x2, y2) = P
        den = (y1 - y2) * (x0 - x2) + (x2 - x1) * (y0 - y2)
        if abs(den) < 1e-9:
            continue
        for a in range(math.floor(min(p[0] for p in P) / FINE), math.ceil(max(p[0] for p in P) / FINE)):
            for b in range(math.floor(min(p[1] for p in P) / FINE), math.ceil(max(p[1] for p in P) / FINE)):
                px, py = (a + 0.5) * FINE, (b + 0.5) * FINE
                w0 = ((y1 - y2) * (px - x2) + (x2 - x1) * (py - y2)) / den
                w1 = ((y2 - y0) * (px - x2) + (x0 - x2) * (py - y2)) / den
                w2 = 1 - w0 - w1
                if min(w0, w1, w2) < -1e-4:
                    continue
                idx = [0, 0, 0]; idx[k] = ck; idx[u] = a; idx[v] = b
                key = tuple(idx)
                if key in fine:
                    continue
                col = tuple(bc)
                if img is not None and uvs:
                    uv = uvs[0] * w0 + uvs[1] * w1 + uvs[2] * w2
                    h, w = img.shape[:2]
                    pix = img[min(h - 1, max(0, int(uv.y * h))), min(w - 1, max(0, int(uv.x * w)))]
                    col = tuple(min(1, max(0, float(pix[c]) * bc[c])) for c in range(3))
                fine[key] = col
    bm.free()
    r = int(round(VOX / FINE))
    groups = {}
    for key, col in fine.items():
        groups.setdefault((key[0] // r, key[1] // r, key[2] // r), []).append(col)
    coarse = {}
    for key, cols in groups.items():
        # color mayoritario (redondeado) del grupo
        cnt = {}
        for c in cols:
            q = tuple(round(x * 20) / 20 for x in c)
            cnt[q] = cnt.get(q, 0) + 1
        best = max(cnt, key=cnt.get)
        coarse[key] = best
    # blender (x, y, z) -> roblox (x, z, -y)
    return {(a, c, -b - 1): col for (a, b, c), col in coarse.items()}

def quantize(cells, n=14):
    cols = np.array(list(cells.values()), dtype=np.float32)
    if len(cols) == 0: return cells, []
    # k-means sencillo en RGB
    rng = np.random.default_rng(1)
    k = min(n, len(np.unique(np.round(cols * 32), axis=0)))
    cent = cols[rng.choice(len(cols), k, replace=False)]
    for _ in range(12):
        lab = np.argmin(((cols[:, None] - cent[None]) ** 2).sum(-1), 1)
        for i in range(k):
            m = cols[lab == i]
            if len(m): cent[i] = m.mean(0)
    keys = list(cells.keys())
    return {keys[i]: int(lab[i]) for i in range(len(keys))}, cent.tolist()

def greedy(cells):
    """une vóxeles del mismo color en cajas; los ocultos se pueden tragar con cualquiera"""
    occ = set(cells)
    def exposed(p):
        a, b, c = p
        return any(q not in occ for q in ((a+1,b,c),(a-1,b,c),(a,b+1,c),(a,b-1,c),(a,b,c+1),(a,b,c-1)))
    color = {p: (cells[p] if exposed(p) else -1) for p in occ}
    left = set(occ)
    boxes = []
    def ok(p, col):
        return p in left and (color[p] == -1 or color[p] == col or col == -1)
    for p in sorted(occ, key=lambda q: (q[1], q[2], q[0])):
        if p not in left: continue
        col = color[p]
        a, b, c = p
        # crece en x
        sx = 1
        while ok((a + sx, b, c), col): 
            if col == -1 and color[(a+sx,b,c)] != -1: col = color[(a+sx,b,c)]
            sx += 1
        # crece en z
        sz = 1
        while all(ok((a + i, b, c + sz), col) for i in range(sx)):
            if col == -1:
                for i in range(sx):
                    if color[(a+i,b,c+sz)] != -1: col = color[(a+i,b,c+sz)]; break
            sz += 1
        sy = 1
        while all(ok((a + i, b + sy, c + k), col) for i in range(sx) for k in range(sz)):
            if col == -1:
                for i in range(sx):
                    for k in range(sz):
                        if color[(a+i,b+sy,c+k)] != -1: col = color[(a+i,b+sy,c+k)]
            sy += 1
        for i in range(sx):
            for j in range(sy):
                for k in range(sz):
                    left.discard((a + i, b + j, c + k))
        boxes.append((a, b, c, sx, sy, sz, max(col, 0)))
    return boxes

result = {}
for bar, parts in BARS.items():
    entry = {}
    for name in [bar] + parts:
        objs = load(name)
        solid, glow = {}, {}
        for o in objs:
            g = "_Glow_" in o.name
            gname = o.name.split("_Glow_")[1].split(".")[0] if g else None
            cells = voxelize(o, g)
            if g:
                for k in cells: glow[k] = gname
            else:
                solid.update(cells)
        for k in glow: solid.pop(k, None)
        q, pal = quantize(solid)
        boxes = greedy(q)
        gboxes = []
        for gname in set(glow.values()):
            sub = {k: 0 for k, v in glow.items() if v == gname}
            gboxes += [(*bx[:6], gname) for bx in greedy(sub)]
        entry[name] = {"pal": pal, "boxes": boxes, "glow": gboxes}
        print(name, "vox", len(solid), "boxes", len(boxes), "glow", len(gboxes), flush=True)
    result[bar] = entry

def hexc(c):
    return "%02x%02x%02x" % tuple(int(round(v * 255)) for v in c)
lines = ["-- Generado por tools/voxelize_pullups.py a partir del FolkPullupPack (no editar a mano).",
         "-- Cada caja: {x, y, z, sx, sy, sz, color} en vóxeles; glow: {x, y, z, sx, sy, sz, \"nombre\"}.",
         "local M = {}", "M.Voxel = %s" % VOX, "M.Bars = {"]
for bar, entry in result.items():
    lines.append("\t%s = {" % bar)
    for name, e in entry.items():
        lines.append("\t\t%s = {" % name)
        lines.append("\t\t\tpal = { %s }," % ", ".join('"%s"' % hexc(c) for c in e["pal"]))
        lines.append("\t\t\tboxes = { %s }," % ", ".join("{%d,%d,%d,%d,%d,%d,%d}" % (b[0], b[1], b[2], b[3], b[4], b[5], b[6] + 1) for b in e["boxes"]))
        lines.append("\t\t\tglow = { %s }," % ", ".join('{%d,%d,%d,%d,%d,%d,"%s"}' % b for b in e["glow"]))
        lines.append("\t\t},")
    lines.append("\t},")
lines += ["}", "return M", ""]
open(OUT, "w", encoding="utf8", newline="\n").write("\n".join(lines))
print("written", OUT)
