"""Bir limanin kusbakisi plani ve gemi yollarinin denetimi: karaya, birbirine yakinlik ve hizlar.

Kullanim: python3 araclar/deniz_plani.py LIMAN CIKTI.png"""
import json
import math
import sys

import numpy as np
from PIL import Image, ImageDraw
from shapely.affinity import affine_transform
from shapely.geometry import LineString, Point, Polygon, box
from shapely.ops import unary_union

ID, CIKTI = sys.argv[1:3]
H = json.load(open('data/harita.json', encoding='utf-8'))
try:
    L = json.load(open('data/liman_%s.json' % ID, encoding='utf-8'))
except FileNotFoundError:
    L = {}
YER, PLAN = L.get('yerlesim', {}), L.get('plan', {})
G = {**H['gemi_yollari'], **L.get('gemi_yollari', {})}
Y = {**H['yolcu'], **L.get('yolcu', {})}
D = json.load(open('data/denge.json', encoding='utf-8'))['gemi_sureleri']
D['ayrilma'] *= L.get('ayrilma_c', 1.0)


def tasi(g, ad):
    dx, dz, a = YER.get(ad, (0, 0, 0))
    c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
    return affine_transform(g, [c, s, -s, c, dx, dz])


def poz(k, p):
    """src/dunya/malzeme.gd, poz()"""
    i = 0
    while i < len(k) - 2 and p > k[i + 1][0]:
        i += 1
    t0, t1 = k[i][0], k[i + 1][0]
    u = (p - t0) / (t1 - t0)
    c = []
    for e in (1, 2, 3):
        a, b = k[i][e], k[i + 1][e]
        ma = (b - k[i - 1][e]) / (t1 - k[i - 1][0]) * (t1 - t0) if i > 0 else b - a
        mb = (k[i + 2][e] - a) / (k[i + 2][0] - t0) * (t1 - t0) if i < len(k) - 2 else b - a
        c.append((2 * u**3 - 3 * u**2 + 1) * a + (u**3 - 2 * u**2 + u) * ma + (-2 * u**3 + 3 * u**2) * b + (u**3 - u**2) * mb)
    return c


def govde(q, yari):
    a = math.radians(q[2])
    c, s = math.cos(a), math.sin(a)
    return Polygon([(q[0] + x * c + z * s, q[1] - x * s + z * c) for x, z in ((-yari[0], -yari[1]), (yari[0], -yari[1]), (yari[0], yari[1]), (-yari[0], yari[1]))])


kara = {ad: unary_union([box(*r) for r in b['kara']]) for ad, b in H['bloklar'].items() if ad[0] != '_'}
kara = {ad: tasi(g, ad) for ad, g in kara.items()}
kara['iskele'] = tasi(box(*H['yolcu']['iskele']), 'yolcu')
if PLAN:
    kara['dogal'] = unary_union([Polygon(q['cizgi']) for q in PLAN['karalar']])
    kara['dalgakiran'] = unary_union([LineString(q['cizgi']).buffer(q.get('en', 8) + 2) for q in PLAN['dalgakiran']])
    kara['ek'] = unary_union([box(*r) for r in PLAN.get('ek_liman', [])]) if PLAN.get('ek_liman') else Point(1e4, 1e4).buffer(1)
    kara['ada'] = unary_union([Point(x, z).buffer(r * 1.25) for x, z, r in PLAN.get('adalar', [])] or [Point(1e4, 1e4).buffer(1)])

    # karaya giden yollar; gemilerin altindan gectigi yuksek kisimlar engel sayilmaz
    for q in L.get('baglanti', []):
        l = LineString(q['yol'])
        s = [i * 4.0 for i in range(int(l.length / 4) + 1)]
        yk = [v for v in q.get('y', [[0, 0]])]
        alcak = [l.interpolate(v) for v in s if yk[-1][0] < v or v < yk[0][0] or np.interp(v, [a[0] for a in yk], [a[1] for a in yk]) < 24.5]
        kara['yol'] = unary_union([kara.get('yol', Point(1e4, 1e4)), *[p.buffer(q['en'] + 1) for p in alcak]])

DOK, KON, SIV, DEV, KRU = (8.4, 49), (10.5, 61), (10, 61), (13.6, 82.5), (14, 70)
BLOK = ['bati', 'dogu', 'guney', 'bati', 'derin', 'bati']
yol = [('giris', G['giris'], DOK, D['giris']), ('giris_k', G['giris_k'], KON, D['giris']), ('giris_d', G['giris_d'], DEV, D['giris'] * 1.4), ('giris_s', G['giris_s'], SIV, D['giris']),
       ('terk', G['terk'], DOK, D['ayrilma']), ('terk_k', G['terk_k'], KON, D['ayrilma']), ('terk_d', G['terk_d'], DEV, D['ayrilma']), ('terk_s', G['terk_s'], SIV, D['ayrilma']),
       ('yolcu_giris', Y['giris'], KRU, 70), ('yolcu_ayrilma', Y['ayrilma'], KRU, 70)]
