"""Dunyayi kurar: zemin, su maskesi, sabit bolgeler ve hareketli parca modelleri.

Kullanim: python3 harita.py            (hepsi)
"""
import json
import math
import os
import sys
import time

import numpy as np
import trimesh
from PIL import Image, ImageFilter
from scipy import ndimage
from shapely.geometry import LineString, MultiPolygon, Point, Polygon, box
from shapely.ops import unary_union

import atlas
import modeller as M
from kit import Ag, glb_yaz, golge_pisir, rgb, v3, Golgeleyici

KOK = os.path.abspath(os.path.join(os.path.dirname(__file__), '../..'))
MODEL = os.path.join(KOK, 'assets/modeller')
DOKU = os.path.join(KOK, 'assets/dokular')
H = json.load(open(os.path.join(KOK, 'data/harita.json'), encoding='utf-8'))
SU = H['su_y']
rng = np.random.default_rng(42)
lambalar, projektorler = [], []


def dik(x0, z0, x1, z1):
    return box(min(x0, x1), min(z0, z1), max(x0, x1), max(z0, z1))


# ================================================================== ZEMIN
liman = unary_union([
    dik(-150, -265, 0, 145), dik(-150, 0, 330, 145), dik(210, -130, 330, 145),
    dik(196, -265, 300, -175), dik(300, -265, 330, 145),
])
kiyi_bati = [(-150, -40), (-176, -44), (-206, -58), (-232, -86), (-250, -124), (-272, -166), (-312, -206), (-372, -240),
             (-450, -262), (-560, -300), (-900, -330)]
kiyi_dogu = [(330, -265), (348, -282), (392, -300), (452, -312), (520, -345), (600, -390), (700, -400), (1100, -430)]
kara_bati = Polygon([(-150, 145)] + kiyi_bati + [(-900, 700), (-150, 700)])
kara_dogu = Polygon([(330, 145)] + kiyi_dogu + [(1100, 700), (330, 700)])
kara = unary_union([liman, kara_bati, kara_dogu, dik(-900, 140, 1100, 700)]).buffer(0.01).buffer(-0.01)

dogal = LineString(kiyi_bati).buffer(26, cap_style=2).union(LineString(kiyi_dogu).buffer(24, cap_style=2))
kum = dogal.intersection(kara).difference(liman)

yol_ana = [LineString([(-38, 700), (-38, -152)]), LineString([(-900, 158), (1100, 158)]), LineString([(342, 158), (342, -240)])]
genis = {0: 15, 1: 15, 2: 12}
yollar = [l.buffer(genis[i] / 2, cap_style=2) for i, l in enumerate(yol_ana)]
kp = H['kamyon_yolu']['noktalar']
dongu = LineString(kp[1:9]).buffer(4.6, join_style=1)
sehir_yol = []
for z in (214, 270, 326, 392, 470, 560):
    sehir_yol.append(LineString([(-900, z), (1100, z)]).buffer(4.5, cap_style=2))
for x in (-420, -340, -262, -186, -112, 36, 112, 190, 266, 420, 500, 590):
    sehir_yol.append(LineString([(x, 158), (x, 700)]).buffer(4.5, cap_style=2))
sehir_yol += [LineString([(-112, 158), (-112, -30)]).buffer(4, cap_style=2), LineString([(-38, -14), (-150, -14)]).buffer(4, cap_style=2)]
rihtim_yolu = [dik(-28, 27, 330, 34.5), dik(206, 64, 330, 71), dik(232, -120, 240, 30)]
yol = unary_union(yollar + [dongu] + sehir_yol + rihtim_yolu).intersection(kara)

apron = unary_union([dik(-24, -262, 0, 0), dik(-24, 0, 226, 26), dik(210, -130, 226, 0), dik(-150, -262, -140, -40),
                     dik(-24, -262, -150, -252), dik(-128, -186, -40, -166)])
cakil = unary_union([dik(-32, 101, 330, 122), dik(-900, 103, -44, 121).intersection(dik(-900, 103, -150, 121)), dik(-150, 103, -44, 121)])
insaat = dik(200, -261, 296, -179)
saha = unary_union([dik(12, 38, 204, 62), dik(12, 68, 204, 94), dik(-136, -250, -30, -198), dik(-140, -126, -62, -46), dik(246, 76, 326, 140)])
kaldirim = unary_union([yollar[1].buffer(3.5), *[s.buffer(2.2) for s in sehir_yol[:18]]]).intersection(kara)
park = dik(250, 34.5, 300, 62)

# -- isaretler
sari, beyaz = [], []


def cizgi(l, a, b, g=0.22):
    l.append(LineString([a, b]).buffer(g / 2, cap_style=2))


def kesik(l, a, b, g=0.22, dolu=3.0, bos=4.0):
    a, b = np.array(a, float), np.array(b, float)
    L = np.linalg.norm(b - a)
    d = (b - a) / L
    s = 0
    while s < L:
        cizgi(l, a + d * s, a + d * min(L, s + dolu), g)
        s += dolu + bos


kesik(beyaz, (-38, 200), (-38, 124))
kesik(beyaz, (-38, 98), (-38, -146))
for s in (-7, 7):
    cizgi(beyaz, (-38 + s, 98), (-38 + s, 36), 0.25)
    cizgi(beyaz, (-38 + s, 24), (-38 + s, -8), 0.25)
    cizgi(beyaz, (-38 + s, -20), (-38 + s, -132), 0.25)
for x0, x1 in ((-500, -48), (-28, 420)):
    kesik(sari, (x0, 158), (x1, 158), 0.3)
    for s in (-6.9, 6.9):
        cizgi(beyaz, (x0, 158 + s), (x1, 158 + s), 0.25)
kesik(beyaz, (-22, 30.7), (240, 30.7))
kesik(beyaz, (236, -118), (236, 24))
kesik(beyaz, (-122, -138), (-52, -138), dolu=2)
for z in (-157.0, -163.0):
    cizgi(sari, (-122, z), (-52, z), 0.25)
# vinc raylari
raylar = []
for x in (-4, -20):
    raylar.append(LineString([(x, -258), (x, -4)]).buffer(0.32, cap_style=2))
for z in (4, 22):
    raylar.append(LineString([(4, z), (206, z)]).buffer(0.32, cap_style=2))
for x in (214, 224.4):
    raylar.append(LineString([(x, -126), (x, -4)]).buffer(0.28, cap_style=2))
# rihtim kenari
cizgi(sari, (-1.0, -262), (-1.0, -1), 0.45)
cizgi(sari, (-1.0, 1.0), (211, 1.0), 0.45)
cizgi(sari, (211, 0), (211, -129), 0.45)
for z in np.arange(-250, -10, 12):
    cizgi(sari, (-23.6, z), (-20.8, z + 2.8), 0.3)
for x in np.arange(6, 200, 6):
    cizgi(sari, (x, 23.4), (x + 2.2, 25.6), 0.28)
