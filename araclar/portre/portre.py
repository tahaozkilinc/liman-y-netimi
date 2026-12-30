"""Hikaye karakterlerinin oyuncak gibi 3B portreleri (Blender bpy, Cycles CPU).
Calistirma: python portre.py CIKTI_KLASORU [kisi ...]   (bpy kurulu Python 3 ile)"""
import math
import sys

import bpy
from mathutils import Vector

BOY = 384
ORNEK = 64
cikti = sys.argv[1]


def rgb(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c] + [1]


_mal = {}


def mal(h, puruz=0.55, metal=0.0, deri=False):
    k = (h, puruz, metal, deri)
    if k not in _mal:
        m = bpy.data.materials.new(h)
        m.use_nodes = True
        b = m.node_tree.nodes['Principled BSDF']
        b.inputs['Base Color'].default_value = rgb(h)
        b.inputs['Roughness'].default_value = puruz
        b.inputs['Metallic'].default_value = metal
        if deri:
            b.inputs['Subsurface Weight'].default_value = 0.18
            b.inputs['Subsurface Radius'].default_value = (0.25, 0.1, 0.06)
        _mal[k] = m
    return _mal[k]


def son(o, m, olcek=None, yer=None, don=None, alt=2):
    o.data.materials.append(m)
    if olcek:
        o.scale = olcek
    if yer:
        o.location = yer
    if don:
        o.rotation_euler = [math.radians(a) for a in don]
    if alt:
        s = o.modifiers.new('s', 'SUBSURF')
        s.levels = s.render_levels = alt
    for p in o.data.polygons:
        p.use_smooth = True
    return o


def top(yer, olcek, m, don=None):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=32)
    return son(bpy.context.object, m, olcek, yer, don, 0)


def kup(yer, olcek, m, don=None, pah=0.3):
    bpy.ops.mesh.primitive_cube_add(size=2)
    o = bpy.context.object
    o.data.materials.append(m)
    o.scale = olcek
    o.location = yer
    if don:
        o.rotation_euler = [math.radians(a) for a in don]
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    b = o.modifiers.new('b', 'BEVEL')
    b.width = min(olcek) * pah * 2
    b.segments = 6
    for p in o.data.polygons:
        p.use_smooth = True
    return o


def silindir(yer, r, boy, m, don=None, pah=0.04, r2=None):
    bpy.ops.mesh.primitive_cone_add(vertices=64, radius1=r, radius2=r if r2 is None else r2, depth=boy)
    o = bpy.context.object
    o.data.materials.append(m)
    o.location = yer
    if don:
        o.rotation_euler = [math.radians(a) for a in don]
    b = o.modifiers.new('b', 'BEVEL')
    b.width = pah
    b.segments = 4
    b.limit_method = 'ANGLE'
    for p in o.data.polygons:
        p.use_smooth = True
    return o


def halka(yer, R, r, m, don=None, olcek=None):
    bpy.ops.mesh.primitive_torus_add(major_radius=R, minor_radius=r, major_segments=64, minor_segments=20)
    return son(bpy.context.object, m, olcek, yer, don, 0)


def egri(nok, r, m):
    c = bpy.data.curves.new('c', 'CURVE')
    c.dimensions = '3D'
    c.bevel_depth = r
    c.bevel_resolution = 6
    c.use_fill_caps = True
    s = c.splines.new('NURBS')
    s.points.add(len(nok) - 1)
    for p, q in zip(s.points, nok):
        p.co = (*q, 1)
    s.use_endpoint_u = True
    s.order_u = 3
    o = bpy.data.objects.new('c', c)
    o.data.materials.append(m)
    bpy.context.collection.objects.link(o)
    return o


