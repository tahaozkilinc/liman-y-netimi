"""Uygulama simgesinin 3B sahnesi (Blender 5.3, bpy). Cikti: kare PNG.

Kullanim: python logo3b.py CIKTI.png [piksel] [ornek]
"""
import math
import random
import sys

import bpy
from mathutils import Vector

CIKTI = sys.argv[1]
PIKSEL = int(sys.argv[2]) if len(sys.argv) > 2 else 512
ORNEK = int(sys.argv[3]) if len(sys.argv) > 3 else 48

# olculer (birim: govde genisligi yaklasik 2.4)
BOY, EN, YUK = 7.0, 2.7, 1.75      # govde
KX, KY, KZ = 1.30, 0.74, 0.70      # konteyner: boy, en, yukseklik

bpy.ops.wm.read_factory_settings(use_empty=True)
sah = bpy.context.scene


def hx(h, a=1.0):
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(((v + 0.055) / 1.055) ** 2.4 if v > 0.04045 else v / 12.92 for v in c) + (a,)


def mal(ad, renk, puruz=0.32, metal=0.0, kaplama=0.35, isima=0.0):
    m = bpy.data.materials.new(ad)
    m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = hx(renk)
    b.inputs['Roughness'].default_value = puruz
    b.inputs['Metallic'].default_value = metal
    b.inputs['Coat Weight'].default_value = kaplama
    b.inputs['Coat Roughness'].default_value = 0.12
    if isima:
        b.inputs['Emission Color'].default_value = hx(renk)
        b.inputs['Emission Strength'].default_value = isima
    return m


KIRMIZI, LACI, BEYAZ = mal('kirmizi', 'e02a1f'), mal('laci', '0e3f86'), mal('beyaz', 'f7f7f4')
SARI, KOYU = mal('sari', 'ffb400'), mal('koyu', '20262e', 0.5)
GUV, CAM = mal('guverte', 'c9512e', 0.6, kaplama=0.0), mal('cam', '0b2b45', 0.08)
KONT = [mal('k%d' % i, r) for i, r in enumerate(('ff6a13', '1f8fff', 'ffc21a', '17b890', 'f2f2ee', 'e5352b'))]


def ag(ad, v, f, mt, yumusak=False, pah=0.0):
    me = bpy.data.meshes.new(ad)
    me.from_pydata(v, [], f)
    me.update()
    o = bpy.data.objects.new(ad, me)
    sah.collection.objects.link(o)
    for m in mt if isinstance(mt, list) else [mt]:
        me.materials.append(m)
    if yumusak:
        for p in me.polygons:
            p.use_smooth = True
    if pah:
        b = o.modifiers.new('pah', 'BEVEL')
        b.width, b.segments = pah, 3
        for p in me.polygons:
            p.use_smooth = True
        o.modifiers.new('n', 'WEIGHTED_NORMAL')
    return o


def kutu(x, y, z, sx, sy, sz, m, pah=0.05, ust=None):
    a, b, c = sx / 2, sy / 2, sz / 2
    v = [(x + i * a, y + j * b, z + k * c) for i in (-1, 1) for j in (-1, 1) for k in (-1, 1)]
    f = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    o = ag('kutu', v, f, m, pah=pah)
    if ust:
        o.parent = ust
    return o


def konteyner(x, y, z, m, ust=None):
    """x,y merkez, z taban."""
    kutu(x, y, z + KZ / 2, KX, KY, KZ, m, 0.045, ust)
    for i in range(7):       # oluklar
        px = x - KX / 2 + 0.15 + i * (KX - 0.30) / 6
        for s in (-1, 1):
            kutu(px, y + s * KY / 2, z + KZ / 2, 0.075, 0.05, KZ - 0.20, m, 0.018, ust)
        kutu(px, y, z + KZ, 0.075, KY - 0.18, 0.045, m, 0.015, ust)
    for s in (-1, 1):        # kapak cubuklari
        for dy in (-0.24, -0.09, 0.09, 0.24):
            kutu(x + s * KX / 2, y + dy, z + KZ / 2, 0.05, 0.045, KZ - 0.16, m, 0.014, ust)