# yaya gecitleri
for (x, z, y) in ((-38, 40, 'x'), (-38, -24, 'x'), (-38, 146, 'x'), (-56, 158, 'z'), (-20, 158, 'z'), (246, 158, 'z'), (216, 30.7, 'z')):
    for k in np.arange(-6, 6.1, 1.5):
        if y == 'x':
            beyaz.append(dik(x + k - 0.4, z - 1.8, x + k + 0.4, z + 1.8))
        elif abs(k) < (3.4 if z < 100 else 7):
            beyaz.append(dik(x - 1.8, z + k - 0.4, x + 1.8, z + k + 0.4))
# saha blok cizgileri, otopark
for z0, z1 in ((38, 62), (68, 94)):
    for z in (z0 + 1, z1 - 1):
        cizgi(sari, (12, z), (204, z), 0.25)
    for x in np.arange(12, 205, 12.8):
        cizgi(beyaz, (x, z0 + 1), (x, z0 + 2.6), 0.18)
for x in np.arange(252, 299, 3.1):
    for z in (36, 52):
        cizgi(beyaz, (x, z), (x, z + 5.4), 0.16)
sari_u, beyaz_u, ray_u = (unary_union(q).intersection(kara) for q in (sari, beyaz, raylar))

TIP = {'cim': 0.0, 'kum': 0.2, 'beton': 0.4, 'asfalt': 0.6, 'cizgi': 0.8, 'cakil': 1.0}
katman = [  # alttan uste
    (kara, 'cim', rgb('8f9a58')),
    (kum, 'kum', rgb('e3c795')),
    (liman, 'asfalt', rgb('aca291')),
    (kaldirim, 'beton', rgb('c4b9a5')),
    (saha.intersection(kara), 'asfalt', rgb('a1998b')),
    (park, 'asfalt', rgb('8f8a82')),
    (apron.intersection(kara), 'beton', rgb('cbbda5')),
    (insaat, 'kum', rgb('b99b66')),
    (yol, 'asfalt', rgb('86817a')),
    (cakil.intersection(kara), 'cakil', rgb('a3978a')),
    (ray_u, 'cizgi', rgb('6b6660')),
    (sari_u, 'cizgi', rgb('e0a92c')),
    (beyaz_u, 'cizgi', rgb('e9e4d8')),
]


def zemin_agi():
    p, u, c, f, k = [], [], [], [], 0
    ust = None
    parcalar = []
    for g, tip, renk in reversed(katman):
        q = g if ust is None else g.difference(ust)
        ust = g if ust is None else ust.union(g)
        parcalar.append((q, tip, renk))
    for q, tip, renk in parcalar:
        if q.is_empty:
            continue
        # buyuk cokgenleri karelere bol (golge ve kirpma icin)
        polis = [w for w in (q.geoms if hasattr(q, 'geoms') else [q]) if w.geom_type == 'Polygon' and w.area > 0.01]
        for w in polis:
            try:
                v, t = trimesh.creation.triangulate_polygon(w, engine='earcut')
            except Exception as e:
                print('  ucgenleme atlandi', e)
                continue
            if len(t) == 0:
                continue
            P = np.column_stack([v[:, 0], np.zeros(len(v)), v[:, 1]])
            a, b, d = P[t[:, 0]], P[t[:, 1]], P[t[:, 2]]
            ters = np.cross(b - a, d - a)[:, 1] < 0
            t = t.copy()
            t[ters] = t[ters][:, ::-1]
            p.append(P)
            c.append(np.tile([*renk, TIP[tip]], (len(P), 1)))
            f.append(t + k)
            k += len(P)
    a = Ag()
    P = np.concatenate(p)
    a._ekle(P, np.tile([0, 1, 0], (len(P), 1)), np.zeros((len(P), 2)), np.concatenate(c), np.concatenate(f))
    return a


def kiyi_duvari():
    """Rihtim duvarlari ve kumsal egimi."""
    m = Ag()
    km = Ag()
    dogal_hat = LineString(kiyi_bati).union(LineString(kiyi_dogu)).buffer(1.2)
    halka = list(kara.exterior.coords)
    if Polygon(halka).exterior.is_ccw:
        halka = halka[::-1]
    dis = kara.buffer(17, join_style=1)
    for (x0, z0), (x1, z1) in zip(halka[:-1], halka[1:]):
        L = math.hypot(x1 - x0, z1 - z0)
        if L < 0.02 or min(z0, z1) > 600 or max(abs(x0), abs(x1)) > 895 and x0 == x1:
            continue
        mid = Point((x0 + x1) / 2, (z0 + z1) / 2)
        d = ((x1 - x0) / L, (z1 - z0) / L)
        nx, nz = d[1], -d[0]
        if kara.contains(Point(mid.x + nx * 0.5, mid.y + nz * 0.5)):
            nx, nz = -nx, -nz
        if dogal_hat.contains(mid):
            continue
        a, b = (x0, z0), (x1, z1)
        if np.cross((b[0] - a[0], 0, b[1] - a[1]), (0, 1, 0)) @ np.array([nx, 0, nz]) < 0:
            a, b = b, a
        n = max(1, round(L / 7))
        m.dortgen((a[0], -5, a[1]), (b[0], -5, b[1]), (b[0], -0.5, b[1]), (a[0], -0.5, a[1]), 'beton', rgb('8f8676'), n, 1)
        o = 0.25
        m.dortgen((a[0] + nx * o, -0.55, a[1] + nz * o), (b[0] + nx * o, -0.55, b[1] + nz * o), (b[0] + nx * o, 0.02, b[1] + nz * o), (a[0] + nx * o, 0.02, a[1] + nz * o), 'beton', rgb('d6c9b2'), n, 1)
        m.dortgen((a[0] + nx * o, 0.02, a[1] + nz * o), (b[0] + nx * o, 0.02, b[1] + nz * o), (b[0] - nx * .5, 0.02, b[1] - nz * .5), (a[0] - nx * .5, 0.02, a[1] - nz * .5), 'beton', rgb('ddd0b9'), n, 1)
    # kumsal egimi
    for hat, yon in ((kiyi_bati, 1), (kiyi_dogu, -1)):
        pts = np.array(hat, float)
        nr = []
        for i in range(len(pts)):
            t = pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]
            t /= np.linalg.norm(t)
            q = np.array([t[1], -t[0]])
            if kara.contains(Point(*(pts[i] + q * 3))):
                q = -q
            nr.append(q)
        for i in range(len(pts) - 1):
            a, b, na, nb = pts[i], pts[i + 1], nr[i], nr[i + 1]
            for (o0, y0, o1, y1) in ((0, 0.0, 8, -1.4), (8, -1.4, 20, -4.5)):
                A, B = a + na * o0, b + nb * o0
                C, D = b + nb * o1, a + na * o1
                qs = [(A[0], y0, A[1]), (B[0], y0, B[1]), (C[0], y1, C[1]), (D[0], y1, D[1])]
                if np.cross(np.subtract(qs[1], qs[0]), np.subtract(qs[3], qs[0]))[1] < 0:
                    qs = [qs[1], qs[0], qs[3], qs[2]]
                km.dortgen(*qs, 'kum', rgb('e3c795') if o0 == 0 else rgb('b9a477'), 4, 1)
    m.ekle(km)
    return m