# Yuz -y yonune bakar. Bas merkezi (0,0,0), yari capi yaklasik 1.
def bas(ten, goz='3a2a20', kas='4a3a2c', kas_egim=0, gulus=0.16, burun=1.0):
    t = mal(ten, 0.5, deri=True)
    top((0, 0, 0), (0.92, 0.90, 1.04), t)
    top((0, -0.10, -0.48), (0.70, 0.72, 0.56), t)
    for s in (1, -1):
        top((s * 0.92, 0.05, -0.05), (0.14, 0.2, 0.25), t)
        top((s * 0.335, -0.80, 0.10), (0.125, 0.07, 0.165), mal('201612', 0.12))
        top((s * 0.335 + 0.045, -0.868, 0.165), (0.036, 0.02, 0.045), mal('ffffff', 0.2))
        top((s * 0.55, -0.70, -0.22), (0.17, 0.09, 0.12), mal('e08a78', 0.7, deri=True))
        o = egri([(s * 0.20, -0.86, 0.38 - s * 0.0 - kas_egim * 0.05), (s * 0.34, -0.86, 0.43), (s * 0.50, -0.78, 0.37 + kas_egim * 0.05)], 0.045, mal(kas, 0.8))
    top((0, -0.92, -0.10), (0.15 * burun, 0.17 * burun, 0.13 * burun), t)
    egri([(-0.24, -0.80, -0.42 + gulus * 0.6), (-0.1, -0.86, -0.46), (0.1, -0.86, -0.46), (0.24, -0.80, -0.42 + gulus * 0.6)], 0.030, mal('8a3b34', 0.5))
    silindir((0, 0.05, -1.05), 0.36, 0.6, t)


def govde(renk, yaka=None, ic=None, ic2=None):
    m = mal(renk, 0.75)
    top((0, 0.10, -2.15), (1.42, 0.78, 1.02), m)
    for s in (1, -1):
        top((s * 1.20, 0.10, -2.25), (0.46, 0.52, 0.8), m)
    if ic:
        o = kup((0, -0.50, -1.62), (0.30, 0.14, 0.62), mal(ic, 0.7), (-24, 0, 0), 0.25)
    if ic2:
        kup((0, -0.655, -1.66), (0.085, 0.05, 0.55), mal(ic2, 0.6), (-24, 0, 0), 0.3)
    if yaka:
        for s in (1, -1):
            kup((s * 0.30, -0.52, -1.42), (0.14, 0.08, 0.40), mal(yaka, 0.7), (-22, 0, s * 0 + s * 24), 0.3)


def rasim():
    bas('e8b493', kas='f1efe9', gulus=0.1, burun=1.25)
    k = mal('f4f1ea', 0.85)
    for s in (1, -1):
        egri([(0, -0.98, -0.26), (s * 0.22, -0.95, -0.27), (s * 0.44, -0.80, -0.36), (s * 0.56, -0.72, -0.30)], 0.10, k)
        top((s * 0.80, 0.0, -0.18), (0.17, 0.42, 0.34), k)
    top((0, 0.30, -0.1), (0.92, 0.72, 0.62), k)
    govde('22395e', yaka='1a2c4a', ic='f4f1ea', ic2='1a2c4a')
    b = mal('f7f5ef', 0.6)
    silindir((0, 0.02, 0.62), 0.94, 0.36, mal('1c2f50', 0.6), (-8, 0, 0))
    top((0, 0.05, 0.92), (1.20, 1.14, 0.30), b, (-8, 0, 0))
    top((0, -0.82, 0.50), (0.68, 0.48, 0.07), mal('14181f', 0.18), (18, 0, 0))
    halka((0, 0.0, 0.50), 0.95, 0.045, mal('e2b33a', 0.3, 0.8), (-8, 0, 0))
    top((0, -0.95, 0.74), (0.15, 0.06, 0.15), mal('e2b33a', 0.3, 0.8))
    for z in (-1.75, -2.05):
        for s in (1, -1):
            top((s * 0.42, -0.66, z), (0.07, 0.05, 0.07), mal('e2b33a', 0.3, 0.8))