TUR = [DOK, DOK, KON, SIV, DEV, DOK]
C = [1, 1, 1.8, 1.45, 1.7, 1]
for i in range(6):
    yol.append(('yanasma%d' % i, G['yanasma'][i], TUR[i], 48 * C[i] * L.get('manevra_c', [1] * 6)[i]))
    yol.append(('ayrilma%d' % i, G['ayrilma'][i], TUR[i], D['ayrilma']))
    r = H['rihtimlar'][i]
    p = tasi(Point(r['x'], r['z']), BLOK[i])
    a = r['yaw'] + YER.get(BLOK[i], (0, 0, 0))[2]
    for q in (G['yanasma'][i][-1], G['ayrilma'][i][0]):
        f = math.hypot(q[1] - p.x, q[2] - p.y) + abs((q[3] - a + 180) % 360 - 180)
        if f > 0.2:
            print('UC YANLIS rihtim', i, q, 'olmali', round(p.x, 1), round(p.y, 1), a)
tarama = {}
for ad, k, y, sn in yol:
    n = 80
    q = [poz(k, i / n) for i in range(n + 1)]
    g = [govde(v, y) for v in q]
    tarama[ad] = g
    m = min((min(u.distance(z) for u in g), b) for b, z in kara.items())
    hz = [math.hypot(b[0] - a[0], b[1] - a[1]) / sn * n for a, b in zip(q, q[1:])]
    dn = [abs(b[2] - a[2]) / sn * n for a, b in zip(q, q[1:])]
    print('%-14s karaya %6.1f (%s)  en cok %4.1f m/sn  %4.2f derece/sn' % (ad, m[0], m[1], max(hz), max(dn)))
dem = {a: govde(poz(G[a], 1), y) for a, y in (('giris', DOK), ('giris_k', KON), ('giris_d', DEV), ('giris_s', SIV))}
bag = {'rihtim%d' % i: govde(G['yanasma'][i][-1][1:], TUR[i]) for i in range(6)}
bag['yolcu'] = govde(Y['rihtim'] if not YER else Y['giris'][-1][1:], KRU)
es = {'giris': 'giris', 'terk': 'giris', 'giris_k': 'giris_k', 'terk_k': 'giris_k', 'giris_d': 'giris_d', 'terk_d': 'giris_d', 'giris_s': 'giris_s', 'terk_s': 'giris_s', 'yanasma0': 'giris', 'yanasma1': 'giris', 'yanasma5': 'giris', 'yanasma2': 'giris_k', 'yanasma4': 'giris_d', 'yanasma3': 'giris_s'}
for ad, g in tarama.items():
    for b, z in {**dem, **bag}.items():
        if es.get(ad) == b or b[-1] == ad[-1] and b[:3] == 'rih' or b == 'yolcu' and 'yolcu' in ad:
            continue
        m = min(u.distance(z) for u in g)
        if m < 16:
            print('  YAKIN %s - duran %s: %.1f m' % (ad, b, m))
W, x0, z0, o = 1500, -900, -1130, 1.0
im = Image.new('RGB', (int(2100 * o), int(1300 * o)), (40, 90, 120))
d = ImageDraw.Draw(im)
f = lambda p: ((p[0] - x0) * o, (p[1] - z0) * o)
for ad, z in kara.items():
    for g in [q for q in getattr(z, 'geoms', [z]) if q.geom_type == 'Polygon']:
        d.polygon([f(p) for p in g.exterior.coords], fill=(120, 140, 90) if ad == 'dogal' else (170, 165, 155) if ad != 'dalgakiran' else (110, 100, 90), outline=(0, 0, 0))
renk = [(255, 220, 80), (255, 120, 80), (120, 255, 160), (255, 150, 255), (120, 220, 255), (255, 255, 255)]
for i, (ad, k, y, sn) in enumerate(yol):
    r = renk[int(ad[-1]) if ad[-1].isdigit() else {'giris': 0, 'terk': 0, 'giris_k': 2, 'terk_k': 2, 'giris_d': 4, 'terk_d': 4, 'giris_s': 3, 'terk_s': 3}.get(ad, 5)]
    d.line([f(poz(k, j / 80)) for j in range(81)], fill=r, width=2 if 'ayr' in ad or 'terk' in ad else 4)
for g in {**dem, **bag}.values():
    d.polygon([f(p) for p in g.exterior.coords], outline=(255, 255, 255), fill=(150, 40, 40))
for i, b in enumerate(L.get('romorkor_bekleme', H['romorkor_bekleme']) + L.get('romorkor_hazir', H['romorkor_hazir']) + [L.get('romorkor_refakat', H['romorkor_refakat']), L.get('romorkor_sivi', H['romorkor_sivi'])['bekleme']]):
    x, y_ = f(b)
    d.ellipse([x - 6, y_ - 6, x + 6, y_ + 6], fill=(255, 60, 60) if i < 2 else (250, 250, 60))
im.save(CIKTI)