# ================================================================== TEPELER
def yuk_alani(x, z):
    """Tepe yuksekligi."""
    p = Point(x, z)
    d = 0.0
    if x < -190:
        d = kara_bati.exterior.distance(p) if kara_bati.contains(p) else 0
        # sadece z<60 tarafi yukselsin
        k = np.clip((95 - z) / 90, 0, 1) * np.clip((-x - 205) / 70, 0, 1)
    elif x > 380:
        d = kara_dogu.exterior.distance(p) if kara_dogu.contains(p) else 0
        k = np.clip((60 - z) / 120, 0, 1) * np.clip((x - 385) / 70, 0, 1)
    else:
        return 0.0
    d = max(0.0, d - 20)
    h = 44 * (1 - math.exp(-d / 46.0)) * k
    h *= 0.72 + 0.35 * math.sin(x * 0.021 + 1.3) * math.cos(z * 0.027) + 0.22 * math.sin(x * 0.053 + z * 0.041)
    return max(0.0, h)


def tepeler():
    m = Ag()
    agaclar = Ag()
    adim = 15.0
    for (xa, xb, za, zb) in ((-760, -190, -330, 110), (380, 900, -430, 80)):
        xs, zs = np.arange(xa, xb + 1, adim), np.arange(za, zb + 1, adim)
        Y = np.array([[yuk_alani(x, z) for z in zs] for x in xs])
        JX, JZ = (rng.random(Y.shape) - 0.5) * 6, (rng.random(Y.shape) - 0.5) * 6
        for i in range(len(xs) - 1):
            for j in range(len(zs) - 1):
                y = [Y[i, j + 1], Y[i + 1, j + 1], Y[i + 1, j], Y[i, j]]
                if max(y) < 0.6:
                    continue
                q = [(xs[a] + JX[a, b], Y[a, b] - 0.6, zs[b] + JZ[a, b]) for a, b in ((i, j + 1), (i + 1, j + 1), (i + 1, j), (i, j))]
                for t in ((0, 1, 2), (0, 2, 3)):
                    A, B, C = (np.array(q[k]) for k in t)
                    n = np.cross(B - A, C - A)
                    n /= np.linalg.norm(n)
                    e = np.clip((0.86 - n[1]) * 6, 0, 1)
                    c = np.array(rgb('8d9a52')) * (0.88 + rng.random() * 0.2) * (1 - e) + np.array(rgb('b59c76')) * (0.85 + rng.random() * 0.25) * e
                    m.ucgen_ekle(A, B, C, tuple(np.clip(c, 0, 1)), 'kaya' if e > 0.5 else 'yaprak')
        say = 0
        while say < 330:
            x, z = xa + rng.random() * (xb - xa), za + rng.random() * (zb - za)
            y = yuk_alani(x, z)
            if y < 3 or (x < -480 or x > 640) and rng.random() < 0.6:
                continue
            s = 1.6 + rng.random() * 1.7
            t = 0.8 + rng.random() * 0.3
            M._top(agaclar, x, y + s * 0.6, z, s * 1.5, tuple(q * t for q in rgb('66803f')), rng, 5, 3)
            say += 1
    return m, agaclar


# ================================================================== BOLGELER
def dalgakiran():
    m = Ag()
    su = Ag()
    hatlar = [([(-150, -268), (0, -268), (30, -291)], 5.5, 2.2), ([(346, -286), (290, -318), (236, -346)], 8.0, 2.4),
              ([(-153, -262), (-153, -240)], 3, 2.0)]
    for pts, g, r in hatlar:
        l = LineString(pts)
        n = int(l.length * g / 9)
        for _ in range(n):
            s = rng.random() * l.length
            p = l.interpolate(s)
            q = l.interpolate(min(l.length, s + 1))
            w = (rng.random() - 0.5) * 2
            dx, dz = q.x - p.x, q.y - p.y
            L = math.hypot(dx, dz) or 1
            x, z = p.x - dz / L * w * g, p.y + dx / L * w * g
            if liman.buffer(-1).contains(Point(x, z)):
                continue
            m.ekle(M.kaya(rng, r * (0.7 + rng.random() * 0.6)), (x, -2.5 + 1.6 * (1 - abs(w)), z), rng.random() * 360)
    for (x, z) in ((30, -291), (236, -346)):
        for i in range(44):
            a = rng.random() * 6.28
            d = 6 + rng.random() * 6
            m.ekle(M.kaya(rng, 2.2 * (0.7 + rng.random() * 0.5)), (x + d * math.cos(a), -1.2 - (d - 6) * 0.35, z + d * math.sin(a)), rng.random() * 360)
    # mol yolu
    for a, b, w in (((0, -264), (30, -290), 5.0), ((344, -285), (292, -316), 5.0), ((292, -316), (238, -345), 5.0)):
        a, b = np.array(a, float), np.array(b, float)
        m.cubuk((a[0], -1.2, a[1]), (b[0], -1.2, b[1]), w, 2.9, rgb('c9bda8'), 'beton', nv=5)
    m.ekle(M.deniz_feneri(False), (30, 0.2, -291), -30)
    m.ekle(M.deniz_feneri(True), (236, 0.2, -346), 40)
    return m


def lamba_koy(m, x, z, yaw=0, cift=False, yuk=9.0):
    m.ekle(M.lamba(yuk, cift), (x, 0, z), yaw)
    a = math.radians(yaw)
    for s in ((1, -1) if cift else (1,)):
        lambalar.append([round(x + s * 2 * math.cos(a), 2), yuk + 0.1, round(z - s * 2 * math.sin(a), 2)])


def projektor_koy(m, x, z, yuk=24.0):
    m.ekle(M.projektor(yuk), (x, 0, z))
    projektorler.append([x, yuk - 0.7, z])