def defne():
    bas('dfa27c', kas='3a261b', gulus=0.26, burun=0.85)
    s0 = mal('3b2417', 0.6)
    top((0, 0.26, 0.02), (0.98, 0.80, 0.95), s0)
    for s in (1, -1):
        top((s * 0.86, -0.12, -0.10), (0.13, 0.26, 0.42), s0)
    top((0.72, 0.62, -0.62), (0.32, 0.32, 0.72), s0, (0, -18, 0))
    govde('ef7d22', ic='f2ede2')
    for s in (1, -1):
        kup((s * 0.60, -0.50, -1.75), (0.12, 0.09, 0.62), mal('f3f0c6', 0.35), (-20, 0, 0), 0.3)
    y = mal('f6c026', 0.28)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=64, ring_count=32)
    o = son(bpy.context.object, y, (1.08, 1.10, 0.84), (0, 0.10, 0.56), (-10, 0, 0), 0)
    for v in o.data.vertices:
        v.co.z = max(v.co.z, -0.02)
    top((0, -0.06, 0.55), (1.14, 1.32, 0.08), y, (-10, 0, 0))
    kup((0, 0.10, 1.34), (0.12, 0.62, 0.09), y, (-6, 0, 0), 0.4)
    top((0, -0.90, 0.88), (0.17, 0.08, 0.17), mal('2a7fa8', 0.4))


def elif_():
    bas('f0c0a0', kas='6b3f26', gulus=0.2, burun=0.8)
    s0 = mal('7a4526', 0.5)
    top((0, 0.22, 0.22), (1.05, 0.92, 0.98), s0)
    for s in (1, -1):
        top((s * 0.86, 0.02, -0.36), (0.28, 0.46, 0.68), s0, (0, s * 6, 0))
    egri([(-0.86, -0.42, 0.50), (-0.3, -0.92, 0.72), (0.35, -0.86, 0.80), (0.88, -0.36, 0.42)], 0.13, s0)
    govde('1f8a86', yaka='17706d', ic='f6efe2')
    g = mal('b5452f', 0.25)
    for s in (1, -1):
        halka((s * 0.335, -0.94, 0.10), 0.235, 0.032, g, (90, 0, 0))
        egri([(s * 0.57, -0.92, 0.12), (s * 0.80, -0.60, 0.12), (s * 0.94, -0.05, 0.08)], 0.026, g)
        top((s * 0.94, -0.06, -0.36), (0.055, 0.055, 0.055), mal('e2b33a', 0.2, 0.9))
    egri([(-0.10, -0.98, 0.12), (0, -1.0, 0.16), (0.10, -0.98, 0.12)], 0.026, g)
    top((0.52, -0.62, -1.72), (0.11, 0.05, 0.11), mal('e2b33a', 0.3, 0.8))


def kenan():
    bas('e3ac88', kas='17120f', kas_egim=1.5, gulus=0.05, burun=1.0)
    s0 = mal('15120f', 0.22)
    top((0, 0.24, 0.24), (0.99, 0.90, 0.95), s0)
    for i in range(9):
        u = -0.68 + i * 0.17
        egri([(u - 0.06, -0.66 + abs(u) * 0.35, 0.66 - abs(u) * 0.2), (u * 0.95, -0.35, 1.10 - abs(u) * 0.22), (u * 0.85, 0.45, 1.12 - abs(u) * 0.2), (u * 0.7, 0.95, 0.5)], 0.13, s0)
    for s in (1, -1):
        top((s * 0.86, -0.08, 0.02), (0.08, 0.2, 0.34), s0)
    top((0, -0.80, -0.78), (0.17, 0.12, 0.15), s0)
    govde('4b525c', yaka='3c424b', ic='f5f3ee', ic2='a3202a')
    kup((0.66, -0.60, -1.78), (0.15, 0.05, 0.06), mal('a3202a', 0.6), (-20, 0, 0), 0.3)


