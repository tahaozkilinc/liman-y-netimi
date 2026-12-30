"""Uygulama simgesi: gun batiminda limana giren konteyner gemisi (Blender, Cycles).

Kullanim: python simge.py CIKTI.png [BOY] [ORNEK]      (bpy kurulu python ile)
"""
import math
import random
import sys

import bpy

CIKTI = sys.argv[1]
BOY = int(sys.argv[2]) if len(sys.argv) > 2 else 1024
ORNEK = int(sys.argv[3]) if len(sys.argv) > 3 else 96

bpy.ops.wm.read_factory_settings(use_empty=True)
sahne = bpy.context.scene
random.seed(4)


def madde(ad, renk, puruz=0.5, metal=0.0, isima=0.0):
    m = bpy.data.materials.new(ad)
    m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (*renk, 1)
    b.inputs['Roughness'].default_value = puruz
    b.inputs['Metallic'].default_value = metal
    if isima:
        b.inputs['Emission Color'].default_value = (*renk, 1)
        b.inputs['Emission Strength'].default_value = isima
    return m


def renk(h):
    return tuple((int(h[i:i + 2], 16) / 255) ** 2.2 for i in (0, 2, 4))


def ag(ad, v, f, m, yumusak=False):
    d = bpy.data.meshes.new(ad)
    d.from_pydata(v, [], f)
    d.validate()
    d.update()
    o = bpy.data.objects.new(ad, d)
    sahne.collection.objects.link(o)
    for x in (m if isinstance(m, list) else [m]):
        d.materials.append(x)
    for p in d.polygons:
        p.use_smooth = yumusak
    return o


def kutu(ad, x, y, z, en, boy, yuk, m, pah=0.0):
    """Merkezi x, y; tabani z."""
    a, b = en / 2, boy / 2
    v = [(x + i * a, y + j * b, z + k * yuk) for k in (0, 1) for j in (-1, 1) for i in (-1, 1)]
    o = ag(ad, v, [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)], m)
    if pah:
        q = o.modifiers.new('pah', 'BEVEL')
        q.width = pah
        q.segments = 2
    return o


# ---------------------------------------------------------------- gemi (pruvasi -y yonunde)
B, UZUN = 21.0, 230.0


def pruva(z):
    """Bas bodoslamasinin egimi: su kesimi guverteden geridedir."""
    return 16.0 * (1 - max(0.0, min(1.0, z / 24.0))) ** 1.25


def kenar(s, z):
    """Pruvadan s metre geride, z yuksekliginde yarim genislik."""
    k = max(0.0, min(1.0, z / 24.0))
    bas = pruva(z)
    giris = 78.0 - 36.0 * k ** 1.6
    t = max(0.0, min(1.0, (s - bas) / giris))
    return B * (1 - (1 - t) ** (2.0 + 0.7 * k))


def ust(s):
    return 21.0 + 6.0 * max(0.0, 1 - s / 46.0) ** 1.4