def bant_yapisi(m):
    """Rihtim bandi, aktarma kulesi, egik galeri. Bant yuzeyi oyunda cizilir."""
    b = H['bant']
    r = M.MAVI_K
    q = b['rihtim']
    x, y = q['x'], q['y']
    for s in (1, -1):
        m.cubuk((x + s * 0.95, y - 0.35, q['z0']), (x + s * 0.95, y - 0.35, q['z1']), 0.22, 0.55, r, 'metal')
    for z in np.arange(q['z0'], q['z1'], -6):
        for s in (1, -1):
            m.cubuk((x + s * 1.0, 0, z), (x + s * 0.95, y - 0.3, z), 0.24, renk=r, uc=False)
        m.cubuk((x - 0.95, y - 0.55, z), (x + 0.95, y - 0.55, z), 0.2, renk=r, uc=False)
        m.silindir((x - 0.8, y - 0.2, z), (x + 0.8, y - 0.2, z), 0.14, 0.14, 6, renk=M.KOYU)
    m.kutu(x, 0, q['z0'] + 1, 2.6, y + 0.4, 1.6, 'metal', M.SARI)
    # aktarma kulesi
    e = b['egik']
    kz = q['z1']
    for sx in (1, -1):
        for sz in (1, -1):
            m.cubuk((x + sx * 3, 0, kz + sz * 3), (x + sx * 3, 11.5, kz + sz * 3), 0.45, renk=r)
        m.cubuk((x + sx * 3, 0.4, kz - 3), (x + sx * 3, 5.2, kz + 3), 0.22, renk=r, uc=False)
    m.kutu(x, 5.2, kz, 7.0, 0.3, 7.0, 'izgara', M.GRI, alt=True)
    m.kutu(x, 5.5, kz - 1.9, 6.6, 6.0, 2.8, 'panel', rgb('dfd7c6'), ust='sac', ust_renk=rgb('b7b1a5'))
    m.kutu(x + 2.4, 5.5, kz + 1.0, 1.8, 6.0, 3.0, 'panel', rgb('dfd7c6'))
    m.kutu(x, 11.5, kz, 7.6, 0.45, 7.6, 'sac', rgb('4e7aa2'), ust='sac', ust_renk=rgb('6d97bb'), alt=True)
    # egik galeri (ustu acik kafes kopru)
    A, B = v3(e['x0'], e['y0'], e['z']), v3(e['x1'], e['y1'], e['z'])
    for s in (1, -1):
        o = v3(0, 0, s * 1.35)
        m.cubuk(A + o + v3(0, -0.4, 0), B + o + v3(0, -0.4, 0), 0.3, 0.5, r, 'metal')
        m.cubuk(A + o + v3(0, 1.5, 0), B + o + v3(0, 1.5, 0), 0.22, renk=r, uc=False)
        n = 9
        for i in range(n):
            p, q2 = A + (B - A) * i / n, A + (B - A) * (i + 1) / n
            a, c = (p + v3(0, -0.4, 0), q2 + v3(0, 1.5, 0)) if i % 2 == 0 else (p + v3(0, 1.5, 0), q2 + v3(0, -0.4, 0))
            m.cubuk(a + o, c + o, 0.16, renk=r, uc=False)
            m.cubuk(p + o + v3(0, -0.4, 0), p + o + v3(0, 1.5, 0), 0.16, renk=r, uc=False)
    m.dortgen(B + v3(0, -0.62, 1.3), A + v3(0, -0.62, 1.3), A + v3(0, -0.62, -1.3), B + v3(0, -0.62, -1.3), 'izgara', M.GRI, 6, 1)
    for i in (0.27, 0.93):
        p = A + (B - A) * i
        for s in (1, -1):
            m.cubuk((p[0], 0, p[2] + s * 1.8), (p[0], p[1] - 0.5, p[2] + s * 1.3), 0.4, renk=r)
        m.cubuk((p[0], p[1] * 0.5, p[2] - 1.5), (p[0], p[1] * 0.5, p[2] + 1.5), 0.25, renk=r)


def bolge_dokme():
    m = Ag()
    s = H['silo']
    m.ekle(M.tahil_silosu(s['sutun'], s['yaricap'], 30.0, s['ara']), (s['x'], 0, s['z']))
    m.ekle(M.yukleme_sundurmasi(58), (s['x'] + 2, 0, -160))
    for i in range(6):
        x = s['x'] + (i - 2.5) * s['ara']
        if i in (2, 4):
            m.ekle(M.yukleme_agzi(), (x, 0, -160))
    bant_yapisi(m)
    # kantarlar
    k = H['kamyon_yolu']
    m.ekle(M.kantar(), (-34, 0, k['kantar_giris_z']))
    m.ekle(M.kantar(), (-42, 0, k['kantar_cikis_z']))
    m.ekle(M.kantar_kulubesi(), (-38, 0, k['kantar_giris_z']))
    # rihtim donanimi
    for z in np.arange(-255, -6, 9.5):
        M.usturmaca(m, 0, z)
        M.baba(m, -1.5, z + 4)
    for z in np.arange(-250, -20, 30):
        lamba_koy(m, -28.5, z, 180)
    for z in (-110, -86, -40, 10):
        lamba_koy(m, -47.5, z, 0)
    for (x, z) in ((-27, -188), (-54, -128), (-139, -132)):
        projektor_koy(m, x, z)
    # ambar deposu (yatay depo) ve ofis
    m.ekle(M.depo(46, 19, 7, rgb('b9c3c4'), rgb('ddd5c4')), (-84, 0, -118))
    m.ekle(M.ofis(13, 2, 9, rgb('ece4d3')), (-58, 0, -90), 90)
    for i in range(5):
        m.kutu(-57 + 0.2 * i, 0, -108 - i * 2.4, 2.2, 1.2, 2.0, 'cadir', M.BEYAZ)
    # genel kargo gemisi (yarimadanin ucu) ve saha
    konteyner_yigini = M.konteyner_blok
    for (x, z, nx, nz, y) in ((-112, -238, 3, 8, 3), (-70, -238, 3, 8, 3), (-112, -209, 3, 6, 2), (-70, -209, 3, 6, 3)):
        konteyner_yigini(m, x, z, nx, nz, y, rng, 'x', azami=4)
    m.ekle(M.saha_vinci(25, 16, M.MAVI, 9), (-91, 0, -238), 90)
    for z in (-245, -222, -200):
        projektor_koy(m, -30, z, 20) if z == -222 else None
    return m


def gemi_genel():
    m = Ag()
    m.ekle(M.dokme_gemi(rgb('33546d'), rgb('8b9a8c'), kapali=True, baca=rgb('d8a23a')), (9.2, SU + 0.2, -222), 0, (0.82, 0.86, 0.72))
    return m


def bolge_sivi():
    m = Ag()
    for (x, z, r, h) in ((-124, -100, 9.5, 10.5), (-124, -76, 9.5, 10.5), (-101, -88, 9.5, 10.5), (-124, -56, 5.0, 8), (-110, -58, 5.0, 8)):
        m.ekle(M.tank(r, h), (x, 0, z))
    for (a, b) in (((-140, -112), (-88, -112)), ((-88, -112), (-88, -46)), ((-88, -46), (-140, -46)), ((-140, -46), (-140, -112))):
        m.cubuk((a[0], 0.5, a[1]), (b[0], 0.5, b[1]), 0.4, 1.0, rgb('cfc6b4'), 'beton')
    for i, z in enumerate((-86, -88, -90)):
        m.silindir((-150, 1.0, z), (-134, 1.0, z), 0.3, 0.3, 6, renk=(M.KIRMIZI, M.SARI, M.CELIK)[i])
        m.silindir((-150, 1.0, z), (-150, 4.0, z), 0.3, 0.3, 6, renk=(M.KIRMIZI, M.SARI, M.CELIK)[i])
    m.ekle(M.tanker(), (-161.5, SU + 0.3, -150), 180)
    projektor_koy(m, -80, -52)
    for z in np.arange(-250, -50, 11):
        M.baba(m, -148.6, z)
        m.kutu(-150.35, -2.2, z + 4, 0.7, 1.9, 1.7, 'lastik')
    return m