def lale():
    bas('b9764f', kas='2a1a12', gulus=0.3, burun=0.9)
    s0 = mal('24160f', 0.65)
    for i in range(26):
        a = math.radians(-20 + i * 220 / 25)
        for k, z in enumerate((0.25, -0.15, -0.55, -0.92)):
            top((math.cos(a) * (0.92 + 0.05 * k), math.sin(a) * 0.72 + 0.12, z + 0.08 * math.sin(i * 2.3)), (0.24, 0.24, 0.24), s0)
    top((0, 0.3, 0.2), (0.98, 0.8, 0.9), s0)
    govde('f2705a', yaka='f8e8d0', ic='c98a64')
    h = mal('edc877', 0.85)
    top((0, 0.05, 0.60), (1.62, 1.50, 0.10), h, (-8, 0, 0))
    top((0, 0.10, 0.78), (0.94, 0.90, 0.62), h, (-8, 0, 0))
    halka((0, 0.05, 0.70), 0.94, 0.075, mal('2a7fa8', 0.6), (-8, 0, 0))
    halka((0, -0.10, -1.32), 0.46, 0.06, mal('f4efe4', 0.3), (-14, 0, 0))


def ingvar():
    bas('f0bd9f', kas='b4501f', gulus=0.12, burun=1.25)
    s0 = mal('c05a22', 0.75)
    for s in (1, -1):
        for i in range(5):
            top((s * (0.80 - i * 0.16), -0.30 - i * 0.11, -0.42 - i * 0.10), (0.24, 0.24, 0.30), s0)
        egri([(0, -0.98, -0.25), (s * 0.24, -0.94, -0.27), (s * 0.48, -0.78, -0.40)], 0.085, s0)
    top((0, -0.62, -0.92), (0.44, 0.34, 0.46), s0)
    govde('2f5d78', ic='2f5d78')
    halka((0, -0.02, -1.22), 0.50, 0.17, mal('e9e4d8', 0.95), (-8, 0, 0))
    for i in range(9):
        a = math.radians(210 + i * 15)
        kup((math.cos(a) * 1.18, 0.10 + math.sin(a) * 0.70, -1.86), (0.07, 0.03, 0.07), mal('f4efe4', 0.9), (0, 45, math.degrees(a) + 90), 0.2)
    k = mal('21406b', 0.95)
    top((0, 0.10, 0.52), (1.00, 0.96, 0.80), k)
    halka((0, 0.03, 0.50), 0.93, 0.15, mal('e9e4d8', 0.95), (-6, 0, 0), (1, 1, 1.5))
    top((0, 0.08, 1.36), (0.20, 0.20, 0.20), mal('c5302c', 0.95))


def nadir():
    bas('c58a5e', kas='1d1410', gulus=0.24, burun=1.1)
    s0 = mal('1d1410', 0.7)
    for s in (1, -1):
        egri([(0, -0.98, -0.25), (s * 0.20, -0.95, -0.27), (s * 0.40, -0.84, -0.36)], 0.06, s0)
        egri([(s * 0.80, -0.32, -0.35), (s * 0.60, -0.62, -0.72), (0, -0.78, -0.92)], 0.075, s0)
    b = mal('f7f3ea', 0.9)
    top((0, 0.22, 0.38), (1.08, 1.0, 0.86), b, (-10, 0, 0))
    for s in (1, -1):
        top((s * 0.98, 0.18, -0.55), (0.26, 0.62, 0.95), b, (0, s * 7, 0))
    top((0, 0.72, -0.6), (0.95, 0.42, 1.0), b)
    for z, q in ((0.72, 0.93), (0.86, 0.88)):
        halka((0, 0.12, z), q, 0.055, mal('1b1b1e', 0.6), (-10, 0, 0))
    govde('f2ead8', yaka='e3d7bd', ic='f7f3ea')
    for s in (1, -1):
        kup((s * 0.60, -0.50, -1.75), (0.12, 0.09, 0.62), mal('f0a02c', 0.4), (-20, 0, 0), 0.3)
    top((0.52, -0.64, -1.72), (0.10, 0.05, 0.13), mal('2f7f8c', 0.3))