def govde():
    sl = [0, .25, .6, 1, 1.6, 2.4, 3.4, 5, 7, 9, 11.5, 14, 17, 20, 24, 28, 33, 38, 44, 50, 58, 66, 76, 90, 120, 170, UZUN]
    kat = 26
    v, f, mi = [], [], []
    for yon in (-1, 1):
        t0 = len(v)
        for s in sl:
            for i in range(kat + 1):
                z = -4 + (ust(s) + 4) * i / kat
                y = s + pruva(z) * max(0.0, 1 - s / 90.0)       # ag bodoslamayi izler
                v.append((yon * kenar(y, z), y, z))
        for a in range(len(sl) - 1):
            for i in range(kat):
                q = [t0 + a * (kat + 1) + i, t0 + (a + 1) * (kat + 1) + i, t0 + (a + 1) * (kat + 1) + i + 1, t0 + a * (kat + 1) + i + 1]
                f.append(q if yon < 0 else q[::-1])
    o = ag('govde', v, f, madde('govde', renk('123a5e'), 0.42), True)
    # boya: su kesimi kirmizi, uzerinde ince beyaz kusak
    n = o.data.materials[0].node_tree
    b = n.nodes['Principled BSDF']
    g = n.nodes.new('ShaderNodeNewGeometry')
    a = n.nodes.new('ShaderNodeSeparateXYZ')
    r = n.nodes.new('ShaderNodeValToRGB')
    c = n.nodes.new('ShaderNodeMapRange')
    c.inputs['From Min'].default_value = 0
    c.inputs['From Max'].default_value = 30
    n.links.new(g.outputs['Position'], a.inputs[0])
    n.links.new(a.outputs['Z'], c.inputs['Value'])
    n.links.new(c.outputs[0], r.inputs[0])
    r.color_ramp.interpolation = 'CONSTANT'
    e = r.color_ramp.elements
    e[0].color = (*renk('b5321f'), 1)
    e[1].position = 5.2 / 30
    e[1].color = (*renk('f1f4f6'), 1)
    q = e.new(6.4 / 30)
    q.color = (*renk('0f4a7c'), 1)
    n.links.new(r.outputs[0], b.inputs['Base Color'])
    # kupeste ve guverte
    beyaz = madde('beyaz', renk('eef2f5'), 0.4)
    v, f = [], []
    for s in sl:
        z = ust(s)
        s += pruva(z) * max(0.0, 1 - s / 90.0)
        w = kenar(s, z)
        v += [(-w, s, z), (-w * 0.985, s, z + 0.9), (w * 0.985, s, z + 0.9), (w, s, z), (-max(0, w - 2.2), s, z - 1.2), (max(0, w - 2.2), s, z - 1.2)]
    for a in range(len(sl) - 1):
        i, j = a * 6, a * 6 + 6
        f += [(i, i + 1, j + 1, j), (i + 3, j + 3, j + 2, i + 2), (i + 4, i + 5, j + 5, j + 4), (i + 1, i + 4, j + 4, j + 1), (i + 2, j + 2, j + 5, i + 5)]
    ag('kupeste', v, f, beyaz, False)
    # capa yuvasi ve capa
    koyu = madde('koyu', renk('1a222b'), 0.5, 0.5)
    for y in (-1, 1):
        s, z = 13.0, 17.0
        w = kenar(s, z)
        for dz, en, yk in ((0, .8, 4.2), (-.4, 3.4, 1.0)):
            kutu('capa', y * (w - .1), s - 0.6, z - 2 + dz, en, 1.0, yk, koyu, .2)
    # pruva diregi
    kutu('direk', 0, 9, 26, .9, .9, 11, beyaz)
    bpy.ops.mesh.primitive_uv_sphere_add(radius=.7, location=(0, 8.6, 37.6))
    bpy.context.object.data.materials.append(madde('fener', (1.0, .78, .42), .5, 0, 30))
    return beyaz, koyu


def konteynerler():
    r = [renk(x) for x in ('f2a53a', 'e8eef2', 'c23b2a', '1f8a8c', 'f2a53a', '2f6fa8', 'd9643a', '2d8a5b')]
    ms = []
    for i, x in enumerate(r):
        m = madde('kon%d' % i, x, 0.42)
        n = m.node_tree
        g = n.nodes.new('ShaderNodeNewGeometry')
        w = n.nodes.new('ShaderNodeTexWave')
        w.bands_direction = 'X'
        w.inputs['Scale'].default_value = 1.35
        bu = n.nodes.new('ShaderNodeBump')
        bu.inputs['Strength'].default_value = .5
        bu.inputs['Distance'].default_value = .25
        n.links.new(g.outputs['Position'], w.inputs['Vector'])
        n.links.new(w.outputs['Fac'], bu.inputs['Height'])
        n.links.new(bu.outputs[0], n.nodes['Principled BSDF'].inputs['Normal'])
        ms.append(m)
    k = 4.9
    for b, (s, n, kat) in enumerate(((44, 7, 3), (60, 8, 4), (76, 8, 5), (92, 8, 6), (108, 8, 6))):
        son = -1
        for i in range(n):
            for j in range(kat):
                if j == kat - 1 and random.random() < .22:
                    continue
                c = random.randrange(len(ms))
                while c == son:
                    c = random.randrange(len(ms))
                son = c
                kutu('k', (i - (n - 1) / 2) * k, s + 7, 21 + j * 5.0, k - .22, 14, 4.8, ms[c], .14)