def bolge_konteyner():
    m = Ag()
    for (x, z) in ((34, 50), (81, 50), (133, 50), (180, 50), (34, 81), (81, 81), (133, 81), (180, 81)):
        M.konteyner_blok(m, x, z, 3, 6, 3, rng, 'x', azami=5)
    for (x, z) in ((58, 50), (156, 50), (30, 81), (108, 81), (182, 81)):
        m.ekle(M.saha_vinci(25, 18.5, M.MAVI, 9), (x, 0, z), 90)
    for x in (66, 122):
        m.ekle(M.rihtim_vinci(-4, -22, 16, 31, 34, -30, 50, M.MAVI, ev=M.BEYAZ, olc=1.1), (x, 0, 0), 90)
    # yayici (spreader) ve asili konteyner
    for x, z, y in ((66, -10, 23), (122, -16, 27)):
        a = Ag()
        a.ekle(M.vinc_arabasi(), (0, 0, 0))
        m.ekle(a, (x, 29.8, z), 90)
        m.kutu(x, y + M.K_Y, z, 12.4, 0.5, 2.6, 'duz', M.SARI)
        M.konteyner(m, x, y, z, 'x', M.KONT_RENK[2], tip=1)
        for sx in (1, -1):
            for sz in (1, -1):
                m.cubuk((x + sx * 1.6, y + 3.2, z + sz), (x + sx * 1.6, 30, z + sz), 0.09, renk=M.SIYAH, uc=False)
    for x in np.arange(6, 206, 9.5):
        M.usturmaca(m, x, 0, 'z')
        M.baba(m, x + 4, 1.6)
    for x in np.arange(14, 206, 30):
        lamba_koy(m, x, 35.8, 90)
    for (x, z) in ((8, 65), (106, 65), (207, 65), (8, 97), (207, 97)):
        projektor_koy(m, x, z)
    # hareketsiz araclar
    renkler = [M.KIRMIZI, M.BEYAZ, M.SARI, M.MAVI, M.TURUNCU]
    for i, (x, z, y) in enumerate(((52, 28.6, 90), (96, 32.8, -90), (150, 28.6, 90), (186, 32.8, -90), (140, 13, 90), (88, 10, 90), (44, 15, 90))):
        c = Ag()
        c.ekle(M.cekici(renkler[i % 5]))
        if i % 3 != 2:
            c.ekle(M.dorse_konteyner(M.KONT_RENK[(i * 3) % 14]))
        m.ekle(c, (x, 0, z), y)
    m.ekle(M.istifci(), (107, 0, 52), 200)
    m.ekle(M.istifci(), (108, 0, 90), 20)
    for (x, z) in ((20, 14), (112, 18), (170, 16)):
        m.ekle(M.forklift(), (x, 0, z), rng.random() * 360)
    return m


def gemi_konteyner():
    m = Ag()
    m.ekle(M.konteyner_gemisi(rng), (98, SU, -13.4), 90)
    return m


def demiryolu():
    m = Ag()
    travers = Ag()
    for z in (105.5, 111.5, 117.5):
        for s in (0.75, -0.75):
            for (a, b) in ((-900, 330),):
                m.cubuk((a, 0.16, z + s), (b, 0.16, z + s), 0.14, 0.2, rgb('8b8379'), nv=20, uc=False)
        for x in np.arange(-240, 330, 2.6):
            travers.dortgen((x - .5, 0.03, z + 1.35), (x + .5, 0.03, z + 1.35), (x + .5, 0.03, z - 1.35), (x - .5, 0.03, z - 1.35), 'ahsap', rgb('6f5c4b'))
    m.ekle(travers)
    renk = [rgb('8c4a38'), rgb('c18a34'), rgb('5c7a86'), rgb('9d3f34')]
    for z, x0, n, yon, lo in ((105.5, 40, 9, 90, True), (111.5, 96, 10, 90, True), (117.5, -10, 7, 90, False)):
        x = x0
        for i in range(n):
            k = M.KONT_RENK[rng.integers(14)] if (i + int(z)) % 3 else None
            m.ekle(M.vagon(renk[rng.integers(4)], k), (x, 0.2, z), 90)
            x += 14.6
        if lo:
            m.ekle(M.lokomotif(), (x + 1.4, 0.2, z), 90)
    for x in (58, 136):
        m.ekle(M.saha_vinci(23, 15, M.MAVI, 9), (x, 0, 111.5), 90)
    for x in np.arange(-20, 320, 42):
        lamba_koy(m, x, 124.5, 90)
    return m