def govde():
    n, sat = 40, [(-0.55, 0.62), (0.0, 0.80), (0.42, 0.90), (0.46, 0.905), (1.05, 0.985), (1.12, 0.99), (YUK, 1.0)]
    v, f, mi = [], [], []
    for i in range(n + 1):
        s = i / n
        for z, w in sat:
            u = max(0.0, z) / YUK
            on = max(0.0, (s - 0.50) / 0.50)
            kes = (1 - on ** (2.6 + 1.2 * u)) ** (0.80 + 0.35 * (1 - u))
            arka = 1 - 0.18 * max(0.0, (0.14 - s) / 0.14) ** 2
            y = EN / 2 * w * kes * arka
            x = -BOY / 2 + BOY * s + on ** 2 * (u * 0.95 - 0.1)
            zz = z + (0.62 * on ** 1.8 + 0.12 * max(0, 0.2 - s) / 0.2) * u ** 1.2
            v += [(x, y, zz), (x, -y, zz)]
    k = len(sat)
    ix = lambda i, j, t: (i * k + j) * 2 + t
    for i in range(n):
        for j in range(k - 1):
            m = 0 if j < 2 else (1 if j in (2, 4) else 2)
            m = [0, 0, 2, 1, 1, 2][j] if j < 6 else 1
            f.append((ix(i, j, 0), ix(i, j + 1, 0), ix(i + 1, j + 1, 0), ix(i + 1, j, 0)))
            f.append((ix(i, j, 1), ix(i + 1, j, 1), ix(i + 1, j + 1, 1), ix(i, j + 1, 1)))
            mi += [m, m]
    f.append(tuple(ix(0, j, 0) for j in range(k)) + tuple(ix(0, j, 1) for j in reversed(range(k))))
    mi.append(1)
    o = ag('govde', v, f, [KIRMIZI, LACI, BEYAZ], True)
    for p, m in zip(o.data.polygons, mi):
        p.material_index = m
    ss = o.modifiers.new('k', 'SOLIDIFY')
    ss.thickness, ss.offset = 0.10, -1
    # guverte
    gv, gf = [], []
    for i in range(n + 1):
        a = v[ix(i, k - 1, 0)]
        gv += [(a[0], a[1] * 0.80, a[2] - 0.26), (a[0] - 0.05, -a[1] * 0.80, a[2] - 0.26)]
    for i in range(int(n * 0.86)):
        gf.append((2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2))
    ag('guverte', gv, gf, GUV)


govde()
G = YUK - 0.22
random.seed(4)
ren = [[0, 2, 1], [3, 4, 5], [1, 0, 2]]
for ix_, x in enumerate((1.22, -0.14, -1.50)):
    for iy, y in enumerate((-0.78, 0.0, 0.78)):
        for iz in range([2, 3, 3][ix_]):
            konteyner(x, y, G + 0.02 + iz * (KZ + 0.02), KONT[(ix_ * 2 + iy * 3 + iz * 1 + (iy == 1) * iz) % 6])
# kopruustu
kx = -2.75
kutu(kx, 0, G + 0.95, 0.95, 2.15, 1.9, BEYAZ, 0.09)
kutu(kx, 0, G + 2.15, 1.00, 2.45, 0.55, BEYAZ, 0.09)
kutu(kx + 0.03, 0, G + 2.62, 0.98, 2.2, 0.50, BEYAZ, 0.10)
kutu(kx + 0.10, 0, G + 2.62, 0.92, 2.10, 0.26, CAM, 0.04)
kutu(kx - 0.05, 0, G + 3.02, 0.5, 0.8, 0.5, KIRMIZI, 0.08)
kutu(kx - 0.05, 0, G + 3.05, 0.52, 0.82, 0.14, BEYAZ, 0.03)