KISI = {'rasim': (rasim, '9fd0e8', '3f7fae'), 'defne': (defne, 'ffe2a8', 'd98a2c'), 'elif': (elif_, 'bfe6d8', '3b9486'),
        'kenan': (kenan, 'd9c4c4', '7c3540'), 'lale': (lale, 'ffd2b8', 'd8674f'), 'ingvar': (ingvar, 'd6e2ea', '5b7f95'),
        'nadir': (nadir, 'ffe0a6', 'cf8f3e')}


def sahne(ad):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _mal.clear()
    f, acik, koyu = KISI[ad]
    f()
    sc = bpy.context.scene
    # arka fon: arkada parlak buyuk disk
    m = bpy.data.materials.new('fon')
    m.use_nodes = True
    n = m.node_tree
    n.nodes.clear()
    e = n.nodes.new('ShaderNodeEmission')
    g = n.nodes.new('ShaderNodeValToRGB')
    t = n.nodes.new('ShaderNodeTexGradient')
    t.gradient_type = 'SPHERICAL'
    c = n.nodes.new('ShaderNodeTexCoord')
    mp = n.nodes.new('ShaderNodeMapping')
    mp.inputs['Scale'].default_value = (0.24, 0.24, 0.24)
    o = n.nodes.new('ShaderNodeOutputMaterial')
    g.color_ramp.elements[0].color = rgb(koyu)
    g.color_ramp.elements[1].color = rgb(acik)
    n.links.new(c.outputs['Object'], mp.inputs[0])
    n.links.new(mp.outputs[0], t.inputs[0])
    n.links.new(t.outputs[0], g.inputs[0])
    n.links.new(g.outputs[0], e.inputs[0])
    n.links.new(e.outputs[0], o.inputs[0])
    bpy.ops.mesh.primitive_plane_add(size=30, location=(0, 5, 0), rotation=(math.pi / 2, 0, 0))
    bpy.context.object.data.materials.append(m)
    for yer, guc, boy, renk in (((-3.2, -4.6, 4.2), 420, 3.0, (1, 0.95, 0.88)), ((4.0, -3.4, 1.0), 130, 3.0, (0.82, 0.9, 1)), ((1.8, 3.4, 3.6), 380, 2.0, (1, 1, 1))):
        l = bpy.data.lights.new('l', 'AREA')
        l.energy, l.size, l.color = guc, boy, renk
        q = bpy.data.objects.new('l', l)
        q.location = yer
        q.rotation_euler = (Vector((0, 0, -0.3)) - Vector(yer)).to_track_quat('-Z', 'Y').to_euler()
        sc.collection.objects.link(q)
    w = bpy.data.worlds.new('w')
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes['Background'].inputs[0].default_value = (0.55, 0.62, 0.70, 1)
    w.node_tree.nodes['Background'].inputs[1].default_value = 0.45
    k = bpy.data.cameras.new('k')
    k.lens = 70
    ko = bpy.data.objects.new('k', k)
    ko.location = (1.5, -9.2, 0.35)
    ko.rotation_euler = (Vector((0.02, 0, -0.26)) - ko.location).to_track_quat('-Z', 'Y').to_euler()
    sc.collection.objects.link(ko)
    sc.camera = ko
    r = sc.render
    r.engine = 'CYCLES'
    sc.cycles.samples = ORNEK
    sc.cycles.use_denoising = True
    r.resolution_x = r.resolution_y = BOY
    r.image_settings.file_format = 'PNG'
    r.image_settings.color_mode = 'RGB'
    sc.view_settings.view_transform = 'Standard'
    r.filepath = '%s/%s.png' % (cikti, ad)
    bpy.ops.render.render(write_still=True)


for ad in sys.argv[2:] or KISI:
    sahne(ad)