def kopru(beyaz):
    cam = madde('cam', (.05, .10, .16), .1, .6)
    kutu('kopru', 0, 134, 20, 38, 12, 34, beyaz)
    kutu('kopru2', 0, 132, 54, 48, 11, 6, beyaz, .3)
    kutu('camlar', 0, 126.4, 56.2, 45, .3, 2.4, cam)
    kutu('radar', 0, 134, 60, 1.4, 1.4, 9, beyaz)
    for y in (-14, 14):
        kutu('anten', y, 134, 60, .7, .7, 5, beyaz)


def vinc(x, y, yon, m, k=1.0, kalk=0.0):
    """Rihtim vinci: dort ayak, kopru kirisi, tepe catisi ve gergiler. yon: denize uzanan taraf."""
    p = lambda a, b, c, e, d, h: kutu('vinc', x + yon * a * k, y + b * k, c * k, e * k, d * k, h * k, m, .15)
    for a in (0, 24):
        for b in (-9, 9):
            p(a - 24, b, 0, 2.6, 2.6, 62)
        p(a - 24, 0, 58, 2.4, 20, 3.4)
        p(a - 24, 0, 16, 2.2, 20, 2.6)
    p(-12, -9, 28, 24, 1.8, 2)
    p(-12, 9, 28, 24, 1.8, 2)
    for b in (-4, 4):
        p(4, b, 61, 96, 1.7, 3.6)
    p(-26, 0, 64.5, 12, 11, 7)
    p(0, -4, 64, 2, 2, 30)
    p(0, 4, 64, 2, 2, 30)
    p(0, 0, 91, 2.6, 10.4, 3.6)
    for hx, hz in ((50, 64), (26, 64), (-40, 64)):
        for b in (-4, 4):
            c = bpy.data.curves.new('g', 'CURVE')
            c.dimensions = '3D'
            c.bevel_depth = .42 * k
            s = c.splines.new('POLY')
            s.points.add(1)
            s.points[0].co = (x, y + b * k, 93 * k, 1)
            s.points[1].co = (x + yon * hx * k, y + b * k, hz * k, 1)
            o = bpy.data.objects.new('g', c)
            c.materials.append(m)
            sahne.collection.objects.link(o)


beyaz, koyu = govde()
konteynerler()
kopru(beyaz)
turuncu = madde('vinc', renk('f28a1e'), 0.4)
vinc(62, 60, -1, turuncu)
vinc(62, 150, -1, turuncu)
vinc(-88, 210, 1, turuncu)
rihtim = madde('rihtim', renk('55606a'), .8)
kutu('rihtim', 112, 160, -4, 104, 340, 9, rihtim)
kutu('rihtim2', -150, 330, -4, 130, 380, 9, rihtim)

# ---------------------------------------------------------------- deniz
bpy.ops.mesh.primitive_plane_add(size=6000, location=(0, 1500, 0))
su = madde('su', renk('0c5272'), .14)
n = su.node_tree
b = n.nodes['Principled BSDF']
g = n.nodes.new('ShaderNodeNewGeometry')
onceki = None
for olcek, guc, uz in ((.045, .55, 2.6), (.22, .4, .55)):
    t = n.nodes.new('ShaderNodeTexNoise')
    t.inputs['Scale'].default_value = olcek
    t.inputs['Detail'].default_value = 3
    es = n.nodes.new('ShaderNodeVectorMath')
    es.operation = 'MULTIPLY'
    es.inputs[1].default_value = (.55, 1.5, 1)
    bu = n.nodes.new('ShaderNodeBump')
    bu.inputs['Strength'].default_value = guc
    bu.inputs['Distance'].default_value = uz
    n.links.new(g.outputs['Position'], es.inputs[0])
    n.links.new(es.outputs[0], t.inputs['Vector'])
    n.links.new(t.outputs['Fac'], bu.inputs['Height'])
    if onceki:
        n.links.new(onceki.outputs[0], bu.inputs['Normal'])
    onceki = bu