def bolge_dogu():
    m = Ag()
    # sag rihtim: genel yuk gemisi ve portal vincler
    for z in np.arange(-124, -6, 9.5):
        m.kutu(209.6, -2.2, z, 0.7, 1.9, 1.7, 'lastik')
        M.baba(m, 211.6, z + 4)
    m.ekle(M.portal_vinc(aci=172), (219.2, 0, -100))
    m.ekle(M.portal_vinc(aci=200), (219.2, 0, -52))
    m.ekle(M.depo(58, 26, 8, rgb('cfc9bc'), rgb('d9d0be')), (272, 0, -96), 90)
    m.ekle(M.depo(40, 24, 7, rgb('b8b3a8'), rgb('d5cbb8'), 'sac_pasli'), (272, 0, -34), 90)
    m.ekle(M.depo(46, 30, 7, rgb('c6c1b5'), rgb('d5cbb8'), bol=2), (314, 0, -160), 90)
    m.ekle(M.depo(40, 22, 7, rgb('d3cdc0'), rgb('d5cbb8')), (315, 0, -224), 90)
    # celik rulo ve torba yiginlari
    for i in range(7):
        for j in range(3):
            m.silindir((229 + j * 2.4, 1.0, -118 + i * 2.6), (231 + j * 2.4, 1.0, -118 + i * 2.6), 1.0, 1.0, 8, renk=rgb('9aa3aa'), alt=True)
    for i in range(12):
        m.kutu(244 + (i % 3) * 2.6, 0, -66 + (i // 3) * 3.0, 2.2, 1.3 + rng.random(), 2.4, 'ahsap', rgb('d6a65e'))
    # idare binasi, kapi, otopark
    m.ekle(M.idare_binasi(), (232, 0, 84), 180)
    m.ekle(M.giris_kapisi(5), (296, 0, 82), 90)
    ren = [M.KIRMIZI, M.BEYAZ, M.MAVI, rgb('4a4f55'), rgb('c9cdd0'), rgb('8b2f2a'), rgb('d8b45a')]
    for i, x in enumerate(np.arange(253.6, 298, 3.1)):
        for z in (38.7, 54.7):
            if rng.random() < 0.72:
                m.ekle(M.otomobil(ren[rng.integers(7)]), (x, 0, z), 180 if rng.random() < 0.5 else 0)
    for i in range(8):
        c = Ag()
        c.ekle(M.cekici([M.BEYAZ, M.SARI, M.KIRMIZI, M.MAVI][i % 4]))
        c.ekle(M.dorse_konteyner(M.BEYAZ if i % 2 else M.KONT_RENK[i]))
        m.ekle(c, (252 + i * 4.3, 0, 122), 180)
    M.konteyner_blok(m, 300, 22, 2, 5, 2, rng, 'z', azami=4)
    for (x, z) in ((246, -128), (246, 0), (330, 60), (300, 140)):
        projektor_koy(m, x, z)
    for z in np.arange(-110, 30, 30):
        lamba_koy(m, 241.5, z, 180)
    for i in range(16):
        a = M.agac(rng, i % 2)
        m.ekle(a, (209 + (i % 8) * 4.6, 0, 100 + (i // 8) * 6))
    return m


def gemi_dogu():
    m = Ag()
    m.ekle(M.dokme_gemi(rgb('3b4a44'), rgb('8f9690'), kapali=True, baca=rgb('d9d3c5')), (201.0, SU + 0.1, -76), 0)
    return m


def bolge_insaat():
    m = Ag()
    m.ekle(M.insaat_iskeleti(38, 20), (252, 0, -214), 90)
    m.ekle(M.kule_vinc(), (276, 0, -240), 200)
    for i in range(9):
        m.kutu(214 + (i % 3) * 5, 0, -246 + (i // 3) * 4.5, 4.0, 0.8 + rng.random(), 2.4, 'ahsap', rgb('c79a5e'))
    for i in range(4):
        m.ekle(M.kaya(rng, 3.4), (222 + i * 4, -0.4, -192), i * 70, boya=(1.0, 0.85, 0.6))
    m.kutu(284, 0, -190, 7, 2.8, 2.6, 'kont_yan', rgb('e8e2d2'), doseme=(7, 2.8))
    c = [(201, -262), (299, -262), (299, -178), (201, -178)]
    for a, b in zip(c, c[1:] + c[:1]):
        m.korkuluk([(a[0], 0, a[1]), (b[0], 0, b[1])], 1.8, M.SARI, 6, 0.14)
    # kucuk mavna
    m.kutu(262, SU - 0.6, -140, 26, 1.9, 7, 'metal', rgb('6d5140'), ust='guverte', ust_renk=rgb('9c7a5e'))
    m.kutu(254, SU + 1.3, -140, 5, 2.4, 4, 'pencere_tek', rgb('d8cdb8'))
    return m


def sehir():
    bati, guney, guney2 = Ag(), Ag(), Ag()
    # yarimadanin guneybatisi: ambarlar ve ofisler
    bati.ekle(M.depo(52, 34, 7.5, rgb('c9c4b8'), rgb('d6ccb9'), bol=2), (-82, 0, 14))
    bati.ekle(M.depo(46, 17, 7, rgb('bdb7ab'), rgb('d6ccb9'), 'sac_pasli'), (-82, 0, 48))
    bati.ekle(M.depo(46, 17, 7, rgb('d2cdc2'), rgb('d6ccb9')), (-82, 0, 72))
    bati.ekle(M.ofis(24, 4, 12, rgb('eee8db'), 'cam_serit'), (-128, 0, 4), 90)
    bati.ekle(M.ofis(18, 6, 13, rgb('e9e2d3')), (-130, 0, 34), 90)
    bati.ekle(M.ofis(26, 3, 13, rgb('f0e7d6'), 'ofis'), (-131, 0, 68), 90)
    for i in range(14):
        bati.ekle(M.otomobil([M.KIRMIZI, M.BEYAZ, M.MAVI, rgb('55595e')][i % 4]), (-57.5, 0, -6 + i * 3.4 + (8 if i > 6 else 0)), 90)
    bloklar = [(x0, x1, z0, z1) for (x0, x1) in ((-340, -262), (-262, -186), (-186, -112), (-112, -38), (-38, 36), (36, 112), (112, 190), (190, 266), (266, 342), (342, 420))
               for (z0, z1) in ((158, 214), (214, 270), (270, 326), (326, 392))]
    k = 0
    for (x0, x1, z0, z1) in bloklar:
        a0, a1, b0, b1 = x0 + 11, x1 - 11, z0 + 12, z1 - 9
        uzak = z0 >= 326 or x0 < -262 or x0 > 420
        x = a0 + 6
        park_mi = (k % 7) == 3
        while x < a1 - 4 and not park_mi:
            w = 11 + rng.random() * 7
            for zc, on in ((b0 + 7, 1), (b1 - 7, -1)):
                if rng.random() < (0.42 if uzak else 0.12):
                    continue
                kat = int(rng.integers(3, 8 if z0 < 270 else 6))
                g = guney if x0 < 30 else guney2
                g.ekle(M.konut_blok(w, kat, 11 + rng.random() * 3, int(rng.integers(100)), rng), (x, 0, zc), 0 if on > 0 else 180)
            x += w + 3.0 + rng.random() * 4
        n = 16 if park_mi else 6
        for _ in range(n if not uzak else n // 2):
            guney.ekle(M.agac(rng, int(rng.integers(2))), (a0 + rng.random() * (a1 - a0), 0, (b0 + b1) / 2 + (rng.random() - 0.5) * (b1 - b0 if park_mi else 8)), rng.random() * 360, 0.9 + rng.random() * 0.4)
        k += 1
    # yol boyu agac ve lambalar
    for x in np.arange(-200, 420, 13):
        if abs(x + 38) > 14:
            guney.ekle(M.agac(rng, 1), (x, 0, 147.4), rng.random() * 360, 0.85)
    for x in np.arange(-190, 420, 34):
        if abs(x + 38) > 14:
            lamba_koy(guney, x, 167.5, 90)
    for z in np.arange(16, 100, 28):
        lamba_koy(bati, -47.5, z, 0)
    for z in np.arange(-34, 96, 9):
        bati.ekle(M.agac(rng, 2), (-146, 0, z), 0, 0.8)
        if z > 24:
            bati.ekle(M.agac(rng, 0), (-51.0, 0, z), 0, 0.7)
    # bati tarafi: kumsal arkasi yesillik ve evler
    for i in range(70):
        x, z = -160 - rng.random() * 90, -20 + rng.random() * 150
        if yol.buffer(4).contains(Point(x, z)) or 98 < z < 126:
            continue
        bati.ekle(M.agac(rng, int(rng.integers(3))), (x, 0, z), rng.random() * 360, 0.9 + rng.random() * 0.5)
    for (x, z) in ((-172, 6), (-192, 30), (-174, 52), (-206, 74), (-176, 84), (-222, 44)):
        bati.ekle(M.konut_blok(12, 2, 10, int(rng.integers(5)) * 3, rng), (x, 0, z), 90 * int(rng.integers(2)))
    for i in range(40):
        x, z = 352 + rng.random() * 60, -230 + rng.random() * 370
        if yol.buffer(4).contains(Point(x, z)) or 98 < z < 126:
            continue
        guney.ekle(M.agac(rng, int(rng.integers(3))), (x, 0, z), rng.random() * 360, 0.9 + rng.random() * 0.5)
    return bati, guney, guney2


# ================================================================== URETIM
def pisir_ve_yaz():
    t0 = time.time()
    os.makedirs(MODEL, exist_ok=True)
    os.makedirs(DOKU, exist_ok=True)
    atlas.uret(os.path.join(DOKU, 'atlas.png'))
    zemin = zemin_agi()
    kiyi = kiyi_duvari()
    tep, tag = tepeler()
    b = {
        'bolge_dokme': bolge_dokme(), 'bolge_sivi': bolge_sivi(), 'bolge_konteyner': bolge_konteyner(),
        'bolge_demiryolu': demiryolu(), 'bolge_dogu': bolge_dogu(), 'bolge_insaat': bolge_insaat(),
        'gemi_genel': gemi_genel(), 'gemi_konteyner': gemi_konteyner(), 'gemi_dogu': gemi_dogu(),
        'dalgakiran': dalgakiran(), 'kiyi': kiyi, 'tepeler': tep, 'tepe_agaclari': tag,
    }
    b['sehir_bati'], b['sehir_guney'], b['sehir_guney2'] = sehir()
    su = Ag()
    su.dortgen((-900, SU, 700), (1100, SU, 700), (1100, SU, -900), (-900, SU, -900))
    print('ag uretimi %.1fs' % (time.time() - t0))
    for ad, m in b.items():
        m.gurultu(0.05, rng)
    golge_pisir(list(b.values()), None, [zemin, su], isin=40, mesafe=20)
    print('golge %.1fs' % (time.time() - t0))
    top = 0
    for ad, m in b.items():
        glb_yaz(os.path.join(MODEL, ad + '.glb'), [(ad, m, (0, 0, 0))])
        print('  %-18s %7d ucgen' % (ad, m.ucgen()))
        top += m.ucgen()
    glb_yaz(os.path.join(MODEL, 'zemin.glb'), [('zemin', zemin, (0, 0, 0))])
    print('  zemin %d ucgen, sabit toplam %d' % (zemin.ucgen(), top))

    # -- zemin golge haritasi
    x0, z0, boy, n = -330.0, -370.0, 720.0, 1024
    xs = x0 + (np.arange(n) + 0.5) * boy / n
    zs = z0 + (np.arange(n) + 0.5) * boy / n
    X, Z = np.meshgrid(xs, zs)
    P = np.column_stack([X.ravel(), np.full(X.size, 0.05), Z.ravel()])
    dz = [m.dizi() for m in b.values()]
    G = Golgeleyici([(d[0], d[4]) for d in dz])
    ao = G.hesapla(P, np.tile([0.0, 1, 0], (len(P), 1)), 40, 16.0).reshape(n, n)
    ao = ndimage.gaussian_filter(ao, 0.7)
    Image.fromarray((np.clip(ao, 0, 1) * 255).astype('u1'), 'L').save(os.path.join(DOKU, 'zemin_golge.png'))
    print('zemin golgesi %.1fs' % (time.time() - t0))

    # -- kiyi uzaklik haritasi (su kopugu ve sig su rengi)
    import shapely
    x0s, z0s, boys, ns = -500.0, -640.0, 1000.0, 1024
    xs = x0s + (np.arange(ns) + 0.5) * boys / ns
    zs = z0s + (np.arange(ns) + 0.5) * boys / ns
    X, Z = np.meshgrid(xs, zs)
    dogal_ek = unary_union([LineString(kiyi_bati).buffer(12), LineString(kiyi_dogu).buffer(12)])
    kaya_ek = unary_union([LineString([(-150, -268), (0, -268), (30, -291)]).buffer(6.5), LineString([(346, -286), (290, -318), (236, -346)]).buffer(9),
                           Point(30, -291).buffer(13), Point(236, -346).buffer(13), LineString([(-153, -262), (-153, -240)]).buffer(3)])
    icinde = shapely.contains_xy(unary_union([kara, dogal_ek, kaya_ek]), X, Z)
    d = ndimage.distance_transform_edt(~icinde) * boys / ns
    sig = shapely.contains_xy(unary_union([dogal_ek]).buffer(0.1), X, Z) | shapely.contains_xy(dogal_ek, X, Z)
    ds = ndimage.distance_transform_edt(~sig) * boys / ns
    R = np.clip(d / 32.0, 0, 1)
    Gk = np.clip(ds / 80.0, 0, 1)
    Image.fromarray(np.dstack([(R * 255).astype('u1'), (Gk * 255).astype('u1'), np.zeros_like(R, 'u1')]), 'RGB').save(os.path.join(DOKU, 'kiyi.png'))

    detay_dokusu()
    mini = mini_harita()
    json.dump({'mini': mini, 'lambalar': lambalar, 'projektorler': projektorler,
               'golge_alani': [-330.0, -370.0, 720.0], 'kiyi_alani': [x0s, z0s, boys]},
              open(os.path.join(KOK, 'assets/harita_uretim.json'), 'w'))
    print('bitti %.1fs' % (time.time() - t0))


def mini_harita():
    from PIL import ImageDraw
    n, x0, z0, boy = 512, -210.0, -400.0, 560.0
    im = Image.new('RGB', (n * 2, n * 2), (28, 74, 96))
    d = ImageDraw.Draw(im)

    def ciz(g, renk):
        for q in (g.geoms if hasattr(g, 'geoms') else [g]):
            if q.geom_type == 'Polygon' and not q.is_empty:
                d.polygon([((x - x0) / boy * n * 2, (z - z0) / boy * n * 2) for x, z in q.exterior.coords], fill=renk)
    ciz(kara.buffer(7), (46, 104, 122))
    ciz(kara, (72, 98, 82))
    ciz(kum, (196, 176, 132))
    ciz(liman, (112, 122, 130))
    ciz(yol, (84, 94, 104))
    ciz(apron, (150, 156, 158))
    s = H['silo']
    ciz(dik(s['x'] - 34, s['z'] - 11, s['x'] + 42, s['z'] + 11), (224, 218, 204))
    for q in (dik(12, 38, 204, 62), dik(12, 68, 204, 94), dik(-134, -250, -48, -204)):
        ciz(q, (150, 92, 74))
    ciz(insaat, (196, 162, 84))
    for l in ([(-150, -268), (0, -268), (30, -291)], [(346, -286), (290, -318), (236, -346)]):
        ciz(LineString(l).buffer(5), (150, 146, 138))
    im.resize((n, n), Image.LANCZOS).save(os.path.join(DOKU, 'mini.png'))
    return [x0, z0, boy]


def detay_dokusu():
    """Karolanan zemin ayrintisi. R beton dokum plakalari, G asfalt, B cim/toprak, A lekeler. Ayrica su dalga normali."""
    n = 512
    r2 = np.random.default_rng(5)
    g = lambda k, o: atlas._gurultu(r2, n, k, o)
    a, b, c = g(6, 4), g(48, 2), g(3, 4)
    beton = 0.5 + 0.35 * (a - 0.5) + 0.14 * (b - 0.5)
    for q in (0, 256):
        beton[q:q + 3] -= 0.22
        beton[:, q:q + 3] -= 0.22
    for i in range(2):
        for j in range(2):
            beton[i * 256:(i + 1) * 256, j * 256:(j + 1) * 256] += (r2.random() - 0.5) * 0.09
    ince = r2.random((n, n))
    asf = 0.5 + 0.16 * (ince - 0.5) + 0.30 * (a - 0.5)
    catlak = np.abs(g(5, 3) - 0.5)
    asf -= np.clip(0.006 - catlak, 0, 0.006) * 9
    asf[60:150, 300:420] -= 0.05
    asf[330:400, 80:260] += 0.045
    cim = 0.5 + 0.55 * (g(12, 4) - 0.5) + 0.2 * (ince - 0.5)
    leke = np.clip(0.5 + 1.3 * (c - 0.5), 0, 1)
    Image.fromarray((np.clip(np.dstack([beton, asf, cim, leke]), 0, 1) * 255).astype('u1'), 'RGBA').save(os.path.join(DOKU, 'zemin_detay.png'))
    # su: RG normal, B kopuk
    h = np.zeros((n, n))
    yy, xx = np.mgrid[0:n, 0:n] / n * 2 * np.pi
    for _ in range(46):
        k = r2.integers(-13, 14, 2)
        if (k == 0).all():
            continue
        f = np.hypot(*k)
        h += np.sin(k[0] * xx + k[1] * yy + r2.random() * 6.28) / f ** 1.15
    h /= h.std()
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 5
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 5
    kop = np.abs(g(10, 4) - 0.5) * 2
    kop = np.clip(1 - kop * 5.0, 0, 1)
    Image.fromarray((np.clip(np.dstack([0.5 + dx, 0.5 + dy, kop]), 0, 1) * 255).astype('u1'), 'RGB').save(os.path.join(DOKU, 'su_doku.png'))
    # yumusak daire (isik halesi, toz, duman)
    y, x = np.mgrid[0:128, 0:128] / 63.5 - 1
    d = np.clip(1 - np.hypot(x, y), 0, 1)
    al = d ** 1.7
    Image.fromarray((np.dstack([np.ones_like(al)] * 3 + [al]) * 255).astype('u1'), 'RGBA').save(os.path.join(DOKU, 'hale.png'))


def hareketli():
    """Oyunda ayri ayri hareket eden parcalar."""
    v = H['vinc']
    govde = M.rihtim_vinci(v['ray_x'][0], v['ray_x'][1], 15.0, v['bom_y'], 27.0, -38.0, 45.0, M.MAVI, bunker=True)
    araba = M.vinc_arabasi()
    kus, kya = M.kepce_ust(), M.kepce_yarim()
    golge_pisir([govde], 0.0, mesafe=16, taban=0.3)
    golge_pisir([araba], None, mesafe=6)
    golge_pisir([kus], None, mesafe=3)
    golge_pisir([kya], None, mesafe=4, taban=0.25)
    glb_yaz(os.path.join(MODEL, 'vinc.glb'), [('govde', govde, (0, 0, 0)), ('araba', araba, (0, 0, 0)), ('kepce_ust', kus, (0, 0, 0)), ('kepce_yarim', kya, (0, 0, 0))])
    renkler = {'gemi_dokme_a': (rgb('2e333d'), rgb('ad5a42'), M.KIRMIZI), 'gemi_dokme_b': (rgb('2f5876'), rgb('9a5442'), rgb('e0a83a')),
               'gemi_dokme_c': (rgb('8c2f2a'), rgb('7f8f82'), rgb('2f5d86'))}
    for ad, (r, g, b) in renkler.items():
        gemi = M.dokme_gemi(r, g, baca=b)
        kap = M.kapak_paneli(tuple(min(1, q * 1.08) for q in g))
        golge_pisir([gemi], None, mesafe=14, taban=0.15)
        golge_pisir([kap], None, mesafe=4, taban=0.3)
        glb_yaz(os.path.join(MODEL, ad + '.glb'), [('govde', gemi, (0, 0, 0)), ('kapak', kap, (0, 0, 0))])
    yk = M.yuk_yuzeyi(M.AMBAR_YG, M.AMBAR_YU, 8, 10, 1.3, 2)
    yk2 = M.yuk_yuzeyi(1.16, 4.7, 4, 12, 0.55, 3)
    yk3 = M.yuk_yuzeyi(1.55, 1.55, 5, 5, 0.75, 4)
    yk4 = M.yuk_yuzeyi(4.4, 4.4, 7, 7, 1.0, 5)
    glb_yaz(os.path.join(MODEL, 'yukler.glb'), [('ambar', yk, (0, 0, 0)), ('kamyon', yk2, (0, 0, 0)), ('kepce', yk3, (0, 0, 0)), ('bunker', yk4, (0, 0, 0))])
    for ad, r, u, b in (('romorkor_a', rgb('2b3036'), rgb('ece5d4'), M.KIRMIZI), ('romorkor_b', rgb('27405c'), rgb('ece5d4'), M.SARI)):
        q = M.romorkor(r, u, b)
        golge_pisir([q], None, mesafe=5)
        glb_yaz(os.path.join(MODEL, ad + '.glb'), [('govde', q, (0, 0, 0))])
    dugum = []
    for i, r in enumerate((M.KIRMIZI, M.BEYAZ, M.SARI, rgb('3f78a8'), M.TURUNCU, rgb('5d8a57'))):
        dugum.append(('cekici_%d' % i, golge_pisir([M.cekici(r)], 0.0, mesafe=4)[0], (0, 0, 0)))
    for i, r in enumerate((rgb('c9d2d6'), rgb('3f78a8'), rgb('b8503c'))):
        dugum.append(('dorse_%d' % i, golge_pisir([M.dorse_tahil(r)], 0.0, mesafe=4)[0], (0, 0, 0)))
    for i in range(5):
        dugum.append(('kdorse_%d' % i, golge_pisir([M.dorse_konteyner(M.KONT_RENK[(i * 4) % 14])], 0.0, mesafe=4)[0], (0, 0, 0)))
    for i, r in enumerate((M.KIRMIZI, M.BEYAZ, rgb('4d7fa9'), rgb('4a4f55'), rgb('d3b256'))):
        dugum.append(('oto_%d' % i, golge_pisir([M.otomobil(r)], 0.0, mesafe=3)[0], (0, 0, 0)))
    glb_yaz(os.path.join(MODEL, 'araclar.glb'), dugum)
    g, b = M.isci()
    g2, b2 = M.isci(rgb('c9e23a'), M.BEYAZ)
    golge_pisir([g], None, mesafe=1.2, taban=0.3)
    golge_pisir([g2], None, mesafe=1.2, taban=0.3)
    glb_yaz(os.path.join(MODEL, 'isci.glb'), [('govde_0', g, (0, 0, 0)), ('govde_1', g2, (0, 0, 0)), ('bacak', b, (0, 0, 0))])
    y, t = M.yelkenli(), M.tekne_kucuk()
    glb_yaz(os.path.join(MODEL, 'tekneler.glb'), [('yelkenli', golge_pisir([y], None, mesafe=3)[0], (0, 0, 0)), ('balikci', golge_pisir([t], None, mesafe=3)[0], (0, 0, 0))])
    bar = Ag()
    bar.cubuk((0, 0, 0), (3.9, 0, 0), 0.16, renk=(1, 1, 1), bolge='cizgili')
    bar.kutu(-0.2, -1.1, 0, 0.6, 1.4, 0.6, 'duz', M.SARI)
    glb_yaz(os.path.join(MODEL, 'bariyer.glb'), [('bariyer', bar, (0, 0, 0))])
    print('hareketli parcalar yazildi')


if __name__ == '__main__':
    if len(sys.argv) < 2 or sys.argv[1] == 'dunya':
        pisir_ve_yaz()
    if len(sys.argv) < 2 or sys.argv[1] == 'parca':
        hareketli()