def silindir(a, b, r, m, pah=True):
    a, b = Vector(a), Vector(b)
    bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=r, depth=(b - a).length, location=(a + b) / 2)
    o = bpy.context.object
    o.rotation_mode = 'QUATERNION'
    o.rotation_quaternion = (b - a).to_track_quat('Z', 'Y')
    o.data.materials.append(m)
    for p in o.data.polygons:
        p.use_smooth = len(p.vertices) == 4
    return o


# vincin indirdigi konteyner
asili = bpy.data.objects.new('asili', None)
sah.collection.objects.link(asili)
konteyner(0, 0, 0, KONT[2], asili)
kutu(0, 0, KZ + 0.13, KX + 0.12, KY + 0.10, 0.15, KOYU, 0.04, asili)
kutu(0, 0, KZ + 0.95, 0.62, 0.44, 0.34, SARI, 0.08, asili)
for sx in (-1, 1):
    for sy in (-1, 1):
        silindir((sx * 0.55, sy * 0.30, KZ + 0.2), (sx * 0.2, sy * 0.12, KZ + 0.85), 0.032, KOYU).parent = asili
for sy in (-1, 1):
    silindir((0, sy * 0.12, KZ + 1.05), (0, sy * 0.12, KZ + 9), 0.035, KOYU).parent = asili
asili.location = (1.62, 0.05, G + 2 * (KZ + 0.02) + 0.62)
asili.rotation_euler = (0.03, -0.05, 0.30)

# capa
for s in (-1, 1):
    c = bpy.data.objects.new('capa', None)
    sah.collection.objects.link(c)
    silindir((0, 0, -0.26), (0, 0, 0.22), 0.05, BEYAZ).parent = c
    silindir((-0.15, 0, 0.12), (0.15, 0, 0.12), 0.042, BEYAZ).parent = c
    bpy.ops.mesh.primitive_torus_add(major_radius=0.085, minor_radius=0.035, location=(0, 0, 0.30), rotation=(math.pi / 2, 0, 0))
    bpy.context.object.parent = c
    bpy.context.object.data.materials.append(BEYAZ)
    for i in range(10):
        a0, a1 = math.pi * (1.08 + i * 0.084), math.pi * (1.08 + (i + 1) * 0.084)
        silindir((0.25 * math.cos(a0), 0, 0.25 * math.sin(a0)), (0.25 * math.cos(a1), 0, 0.25 * math.sin(a1)), 0.045, BEYAZ).parent = c
    c.location = (2.92, s * 0.93, 1.42)
    c.rotation_euler = (s * -0.32, 0, s * -0.72)
    c.scale = (1.15, 1.15, 1.15)

# deniz
bpy.ops.mesh.primitive_grid_add(x_subdivisions=260, y_subdivisions=260, size=44)
su = bpy.context.object
for q in su.data.vertices:
    x, y = q.co.x, q.co.y
    q.co.z = -0.28 + 0.055 * math.sin(x * 1.1 + y * 0.7) + 0.045 * math.sin(y * 1.7 - x * 0.9) + 0.022 * math.sin(x * 3.1 + y * 2.3) + 0.018 * math.sin(y * 4.3 - x * 2.2)
for p in su.data.polygons:
    p.use_smooth = True