n.links.new(onceki.outputs[0], b.inputs['Normal'])
bpy.context.object.data.materials.append(su)
# pruva dalgasi
kopuk = madde('kopuk', (.93, .97, 1), .6)
v, f = [], []
for i in range(41):
    s = 15.4 + i * 2.4
    a = max(0, 1 - i / 40)
    for y in (-1, 1):
        w = kenar(s, 0)
        d = i * .42 + .5
        h = 2.6 * a ** 1.3 * (1 + .25 * math.sin(i * 1.9 + y))
        v += [(y * (w - .5), s, h), (y * (w + d * .55 + .6), s - .8, h * .75), (y * (w + d + 1.4 + .5 * math.sin(i * 2.3)), s, -.15)]
    if i:
        j = len(v) - 12
        f += [(j, j + 1, j + 7, j + 6), (j + 1, j + 2, j + 8, j + 7), (j + 3, j + 9, j + 10, j + 4), (j + 4, j + 10, j + 11, j + 5)]
ag('kopuk', v, f, kopuk, True)

# ---------------------------------------------------------------- gok ve isik
d = bpy.data.worlds.new('gok')
sahne.world = d
d.use_nodes = True
n = d.node_tree
co = n.nodes.new('ShaderNodeTexCoord')
a = n.nodes.new('ShaderNodeSeparateXYZ')
r = n.nodes.new('ShaderNodeValToRGB')
n.links.new(co.outputs['Generated'], a.inputs[0])
n.links.new(a.outputs['Z'], r.inputs[0])
e = r.color_ramp.elements
e[0].position, e[0].color = 0, (*renk('ffe2ae'), 1)
e[1].position, e[1].color = 1, (*renk('0a2f63'), 1)
for p, h in ((.06, 'ffc987'), (.15, 'f7ad7c'), (.26, '9db8c4'), (.40, '2f86c0'), (.58, '125a9c')):
    e.new(p).color = (*renk(h), 1)
n.links.new(r.outputs[0], n.nodes['Background'].inputs[0])
n.nodes['Background'].inputs[1].default_value = 1.0
bpy.ops.mesh.primitive_uv_sphere_add(radius=150, segments=64, ring_count=32, location=(-1150, 2600, 520))
bpy.context.object.data.materials.append(madde('gunes', (1.0, .84, .55), .5, 0, 4))


def gunes(guc, renk_, ac):
    l = bpy.data.lights.new('g', 'SUN')
    l.energy, l.color, l.angle = guc, renk_, .05
    o = bpy.data.objects.new('g', l)
    o.rotation_euler = [math.radians(x) for x in ac]
    sahne.collection.objects.link(o)


gunes(4.2, (1.0, .93, .82), (50, 0, -38))         # onden soldan ana isik
gunes(2.0, (1.0, .66, .38), (-70, 0, -18))         # arkadan gunes: kenarlar parlar

# ---------------------------------------------------------------- kamera
k = bpy.data.cameras.new('k')
k.lens = 76
o = bpy.data.objects.new('k', k)
o.location = (-70, -134, 11)
sahne.collection.objects.link(o)
h = bpy.data.objects.new('hedef', None)
h.location = (-6, 34, 31.5)
sahne.collection.objects.link(h)
c = o.constraints.new('TRACK_TO')
c.target, c.track_axis, c.up_axis = h, 'TRACK_NEGATIVE_Z', 'UP_Y'
sahne.camera = o
k.clip_end = 8000

sahne.render.engine = 'CYCLES'
sahne.cycles.samples = ORNEK
sahne.cycles.use_denoising = True
sahne.cycles.max_bounces = 6
sahne.render.resolution_x = sahne.render.resolution_y = BOY
sahne.view_settings.view_transform = 'AgX'
sahne.view_settings.look = 'AgX - High Contrast'
sahne.view_settings.exposure = .22
sahne.render.filepath = CIKTI
bpy.ops.render.render(write_still=True)