sm = mal('su', '0a86c9', 0.22, kaplama=0.0)
nt = sm.node_tree
b = nt.nodes['Principled BSDF']
g = nt.nodes.new('ShaderNodeNewGeometry')
ay = nt.nodes.new('ShaderNodeSeparateXYZ')
r = nt.nodes.new('ShaderNodeValToRGB')
mp = nt.nodes.new('ShaderNodeMapRange')
mp.inputs['From Min'].default_value, mp.inputs['From Max'].default_value = -0.40, -0.16
r.color_ramp.elements[0].color, r.color_ramp.elements[1].color = hx('0563a8'), hx('25c0ea')
nt.links.new(g.outputs['Position'], ay.inputs[0])
nt.links.new(ay.outputs['Z'], mp.inputs[0])
nt.links.new(mp.outputs[0], r.inputs[0])
nt.links.new(r.outputs[0], b.inputs['Base Color'])
su.data.materials.append(sm)
# pruva kopugu: govdeyi izleyen yumusak toplar
kopuk = mal('kopuk', 'ffffff', 0.55, kaplama=0.0)
for s in (-1, 1):
    for i in range(46):
        t = i / 45
        on = max(0.0, (1 - t * 0.92 - 0.50) / 0.50)
        w = EN / 2 * 0.80 * (1 - on ** 2.6) ** 1.15
        x = -BOY / 2 + BOY * (1 - t * 0.92) - on ** 2 * 0.1
        rr = (0.30 - 0.17 * t) * random.uniform(0.75, 1.15)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=12, radius=rr, location=(x + random.uniform(-.05, .05), s * (w + 0.06 + 0.10 * t + random.uniform(0, 0.08)), -0.24 + 0.05 * (1 - t)))
        o = bpy.context.object
        o.scale.z = 0.72
        o.data.materials.append(kopuk)
        for p in o.data.polygons:
            p.use_smooth = True

# gok: kameraya gore dikey gecis
dun = bpy.data.worlds.new('gok')
sah.world = dun
dun.use_nodes = True
n = dun.node_tree
arka = n.nodes['Background']
tc, sp, rr = n.nodes.new('ShaderNodeTexCoord'), n.nodes.new('ShaderNodeSeparateXYZ'), n.nodes.new('ShaderNodeValToRGB')
el = rr.color_ramp.elements
el[0].position, el[0].color = 0.0, hx('a9e2ff')
el[1].position, el[1].color = 0.36, hx('0a4fc0')
for p, c in ((0.03, '9bdcff'), (0.10, '4fbcfa'), (0.20, '1f93f2')):
    e = el.new(p)
    e.color = hx(c)
n.links.new(tc.outputs['Generated'], sp.inputs[0])
n.links.new(sp.outputs['Z'], rr.inputs[0])
n.links.new(rr.outputs[0], arka.inputs['Color'])
arka.inputs['Strength'].default_value = 0.75


def isik(tur, yer, hedef, guc, renk, boy):
    l = bpy.data.lights.new(tur, tur)
    l.energy, l.color = guc, hx(renk)[:3]
    if tur == 'AREA':
        l.size = boy
    else:
        l.angle = boy
    o = bpy.data.objects.new(tur, l)
    o.location = yer
    o.rotation_euler = (Vector(hedef) - Vector(yer)).to_track_quat('-Z', 'Y').to_euler()
    sah.collection.objects.link(o)


isik('SUN', (3, -9, 8), (0, 0, 0), 5.0, 'ffe9c0', 0.06)
isik('AREA', (9, 6, 5), (1, 0, 1.5), 420, 'bfe6ff', 5)
isik('AREA', (-7, 5, 7), (0, 0, 2), 700, 'ffd08a', 4)

kam = bpy.data.cameras.new('k')
kam.lens = 58
ko = bpy.data.objects.new('k', kam)
ko.location = (12.4, -7.7, 3.2)
ko.rotation_euler = (Vector((0.25, 0.0, 2.15)) - ko.location).to_track_quat('-Z', 'Y').to_euler()
sah.collection.objects.link(ko)
sah.camera = ko

sah.render.engine = 'CYCLES'
sah.cycles.device = 'CPU'
sah.cycles.samples = ORNEK
sah.cycles.use_denoising = True
sah.cycles.max_bounces = 6
sah.render.resolution_x = sah.render.resolution_y = PIKSEL
sah.view_settings.view_transform = 'Standard'
sah.view_settings.look = 'None'
sah.view_settings.gamma = 0.92
sah.render.image_settings.file_format = 'PNG'
sah.render.filepath = CIKTI
bpy.ops.render.render(write_still=True)
