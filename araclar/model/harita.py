"""Dunyayi kurar: zemin, su maskesi, sabit bolgeler ve hareketli parca modelleri.

Kullanim: python3 harita.py            (hepsi)
          LIMAN=mercan python3 harita.py dunya    (indirilen liman; limanlar/mercan altina yazar)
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
from shapely.affinity import affine_transform
from shapely.ops import unary_union

import atlas
import ayrinti
import modeller as M
from kit import Ag, glb_yaz, golge_pisir, rgb as _rgb, v3, Golgeleyici
from temalar import TEMA

KOK = os.path.abspath(os.path.join(os.path.dirname(__file__), '../..'))
LIMAN = os.environ.get('LIMAN', 'ana')
T = TEMA[LIMAN]
CIKTI = os.path.join(KOK, 'assets') if LIMAN == 'ana' else os.path.join(KOK, 'limanlar', LIMAN)
MODEL = os.path.join(CIKTI, 'modeller')
DOKU = os.path.join(CIKTI, 'dokular')
H = json.load(open(os.path.join(KOK, 'data/harita.json'), encoding='utf-8'))
_y = os.path.join(KOK, 'data/liman_%s.json' % LIMAN)
L_TANIM = json.load(open(_y, encoding='utf-8')) if os.path.exists(_y) else {}
YER = L_TANIM.get('yerlesim')        # blok -> [dx, dz, derece]; ana limanda yok
PLAN = L_TANIM.get('plan', {})                         # bu limanin kiyilari, dalgakiranlari (data/liman_*.json)
SU = H['su_y']
K1, K2 = H['rihtim_kenar']          # bati ve dogu rihtiminin deniz kenari (x)
rng = np.random.default_rng(42)
lambalar, projektorler = {}, {}     # bolge kimligi -> yerler
AKTIF = ['dokme']


def rgb(h):
    return _rgb(T['renk'].get(h, h))


ayrinti.rgb = rgb   # ayrintilar da limanin renklerini kullanir


def agac(r, tip=0):
    """Limanin iklimine uygun agac."""
    if T['agac'] == 'palmiye' and (tip == 2 or r.random() < 0.7):
        return M.palmiye(r)
    if T['agac'] == 'cam':
        return M.karli_cam(r, r.random() < 0.6)
    return M.agac(r, tip)


BOLGELER = {b['id']: b for b in H['bolgeler'] if 'alan' in b}


def bolge(ad):
    """Bundan sonraki lamba ve projektorler bu bolgeye yazilir."""
    AKTIF[0] = ad


def dik(x0, z0, x1, z1):
    return box(min(x0, x1), min(z0, z1), max(x0, x1), max(z0, z1))


# -- terminal bloklari: modeller ana limanin koordinatlariyla kurulur, sonra blok blok yerine tasinir
BLOK_BOLGE = {'dokme': 'bati', 'ihracat': 'bati', 'kuzey': 'bati', 'sivi': 'bati', 'rihtim2': 'dogu', 'derin_su': 'derin', 'yolcu': 'yolcu', 'konteyner': 'guney', 'demiryolu': 'guney'}
TASINAN = ('bati', 'dogu', 'derin', 'yolcu')


def blok(x, z):
    """Ana limandaki noktanin ait oldugu blok."""
    for ad, b in H['bloklar'].items():
        if ad[0] != '_' and any(q[0] <= x <= q[2] and q[1] <= z <= q[3] for q in b['yer']):
            return ad
    return 'guney'


def tasi(g, ad):
    """Plandaki sekli blogun bu limandaki yerine tasir."""
    if not YER or ad not in YER:
        return g
    dx, dz, a = YER[ad]
    c, sn = round(math.cos(math.radians(a)), 6), round(math.sin(math.radians(a)), 6)
    return affine_transform(g, [c, sn, -sn, c, dx, dz])


def tasi_n(x, z, ad=None):
    p = tasi(Point(x, z), ad or blok(x, z))
    return p.x, p.y


def tasi_ag(m, ad):
    if not YER or ad not in YER:
        return m
    dx, dz, a = YER[ad]
    return Ag().ekle(m, (dx, 0, dz), a)


def kara_blok(ad):
    return unary_union([dik(*q) for q in H['bloklar'][ad]['kara']])


# ================================================================== ZEMIN
liman = unary_union([
    dik(-150, -265, K1, 145), dik(-150, 0, 330, 145), dik(K2, -130, 330, 145),
    dik(196, -265, 300, -175), dik(300, -265, 330, 145), dik(-32, -318, K1, -260),
])
kiyi_bati = [(-150, -40), (-176, -44), (-206, -58), (-232, -86), (-250, -124), (-272, -166), (-312, -206), (-372, -240),
             (-450, -262), (-560, -300), (-900, -330)]
kiyi_dogu = [(330, -265), (348, -282), (392, -300), (452, -312), (520, -345), (600, -390), (700, -400), (1100, -430)]
kara_bati = Polygon([(-150, 145)] + kiyi_bati + [(-900, 700), (-150, 700)])
kara_dogu = Polygon([(330, 145)] + kiyi_dogu + [(1100, 700), (330, 700)])
kara = unary_union([liman, kara_bati, kara_dogu, dik(-900, 140, 1100, 700)]).buffer(0.01).buffer(-0.01)

dogal = LineString(kiyi_bati).buffer(26, cap_style=2).union(LineString(kiyi_dogu).buffer(24, cap_style=2))
kum = dogal.intersection(kara).difference(liman)

TUNEL_Z = 224.0                    # guney sirtinin istinat duvari; kamyonlar tunellerden girip cikar
TUNEL = [(-112, 5.4), (-38, 7.2), (112, 5.0), (190, 5.0), (342, 6.6)]      # (x, yari en)
yol_ana = [LineString([(-38, 276), (-38, -152)]), LineString([(-900, 158), (1100, 158)]), LineString([(342, 276), (342, -240)])]
genis = {0: 15, 1: 15, 2: 12}
yollar = [l.buffer(genis[i] / 2, cap_style=2) for i, l in enumerate(yol_ana)]
kp = H['kamyon_yolu']['noktalar']
dongu = LineString(kp[1:9]).buffer(4.6, join_style=1)


def yumusak(nk, tur=2):
    """Kirik cizgiyi kose keserek kivrimli yapar."""
    p = [np.array(q, float) for q in nk]
    for _ in range(tur):
        y = [p[0]]
        for u, v in zip(p, p[1:]):
            y += [u * 0.75 + v * 0.25, u * 0.25 + v * 0.75]
        p = y + [p[-1]]
    return LineString(p)


# arka cadde kivrilir, sokaklar egri keser; tunele giden kamyon yollari duzdur
arka_cadde = yumusak([(-560, 205), (-500, 199), (-440, 210), (-372, 203), (-300, 212), (-232, 201), (-168, 207), (-112, 205), (-60, 199), (0, 209), (60, 206),
                      (112, 202), (158, 209), (214, 200), (268, 208), (342, 203), (404, 196), (470, 209), (540, 201), (612, 211), (680, 205)])
sokaklar = [LineString(q) for q in ([(-560, 158), (-552, 205)], [(-484, 158), (-462, 206)], [(-398, 158), (-414, 206)], [(-322, 158), (-306, 211)], [(-250, 158), (-226, 202)],
                                    [(-178, 158), (-186, 204)], [(24, 158), (34, 208)], [(72, 158), (66, 206)], [(252, 158), (238, 203)], [(292, 158), (300, 206)],
                                    [(398, 158), (412, 198)], [(486, 158), (474, 208)], [(560, 158), (576, 205)], [(640, 158), (632, 209)])]
sehir_yol = [arka_cadde.buffer(4.2, cap_style=2)] + [q.buffer(3.6, cap_style=2) for q in sokaklar]
for x in (-112, 112, 190):
    sehir_yol.append(LineString([(x, 158), (x, 276)]).buffer(4.5, cap_style=2))
# yamaca cikan rampa: istinat duvari boyunca yukselir
RAMPA = (128.0, 178.0, 219.6)            # x0, x1, z
sehir_yol.append(LineString([(121, 204), (124, 214), (RAMPA[0] + 1, RAMPA[2])]).buffer(2.9, cap_style=2, join_style=1))
YAMAC_YOLU = yumusak([(175, 229), (150, 231), (112, 236), (60, 238), (10, 244), (-40, 247), (-92, 244), (-134, 250), (-158, 262), (-128, 274), (-70, 272), (-20, 268),
                      (36, 272), (92, 266), (150, 262), (206, 254), (262, 250), (306, 258), (318, 274), (280, 286), (226, 284), (170, 290), (110, 296), (50, 298)])
sehir_yol += [LineString([(-112, 158), (-112, -30)]).buffer(4, cap_style=2), LineString([(-38, -14), (-150, -14)]).buffer(4, cap_style=2)]
rihtim_yolu = [dik(-28, 27, 337, 34.5), dik(206, 64, 337, 71), dik(232, -122, 240, 30), dik(246, -122, 254, 30), dik(232, -122, 254, -114)]
KT = H['konteyner']
_ty = KT['tir_yolu']['noktalar']
tir_serit = LineString(_ty[1:5]).buffer(4.4, join_style=1).union(dik(_ty[0][0] - 4.5, 86, _ty[0][0] + 4.5, 100.6)).union(dik(_ty[5][0] - 4.5, 93.5, _ty[5][0] + 4.5, 100.6))
rihtim_yolu.append(tir_serit)
# tir yolunun saha disinda kalan parcasi: terminal kurulunca eklenir
tir_ek = unary_union([dik(x - 4.5, 100.4, x + 4.5, 151.2) for x in (_ty[0][0], _ty[5][0])])
_kp3 = H['kamyon_yolu_3']['noktalar']
tanker_yolu = LineString(_kp3[1:7]).buffer(4.2, join_style=1).union(LineString([(-112, -44), (-112, -10)]).buffer(6.4, cap_style=2)).difference(dik(-108, -26, -72, -20)).union(dik(-90, -106, -62, -98))
rihtim_yolu.append(tanker_yolu)
_yh = H['yolcu']['otobus']['noktalar']
yolcu_yolu = LineString([(345, -238), *[q for q in _yh if q[1] < -230], (339, -238)]).buffer(4.2, join_style=1)
rihtim_yolu.append(yolcu_yolu)
# demiryolunu kesen yollar: cakil bunlarin ustunu ortmez
gecitler = unary_union([dik(-45.5, 100, -30.5, 123), dik(-116.4, 100, -107.6, 123)])
yol = unary_union(yollar + [dongu] + sehir_yol + rihtim_yolu + [gecitler]).intersection(kara)

apron = unary_union([dik(-24, -316, K1, 0), dik(-24, 0, 226, 26), dik(K2, -130, 226, 0), dik(-150, -262, -140, -40),
                     dik(-24, -262, -150, -252), dik(-128, -186, -40, -166), dik(350, -290, 392, -237)])
cakil = unary_union([dik(-32, 101, 330, 122), dik(-900, 103, -44, 121).intersection(dik(-900, 103, -150, 121)), dik(-150, 103, -44, 121)]).difference(gecitler)
ray_kenari = unary_union([dik(-26, 96.5, 108, 101), dik(-330, 99.6, -122, 103.2)])
saha = unary_union([dik(8, 36, 197, 82), dik(-136, -250, -30, -198), dik(-140, -126, -62, -46), dik(246, 76, 326, 140), dik(200, -261, 296, -179)])
kaldirim = unary_union([yollar[1].buffer(3.5), *[s.buffer(2.2) for s in sehir_yol[:-2]]]).intersection(kara)
park = dik(250, 34.5, 300, 62)
MEYDAN = Polygon([(-20, 169), (17, 169), (24, 199), (6, 201), (-22, 194)])

# yol kiyisinda bahceli iki ev (sehir yerlestiricisinden bagimsiz)
BAHCE = [dik(199, 170.5, 219.5, 192), dik(222, 170.5, 241, 192)]
BAHCE_YOL = unary_union([dik(208.2, 164.5, 210.2, 176), dik(230.4, 164.5, 232.4, 176), dik(214.4, 165, 218.2, 181), dik(236.2, 165, 240, 181)])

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
cizgi(beyaz, (243, -108), (243, 20), 0.18)
for x in (232.6, 239.4, 246.6, 253.4):
    cizgi(beyaz, (x, -110), (x, 24), 0.18)
kesik(beyaz, (-122, -138), (-52, -138), dolu=2)
for z in (-157.0, -163.0):
    cizgi(sari, (-122, z), (-52, z), 0.25)
# genisletilmis rihtimda is makinesi seridi
RS = dik(-20.5, -304, -12.5, -6)
RS2 = dik(216, -122, 224, -6)
for r in (RS, RS2):
    x0, z0, x1, z1 = r.bounds
    kesik(beyaz, ((x0 + x1) / 2, z0 + 3), ((x0 + x1) / 2, z1 - 3), 0.2, dolu=2.5, bos=3.5)
    for x in (x0 + 0.3, x1 - 0.3):
        cizgi(sari, (x, z0), (x, z1), 0.22)
# vinc raylari
raylar = []
for x in (K1 - 4, K1 - 20):
    raylar.append(LineString([(x, -314), (x, -4)]).buffer(0.32, cap_style=2))
for z in (4, 22):
    raylar.append(LineString([(4, z), (206, z)]).buffer(0.32, cap_style=2))
for x in (K2 + 4, K2 + 14.4):
    raylar.append(LineString([(x, -126), (x, -4)]).buffer(0.28, cap_style=2))
# rihtim kenari
cizgi(sari, (K1 - 1.0, -316), (K1 - 1.0, 1), 0.45)
cizgi(sari, (K1 - 1.0, 1.0), (K2 + 1, 1.0), 0.45)
cizgi(sari, (K2 + 1, 1), (K2 + 1, -129), 0.45)
for z in np.arange(-310, -10, 12):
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
BX = [KT['bolme']['x0'] + i * KT['bolme']['ara'] for i in range(KT['bolme']['adet'])]
for z in (36.6, 81.4):
    cizgi(sari, (9, z), (196, z), 0.25)
for x in BX:
    for z in (KT['sira_z'][0] - 3.4, KT['sira_z'][2] + 3.4):
        cizgi(beyaz, (x - 6.1, z), (x - 4.6, z), 0.2)
        cizgi(beyaz, (x + 4.6, z), (x + 6.1, z), 0.2)
kesik(beyaz, (18, 89.8), (186, 89.8), 0.2, dolu=2.5, bos=3.5)
kesik(beyaz, (8, 12), (196, 12), 0.2, dolu=2.5, bos=3.5)
for x in np.arange(252, 299, 3.1):
    for z in (36, 52):
        cizgi(beyaz, (x, z), (x, z + 5.4), 0.16)
sari_u, beyaz_u, ray_u = (unary_union(q).intersection(kara) for q in (sari, beyaz, raylar))

TIP = {'cim': 0.0, 'kum': 0.2, 'beton': 0.4, 'asfalt': 0.6, 'cizgi': 0.8, 'cakil': 1.0}
katman = [  # alttan uste
    (kara, 'cim', rgb('8f9a58')),
    (kum, 'kum', rgb('e3c795')),
    (liman, 'asfalt', rgb('aca291')),
    (kaldirim, 'beton', rgb('a9a498')),
    (saha.intersection(kara), 'asfalt', rgb('a1998b')),
    (park, 'asfalt', rgb('8f8a82')),
    (apron.intersection(kara), 'beton', rgb('b9b2a4')),
    (unary_union([RS, RS2]), 'asfalt', rgb('a39a8b')),
    (yol, 'asfalt', rgb('86817a')),
    (MEYDAN, 'beton', rgb('cbbda5')),
    (unary_union(BAHCE).difference(BAHCE_YOL), 'cim', rgb('7f9c4e')),
    (BAHCE_YOL, 'beton', rgb('b7b0a2')),
    (cakil.intersection(kara), 'cakil', rgb('a3978a')),
    (ray_kenari.intersection(dik(-900, 100.9, 330, 123)), 'beton', rgb('b9b0a0')),
    (ray_u, 'cizgi', rgb('6b6660')),
    (sari_u, 'cizgi', rgb('e0a92c')),
    (beyaz_u, 'cizgi', rgb('e9e4d8')),
]

# ana limanin sekilleri kurulum icin kalir; _d ekliler bu limanin gercek haritasidir
kara_d, liman_d, kum_d = kara, liman, kum
KIYILAR = [kiyi_bati, kiyi_dogu]
dunya = lambda g: g
if YER:
    KIYILAR = PLAN['kiyilar']
    dogal_kara = unary_union([Polygon(q['cizgi']) for q in PLAN['karalar']])
    liman_d = unary_union([kara_blok('guney'), *[tasi(kara_blok(b), b) for b in TASINAN], *[dik(*q) for q in PLAN['ek_liman']]]).buffer(0.01).buffer(-0.01)
    kara_d = unary_union([liman_d, dogal_kara]).buffer(0.02).buffer(-0.02)
    kum_d = unary_union([LineString(q).buffer(25, cap_style=2) for q in KIYILAR]).intersection(kara_d).difference(liman_d)
    guney_k = unary_union([kara_blok('guney'), dogal_kara.intersection(dik(-900, 0, 1100, 700))]).difference(dik(329, -10, 355, 37))

    def dunya(g):
        """Ana limanda cizilmis zemin parcasini bloklariyla birlikte tasir."""
        l = [g.intersection(guney_k)]
        for b in TASINAN:
            l.append(tasi(g.intersection(kara_blok(b)), b))
        return unary_union(l)
    yol = unary_union([yol, dik(308, 70, 342, 81)])
    katman = [(kara_d, 'cim', katman[0][2]), (kum_d, 'kum', katman[1][2]), (liman_d, 'asfalt', katman[2][2])] + \
        [(dunya(yol if i == 5 else g), t, r) for i, (g, t, r) in enumerate(katman[3:])]


def zemin_agi(parcalar):
    """(cokgen, tur, renk) listesinden yatay ag."""
    p, c, f, k = [], [], [], 0
    for q, tip, renk in parcalar:
        if q.is_empty:
            continue
        for w in (q.geoms if hasattr(q, 'geoms') else [q]):
            if w.geom_type != 'Polygon' or w.area < 0.01:
                continue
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


def katmanla(liste):
    """Alttan uste katmanlari ust uste binmeyecek sekilde keser."""
    ust, son = None, []
    for g, tip, renk in reversed(liste):
        son.append((g if ust is None else g.difference(ust), tip, renk))
        ust = g if ust is None else ust.union(g)
    return son


def alan(ad):
    return unary_union([dik(*q) for q in BOLGELER[ad]['alan']]).intersection(kara)


def bos_zemin(ad):
    """Kilitli arsa: toprak, ot obekleri, tekerlek izi ve sari olcu cizgileri."""
    r2 = np.random.default_rng(len(ad) * 7 + 3)
    A = alan(ad)
    ic = A.buffer(-1.2)
    x0, z0, x1, z1 = ic.bounds
    if ad == 'demiryolu':
        x0 = -330.0

    def obek(n, r):
        l = []
        for _ in range(n):
            cx, cz = x0 + r2.random() * (x1 - x0), z0 + r2.random() * (z1 - z0)
            for _ in range(4):
                l.append(Point(cx + (r2.random() - .5) * r * 1.8, cz + (r2.random() - .5) * r * 1.4).buffer(r * (0.35 + r2.random() * 0.5), 5))
        return unary_union(l).simplify(0.25).intersection(ic)
    m2 = (x1 - x0) * (z1 - z0)
    kat = [(A, 'kum', rgb('b3925c')), (obek(int(m2 / 900) + 3, 7.0), 'kum', rgb('c4a670')), (obek(int(m2 / 1500) + 2, 5.0), 'kum', rgb('9d7f50')),
           (unary_union([obek(int(m2 / 700) + 3, 4.2), A.difference(A.buffer(-2.2))]), 'cim', rgb('8f9558'))]
    if ad == 'demiryolu':
        kat[0] = (A, 'cim', rgb('8f9a58'))
        kat[1] = (obek(26, 6.0), 'kum', rgb('b89c68'))
        kat[2] = (LineString([(-900, 111.5), (330, 111.5)]).buffer(2.4).intersection(A), 'kum', rgb('a98c5c'))
        kat.append((gecitler.intersection(A), 'asfalt', rgb('86817a')))
    else:
        l = []
        for x in np.arange(x0 + 5, x1, 12.0):
            cizgi(l, (x, z0 + 3), (x, z1 - 3), 0.32)
        for z in np.arange(z0 + 5, z1, 12.0):
            cizgi(l, (x0 + 3, z), (x1 - 3, z), 0.32)
        kat.append((unary_union(l).intersection(ic), 'cizgi', rgb('e2ae35')))
        iz = [LineString([(x0, z0 + (z1 - z0) * f), (x0 + (x1 - x0) * 0.35, z0 + (z1 - z0) * (f + 0.12)), (x1, z0 + (z1 - z0) * (f - 0.08))]) for f in (0.55,)]
        kat.insert(3, (unary_union([q.parallel_offset(d, 'left').buffer(0.55) for q in iz for d in (1.3, -1.3)]).intersection(ic), 'kum', rgb('8c7047')))
    return zemin_agi(katmanla(kat))


def kiyi_duvari():
    """Rihtim duvarlari ve kumsal egimi."""
    m = Ag()
    km = Ag()
    dogal_hat = unary_union([LineString(q) for q in KIYILAR]).buffer(1.2)
    kenar = [c for g in (kara_d.geoms if hasattr(kara_d, 'geoms') else [kara_d]) for h in (g.exterior, *g.interiors) for c in zip(h.coords[:-1], h.coords[1:])]
    for (x0, z0), (x1, z1) in kenar:
        L = math.hypot(x1 - x0, z1 - z0)
        if L < 0.02 or min(z0, z1) > 600 or max(z0, z1) < -890 or max(abs(x0), abs(x1)) > 895 and x0 == x1:
            continue
        mid = Point((x0 + x1) / 2, (z0 + z1) / 2)
        d = ((x1 - x0) / L, (z1 - z0) / L)
        nx, nz = d[1], -d[0]
        if kara_d.contains(Point(mid.x + nx * 0.5, mid.y + nz * 0.5)):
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
    for hat in KIYILAR:
        pts = np.array(hat, float)
        nr = []
        for i in range(len(pts)):
            t = pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]
            t /= np.linalg.norm(t)
            q = np.array([t[1], -t[0]])
            if kara_d.contains(Point(*(pts[i] + q * 3))):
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
    if YER and z <= 190:
        return dogal_yuk(x, z)
    if z > 190:
        return guney_tepe(x, z)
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
    h = max(44, T['tepe'] * 0.62) * (1 - math.exp(-d / 46.0)) * k
    h *= 0.72 + 0.35 * math.sin(x * 0.021 + 1.3) * math.cos(z * 0.027) + 0.22 * math.sin(x * 0.053 + z * 0.041)
    return max(0.0, h)


def dogal_yuk(x, z):
    """Tasinmis limanlarda dogal karalarin tepeleri: kiyidan ve duz alanlardan uzaklastikca yukselir."""
    p = Point(x, z)
    for q in KARALAR:
        if not q['g'].contains(p):
            continue
        d = min(q['hat'].distance(p) - 16, DUZ.distance(p) - 26, KORIDOR.distance(p) - 14, (95 - z) * 1.2 if q.get('guney', True) else 999)
        if d <= 0:
            return 0.0
        h = q['h'] * (1 - math.exp(-d / q.get('boy', 60.0)))
        g = 0.78 + 0.30 * math.sin(x * 0.021 + 1.3) * math.cos(z * 0.027) + 0.18 * math.sin(x * 0.053 + z * 0.041)
        if T['kar']:
            g += 0.32 * abs(math.sin(x * 0.0185 + 0.9 + z * 0.011)) - 0.12 + 0.12 * abs(math.sin(x * 0.055 + z * 0.03))
        return max(0.0, h * g)
    return 0.0


KORIDOR = Point(9e3, 9e3)        # karaya baglanan yollar
if YER:
    KARALAR = [{**q, 'g': Polygon(q['cizgi']), 'hat': unary_union([LineString(k) for k in KIYILAR])} for q in PLAN['karalar']]
    DUZ = unary_union([liman_d, dik(-250, 0, 420, 300)])
    KORIDOR = unary_union([LineString(q['yol']) for q in L_TANIM.get('baglanti', [])] or [Point(9e3, 9e3)])


def guney_tepe(x, z):
    """Sehrin arkasini kapatan sirt; istinat duvarinin ustunden baslar."""
    if z < TUNEL_Z:
        return 0.0
    u = np.clip((z - TUNEL_Z) / (210.0 if T['tepe'] < 100 else 300.0), 0, 1)
    u = u * u * (3 - 2 * u)
    g = 0.74 + 0.20 * math.sin(x * 0.0132 + 0.7) + 0.13 * math.sin(x * 0.031 + z * 0.017) + 0.09 * math.sin(x * 0.067 - z * 0.05)
    if T['kar']:                    # sivri doruklar
        g += 0.30 * abs(math.sin(x * 0.0185 + 0.9 + z * 0.004)) - 0.10 + 0.10 * abs(math.sin(x * 0.055 + z * 0.03))
    return 6.6 + 3.0 * min(1.0, (z - TUNEL_Z) / 30.0) + T['tepe'] * u * g


def istinat():
    """Sirtin onundeki beton duvar ve kamyon tunelleri."""
    m = Ag()
    c, koyu = rgb('b7b0a3'), _rgb('1c1f22')
    kenar = [-900.0]
    for x, y in TUNEL:
        kenar += [x - y, x + y]
    kenar.append(1100.0)
    for a, b in zip(kenar[::2], kenar[1::2]):
        m.dortgen((b, 0, TUNEL_Z), (a, 0, TUNEL_Z), (a, 6.7, TUNEL_Z), (b, 6.7, TUNEL_Z), 'beton', c, max(1, int((b - a) / 9)), 1)
    m.kutu(100, 6.5, TUNEL_Z + 0.2, 2000, 0.7, 1.2, 'beton', rgb('cfc8b8'))
    for x, y in TUNEL:
        m.dortgen((x + y, 5.6, TUNEL_Z), (x - y, 5.6, TUNEL_Z), (x - y, 6.7, TUNEL_Z), (x + y, 6.7, TUNEL_Z), 'beton', c)
        m.kutu(x, 5.5, TUNEL_Z - 0.5, 2 * y + 2.6, 1.9, 1.0, 'beton', rgb('d9d2c2'))
        m.kutu(x, 5.7, TUNEL_Z - 1.05, 2 * y, 0.7, 0.12, 'tehlike')
        for s in (-1, 1):
            m.kutu(x + s * (y + 0.6), 0, TUNEL_Z - 0.5, 1.3, 5.5, 1.0, 'beton', rgb('d9d2c2'))
        z1 = TUNEL_Z + 52
        m.dortgen((x - y, 0, TUNEL_Z), (x - y, 0, z1), (x - y, 5.6, z1), (x - y, 5.6, TUNEL_Z), 'duz', koyu)
        m.dortgen((x + y, 0, z1), (x + y, 0, TUNEL_Z), (x + y, 5.6, TUNEL_Z), (x + y, 5.6, z1), 'duz', koyu)
        m.dortgen((x + y, 0, z1), (x - y, 0, z1), (x - y, 5.6, z1), (x + y, 5.6, z1), 'duz', koyu)
        m.dortgen((x - y, 5.6, TUNEL_Z), (x - y, 5.6, z1), (x + y, 5.6, z1), (x + y, 5.6, TUNEL_Z), 'duz', koyu)
    return m


def rampa():
    m = Ag()
    x0, x1, z = RAMPA
    y1, e, c = 7.6, 2.7, rgb('b7b0a3')
    n = 6
    for i in range(n):
        a, b = x0 + (x1 - x0) * i / n, x0 + (x1 - x0) * (i + 1) / n
        ya, yb = y1 * i / n + 0.03, y1 * (i + 1) / n + 0.03
        m.dortgen((a, ya, z + e), (b, yb, z + e), (b, yb, z - e), (a, ya, z - e), 'bitum', rgb('86817a'), 2, 1)
        m.dortgen((b, -0.2, z - e), (a, -0.2, z - e), (a, ya + 0.7, z - e), (b, yb + 0.7, z - e), 'beton', c, 1, 1)
        m.dortgen((a, ya, z - e + 0.3), (b, yb, z - e + 0.3), (b, yb + 0.7, z - e + 0.3), (a, ya + 0.7, z - e + 0.3), 'beton', c, 1, 1)
    # ust sahanlik: donup yamac yoluna baglanir
    m.dortgen((x1, 0, z - e), (x1, 0, z + 12), (x1, y1, z + 12), (x1, y1, z - e), 'beton', c, 1, 1)
    m.kutu(x1 + 3.4, 0, z + 3.4, 7.0, y1 + 0.03, 12.2, 'beton', c, ust='bitum', ust_renk=rgb('86817a'))
    m.kutu(x1 + 6.8, y1, z + 3.4, 0.3, 0.8, 12.2, 'beton', c)
    m.kutu(x1 + 3.4, y1, z - e + 0.15, 7.0, 0.8, 0.3, 'beton', c)
    return m


class Yuzey:
    """Ucgen yuzeyin (x, z) noktasindaki yuksekligi."""

    def __init__(self, ucgenler):
        t = np.array(ucgenler)
        self.a, self.b, self.c = t[:, 0], t[:, 1], t[:, 2]
        self.d = (self.b[:, 2] - self.c[:, 2]) * (self.a[:, 0] - self.c[:, 0]) + (self.c[:, 0] - self.b[:, 0]) * (self.a[:, 2] - self.c[:, 2])

    def __call__(self, x, z):
        u = ((self.b[:, 2] - self.c[:, 2]) * (x - self.c[:, 0]) + (self.c[:, 0] - self.b[:, 0]) * (z - self.c[:, 2])) / self.d
        v = ((self.c[:, 2] - self.a[:, 2]) * (x - self.c[:, 0]) + (self.a[:, 0] - self.c[:, 0]) * (z - self.c[:, 2])) / self.d
        w = 1 - u - v
        k = np.where((u > -1e-6) & (v > -1e-6) & (w > -1e-6))[0]
        return float(np.max(u[k] * self.a[k, 1] + v[k] * self.b[k, 1] + w[k] * self.c[k, 1])) if len(k) else 0.0


def yamac_yolu(m, yuzey):
    """Yuzeye oturan yol seridi: iki kenarin yuksegine gore duzlenir, alt kenari topraga gomulur."""
    L = YAMAC_YOLU.length
    s = np.linspace(0, L, int(L / 7))
    P = [np.array(YAMAC_YOLU.interpolate(q).coords[0]) for q in s]
    en, Y, N = 2.5, [], []
    for i, p in enumerate(P):
        d = P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]
        d /= np.linalg.norm(d)
        n = np.array([-d[1], d[0]])
        N.append(n)
        Y.append(max(yuzey(*(p + n * k)) for k in (-en, -en / 2, 0, en / 2, en)) + 0.35)
    Y = np.array(Y)
    Y[:2] = 7.63
    for _ in range(3):
        Y[1:-1] = np.maximum(Y[1:-1], (Y[:-2] + Y[2:]) / 2)
    asf, bet = rgb('86817a'), rgb('b7ab96')

    def alt(y, p):
        """Gomulen ayak boyu; altindan tunel geciyorsa tavani delmez."""
        return min(6.0, y - 5.9) if any(abs(p[0] - x) < w + 4 for x, w in TUNEL) and p[1] < TUNEL_Z + 56 else 6.0

    for i in range(len(P) - 1):
        a0, a1 = P[i] - N[i] * en, P[i] + N[i] * en
        b0, b1 = P[i + 1] - N[i + 1] * en, P[i + 1] + N[i + 1] * en
        ya, yb = Y[i], Y[i + 1]
        q = [(a0[0], ya, a0[1]), (b0[0], yb, b0[1]), (b1[0], yb, b1[1]), (a1[0], ya, a1[1])]
        n = np.cross(np.subtract(q[1], q[0]), np.subtract(q[3], q[0]))
        m.dortgen(*(q if n[1] > 0 else q[::-1]), 'bitum', asf, 2, 1)
        for u, v in ((a0, b0), (b1, a1)):
            yu, yv = (ya, yb) if u is a0 else (yb, ya)
            q = [(u[0], yu - alt(yu, u), u[1]), (v[0], yv - alt(yv, v), v[1]), (v[0], yv, v[1]), (u[0], yu, u[1])]
            n = np.cross(np.subtract(q[1], q[0]), np.subtract(q[3], q[0]))
            dis = (u - P[i]) if u is a0 else (u - P[i + 1])
            m.dortgen(*(q if n[0] * dis[0] + n[2] * dis[1] > 0 else [q[1], q[0], q[3], q[2]]), 'beton', bet, 2, 1)


def yamac_rengi(n, y, rng):
    e = np.clip((0.86 - n[1]) * 6, 0, 1)
    c = np.array(rgb('8d9a52')) * (0.88 + rng.random() * 0.2) * (1 - e) + np.array(rgb('b59c76')) * (0.85 + rng.random() * 0.25) * e
    if T['kar']:
        k = np.clip((y - T['kar'] + (rng.random() - 0.5) * 26) / 16, 0, 1) * np.clip((n[1] - 0.35) * 4, 0.25, 1)
        c = c * (1 - k) + np.array(_rgb('d5dfe6')) * (0.94 + 0.06 * rng.random()) * k
        if k > 0.5:
            return c, 'duz'
    return c, 'kaya' if e > 0.5 else 'yaprak'


def guney_sirt(agaclar):
    m = istinat()
    yuz = []
    xs = np.arange(-900, 1101, 25.0)
    zs = np.array([224, 238, 254, 272, 292, 314, 338, 364, 392, 424, 460, 500, 545, 595, 650, 700], float)
    Y = np.array([[guney_tepe(x, z) for z in zs] for x in xs])
    J = (rng.random((*Y.shape, 2)) - 0.5) * 11
    J[:, 0] = 0
    P = [[np.array([x + J[i, j, 0], Y[i, j], z + J[i, j, 1]]) for j, z in enumerate(zs)] for i, x in enumerate(xs)]
    for i in range(len(xs) - 1):
        for j in range(len(zs) - 1):
            q = (P[i][j + 1], P[i + 1][j + 1], P[i + 1][j], P[i][j])
            for t in ((0, 1, 2), (0, 2, 3)):
                A, B, C = (q[k] for k in t)
                n = np.cross(B - A, C - A)
                n /= np.linalg.norm(n)
                c, d = yamac_rengi(n, (A[1] + B[1] + C[1]) / 3, rng)
                m.ucgen_ekle(A, B, C, tuple(np.clip(c, 0, 1)), d)
                yuz.append((A, B, C))
    yuzey = Yuzey(yuz)
    yamac_yolu(m, yuzey)
    m.ekle(rampa())
    # yamac evleri: yol kiyisinda sik, uzaklastikca seyrek; yuzu yola ya da denize doner
    evler, dene = [], 0
    while len(evler) < T['yamac_ev'] and dene < 9000:
        dene += 1
        if rng.random() < 0.72:
            p = np.array(YAMAC_YOLU.interpolate(rng.random() * YAMAC_YOLU.length).coords[0]) + (rng.random(2) - 0.5) * 34
        else:
            p = np.array([-420 + rng.random() * 980, 238 + rng.random() ** 1.4 * 90])
        x, z = p
        d = YAMAC_YOLU.distance(Point(x, z))
        if z < 233 or d < 7.6 or any(math.hypot(x - a, z - b) < 12.5 for a, b in evler) or 168 < x < 188 and z < 240 or 101 < x < 123 and z < 272:
            continue
        evler.append((x, z))
        tip = int(rng.integers(100))
        if T['sehir'] == 'gokdelen':
            ev, gom = M.yamac_evi(tip, rng), 0.0
        elif T['sehir'] == 'ahsap':
            ev, gom = M.ahsap_ev(7 + rng.random() * 3, 2, 8 + rng.random() * 3, tip, rng), 0.6
        else:
            ev, gom = M.mustakil_ev(7.5 + rng.random() * 4, 1 + int(rng.integers(1, 3)), 7.5 + rng.random() * 2.5, tip, rng), 0.2
        yon = 180.0
        if d < 14:
            q = np.array(YAMAC_YOLU.interpolate(YAMAC_YOLU.project(Point(x, z))).coords[0]) - p
            yon = math.degrees(math.atan2(q[0], q[1]))
        y = np.mean([yuzey(x + i, z + j) for i in (-3, 3) for j in (-3, 3)])
        m.ekle(ev, (x, y - gom, z), yon + (rng.random() - 0.5) * 24)
    ren, say = rgb('66803f'), 0
    while say < T['tepe_agac']:
        x, z = -700 + rng.random() * 1500, 230 + rng.random() ** 1.35 * 400
        y = yuzey(x, z)
        if T['kar'] and y > T['kar'] + 22 or any(abs(x - a) < 8 and abs(z - b) < 8 for a, b in evler) or YAMAC_YOLU.distance(Point(x, z)) < 5.5:
            continue
        say += 1
        t = 0.8 + rng.random() * 0.35
        if T['agac'] == 'cam':
            h = 7 + rng.random() * 6
            agaclar.silindir((x, y - 1, z), (x, y + h, z), h * 0.27, 0.05, 5, 'yaprak', tuple(q * t for q in ren), ust=False)
        elif T['agac'] == 'palmiye' and rng.random() < 0.18 and z < 330:
            agaclar.ekle(M.palmiye(rng), (x, y - 0.4, z), rng.random() * 360, 1.15)
        else:
            s = 2.2 + rng.random() * 2.2
            M._top(agaclar, x, y + s * 0.5, z, s * 1.5, tuple(q * t for q in ren), rng, 5, 3)
    return m


def adalar():
    """Aciktaki kucuk adalar (yalniz indirilen limanlarda)."""
    m = Ag()
    r2 = np.random.default_rng(77)
    for k, (cx, cz, R) in enumerate(PLAN.get('adalar', T['adalar'])):
        n = 16
        a = [2 * math.pi * i / n for i in range(n)]
        o = [0.82 + 0.3 * r2.random() for _ in range(n)]
        hal = [(1.18, -4.5, 'kum', rgb('b9a477')), (0.92, SU + 0.9, 'kum', rgb('e3c795')), (0.70, 1.2, 'yaprak', rgb('8d9a52')), (0.34, R * 0.20 + 2, 'yaprak', rgb('8d9a52'))]
        tepe = (cx, R * (0.27 if T['agac'] == 'palmiye' else 0.42) + 3, cz)
        nok = [[(cx + R * f * o[i] * math.cos(a[i]), y, cz + R * f * o[i] * math.sin(a[i])) for i in range(n)] for f, y, _, _ in hal]
        for j in range(len(hal) - 1):
            for i in range(n):
                p, q = i, (i + 1) % n
                m.dortgen(nok[j][q], nok[j][p], nok[j + 1][p], nok[j + 1][q], hal[j + 1][2], tuple(w * (0.88 + 0.16 * r2.random()) for w in hal[j + 1][3]))
        for i in range(n):
            m.ucgen_ekle(np.array(nok[-1][(i + 1) % n]), np.array(nok[-1][i]), np.array(tepe), rgb('8d9a52') if not T['kar'] else _rgb('d5dfe6'), 'yaprak' if not T['kar'] else 'duz')
        for _ in range(int(R * 0.7)):
            b, d = r2.random() * 6.28, R * (0.15 + 0.45 * r2.random())
            m.ekle(agac(r2, 0), (cx + d * math.cos(b), 1.0 + (R * 0.7 - d) * 0.16, cz + d * math.sin(b)), r2.random() * 360, 1.2)
        if k == 0:
            m.ekle(M.deniz_feneri(True), tepe)
        for _ in range(9):
            b = r2.random() * 6.28
            m.ekle(M.kaya(r2, 1.6 + r2.random() * 1.8), (cx + R * 1.0 * math.cos(b), SU + 0.2, cz + R * 1.0 * math.sin(b)), r2.random() * 360)
    return m


def tepeler():
    m = Ag()
    agaclar = Ag()
    adim = 15.0
    for (xa, xb, za, zb) in PLAN.get('tepe_alan', ((-760, -190, -330, 110), (380, 900, -430, 80))):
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
                    c, d = yamac_rengi(n, max(y), rng)
                    m.ucgen_ekle(A, B, C, tuple(np.clip(c, 0, 1)), d)
        say = dene = 0
        while say < (330 if T['tepe_agac'] > 300 else 60) and dene < 9000:
            dene += 1
            x, z = xa + rng.random() * (xb - xa), za + rng.random() * (zb - za)
            y = yuk_alani(x, z)
            if y < 3 or (x < -480 or x > 640) and rng.random() < 0.6:
                continue
            s = 1.6 + rng.random() * 1.7
            t = 0.8 + rng.random() * 0.3
            M._top(agaclar, x, y + s * 0.6, z, s * 1.5, tuple(q * t for q in rgb('66803f')), rng, 5, 3)
            say += 1
    m.ekle(guney_sirt(agaclar))
    if PLAN.get('adalar', T['adalar']):
        m.ekle(adalar())
    return m, agaclar


# ================================================================== BOLGELER
def dalgakiran_plan():
    """Tasinmis limanin dalgakiranlari: kaya sirti, ustunde beton yol, uclarda fener."""
    m = Ag()
    for q in PLAN['dalgakiran']:
        l, g = LineString(q['cizgi']), q.get('en', 8.0)
        for _ in range(int(l.length * g / 9)):
            s = rng.random() * l.length
            p, u = l.interpolate(s), l.interpolate(min(l.length, s + 1))
            w = (rng.random() - 0.5) * 2
            dx, dz = u.x - p.x, u.y - p.y
            L = math.hypot(dx, dz) or 1
            x, z = p.x - dz / L * w * g, p.y + dx / L * w * g
            if not liman_d.buffer(-1).contains(Point(x, z)):
                m.ekle(M.kaya(rng, 2.4 * (0.7 + rng.random() * 0.6)), (x, -2.5 + 1.6 * (1 - abs(w)), z), rng.random() * 360)
        for a, b in zip(q['cizgi'][:-1], q['cizgi'][1:]):
            m.cubuk((a[0], -1.2, a[1]), (b[0], -1.2, b[1]), 5.0, 2.9, rgb('c9bda8'), 'beton', nv=5)
        for i, (x, z) in enumerate(q.get('fener', [])):
            for _ in range(40):
                a, d = rng.random() * 6.28, 6 + rng.random() * 6
                m.ekle(M.kaya(rng, 2.2 * (0.7 + rng.random() * 0.5)), (x + d * math.cos(a), -1.2 - (d - 6) * 0.35, z + d * math.sin(a)), rng.random() * 360)
            m.ekle(M.deniz_feneri(i % 2 == 0), (x, 0.2, z), 40)
    return m


class Baglanti:
    """Terminalleri karaya baglayan yol (data/liman_*.json, baglanti). Egri src/sim/yol.gd ile aynidir."""

    def __init__(self, d):
        self.d, self.en = d, d['en']
        p = [np.array(q, float) for q in d['yol']]
        n = [p[0]]
        for i in range(1, len(p) - 1):
            a, b = p[i - 1] - p[i], p[i + 1] - p[i]
            la, lb = np.linalg.norm(a), np.linalg.norm(b)
            k = min(d['kose'], min(la, lb) * 0.49)
            s, e = p[i] + a / la * k, p[i] + b / lb * k
            for j in range(9):
                u = j / 8
                n.append((s * (1 - u) + p[i] * u) * (1 - u) + (p[i] * (1 - u) + e * u) * u)
        n.append(p[-1])
        self.hat = LineString(n)
        self.L = self.hat.length

    def yuk(self, s):
        """src/dunya/kopru_trafigi.gd, _yukseklik()"""
        y = self.d.get('y', [[0, 0]])
        if s <= y[0][0]:
            return y[0][1]
        for (s0, y0), (s1, y1) in zip(y, y[1:]):
            if s <= s1:
                u = (s - s0) / (s1 - s0)
                return y0 + (y1 - y0) * u * u * (3 - 2 * u)
        return y[-1][1]

    def nokta(self, s, yan=0.0, h=0.0):
        """Yolun s. metresinde, eksenden yan kadar sagda nokta."""
        a, b = self.hat.interpolate(max(0, s - 0.6)), self.hat.interpolate(min(self.L, s + 0.6))
        c = self.hat.interpolate(s)
        t = np.array([b.x - a.x, b.y - a.y])
        t /= np.linalg.norm(t)
        return np.array([c.x - t[1] * yan, self.yuk(s) + h, c.y + t[0] * yan])

    def yon(self, s):
        a, b = self.nokta(max(0, s - 1)), self.nokta(min(self.L, s + 1))
        return math.degrees(math.atan2(b[0] - a[0], b[2] - a[2]))


def kapi_catisi(y, L):
    """Kontrol kapisi: yolu orten celik cati, iki yanda kabin."""
    m = Ag()
    bey, gri = rgb('e9e4d8'), rgb('8d949a')
    for s in (-1, 1):
        for z in (-L / 2 + 1.2, 0, L / 2 - 1.2):
            m.kutu(s * (y + 0.5), 0, z, 0.55, 6.1, 0.55, 'duz', gri)
        m.kutu(s * (y + 0.5), 0, L * 0.25, 1.1, 2.9, 3.4, 'kabin_cam', bey, ust_renk=bey)
    m.kutu(0, 6.0, 0, 2 * y + 3.4, 1.1, L, 'sac', bey, ust='sac', ust_renk=rgb('dcd6c8'), alt=True)
    m.kutu(0, 7.1, 0, 2 * y - 2, 0.35, L - 5, 'duz', rgb('c9c3b4'))
    for s in (-1, 1):
        m.kutu(0, 6.15, s * (L / 2 + 0.06), 2 * y + 3.4, 0.8, 0.14, 'tehlike')
        for x in (-y / 2, y / 2):
            m.kutu(x, 5.7, s * (L / 2 - 0.3), 1.2, 0.5, 0.3, 'far', (0.55, 1.0, 0.6) if x * s > 0 else (1.0, 0.45, 0.35))
    return m


def serit(m, b, s0, s1, x0, x1, h, renk, bolge='duz', adim=5.0):
    """Yol boyunca serit: eksenden x0..x1, yolun h ustunde."""
    n = max(1, int(math.ceil((s1 - s0) / adim)))
    q = [s0 + (s1 - s0) * i / n for i in range(n + 1)]
    for u, v in zip(q, q[1:]):
        yuz(m, (b.nokta(u, x0, h), b.nokta(u, x1, h), b.nokta(v, x1, h), b.nokta(v, x0, h)), (0, 1, 0), bolge, renk)


def yan_yuz(m, b, s0, s1, x, x2, h0, h1, renk, bolge='beton', adim=5.0, sabit=None):
    """Yolun yan yuzu; ustte x, altta x2 uzakliginda. sabit: alt kenarin mutlak yuksekligi."""
    n = max(1, int(math.ceil((s1 - s0) / adim)))
    q = [s0 + (s1 - s0) * i / n for i in range(n + 1)]
    for u, v in zip(q, q[1:]):
        A, B, C, D = b.nokta(u, x2, h0), b.nokta(v, x2, h0), b.nokta(v, x, h1), b.nokta(u, x, h1)
        if sabit is not None:
            A[1] = B[1] = sabit
        o = b.nokta((u + v) / 2, math.copysign(abs(x2) + 5, x)) - b.nokta((u + v) / 2)
        yuz(m, (A, B, C, D), (o[0], 0.01, o[2]), bolge, renk)


def asma_kule(m, b, sk, boy):
    """Egik askili koprunun A bicimli ayagi ve halatlari."""
    bet = rgb('dcd8cc')
    y0, e = b.yuk(sk), b.en + 1.7
    uc = b.nokta(sk, 0, boy)
    for s in (-1, 1):
        a, o = b.nokta(sk, s * (e + 1.2)), b.nokta(sk, s * (e + 0.2))
        m.cubuk((a[0], SU - 3, a[2]), (o[0], y0, o[2]), 2.6, renk=bet, bolge='beton', uc=False)
        u = b.nokta(sk, s * 1.0, boy)
        m.cubuk((o[0], y0, o[2]), u, 2.1, renk=bet, uc=False)
        for k in range(1, 7):
            for yon in (-1, 1):
                p = b.nokta(min(b.L, max(0, sk + yon * k * 7.6)), s * (b.en + 0.9), 0.2)
                m.cubuk(p, uc + v3(0, -1.5 - (6 - k) * 1.7, 0), 0.22, renk=rgb('eeeae0'), uc=False, nv=1)
    a, c = b.nokta(sk, -e, -2.6), b.nokta(sk, e, -2.6)
    m.cubuk(a, c, 2.2, 2.4, bet, 'beton')
    m.kutu(uc[0], uc[1] - 6, uc[2], 2.6, 8, 2.6, 'duz', bet, yaw=b.yon(sk))
    m.kutu(uc[0], uc[1] + 2, uc[2], 0.6, 1.0, 0.6, 'far', (1, 0.3, 0.25))
    for s in (-1, 1):
        a = b.nokta(sk, s * (e + 1.2))
        m.silindir((a[0], SU - 3, a[2]), (a[0], SU + 1.6, a[2]), 4.4, 4.0, 12, 'beton', rgb('b9b2a4'))


def baglantilar():
    """Terminalleri karaya baglayan yollar: karada asfalt, denizde kaya dolgu ya da ayakli kopru."""
    m = Ag()
    r2 = np.random.default_rng(23)
    asf, bey, bet = rgb('6f6d6b'), rgb('e9e4d8'), rgb('cfc8b8')
    zemin_d = unary_union([kara_d, *[tasi(kara_blok(b), b) for b in TASINAN]]) if YER else None
    from shapely.prepared import prep
    ic, ic_dar = (prep(zemin_d), prep(zemin_d.buffer(-0.5))) if YER else (None, None)
    for q in L_TANIM.get('baglanti', []):
        b = Baglanti(q)
        en, w = b.en, b.en + 0.8
        kopru = 'y' in q
        for u in q['cati']:
            s = 6.0 if u == 0 else b.L - 6.0 if u < 0 else float(u)
            p = b.nokta(s)
            m.ekle(kapi_catisi(en, 17.0), (p[0], b.yuk(s), p[2]), b.yon(s))
        if not q.get('yuzey', True):
            continue
        serit(m, b, 0, b.L, -en, en, 0.07 if not kopru else 0.09, asf, 'bitum')
        for x in (-en + 0.35, en - 0.6):
            serit(m, b, 0, b.L, x, x + 0.25, 0.12, bey)
        for s in np.arange(3, b.L - 5, 9.0):
            serit(m, b, s, s + 4, -0.14, 0.14, 0.12, bey)
        # denizdeki kisimlar
        adim, parca, bas = 2.5, [], None
        for i in range(int(b.L / adim) + 2):
            s = min(i * adim, b.L)
            p = b.nokta(s)
            deniz = i * adim <= b.L and not ic_dar.contains(Point(p[0], p[2])) if not kopru else i * adim <= b.L and (b.yuk(s) > 0.02 or not ic.contains(Point(p[0], p[2])))
            if deniz and bas is None:
                bas = max(0, s - adim)
            if not deniz and bas is not None:
                parca.append((bas, s))
                bas = None
        for s0, s1 in parca:
            for x in (-w, w):
                yan_yuz(m, b, s0, s1, x, x, -1.5 if kopru else -0.9, 0.5, bet)          # tabliya kenari
                serit(m, b, s0, s1, *sorted((x, math.copysign(en, x))), 0.5, bet)
                for u in np.arange(s0 + 1, s1 - 4, 5.0):                                # korkuluk
                    A, B = b.nokta(u, x * 0.985, 1.35), b.nokta(u + 5, x * 0.985, 1.35)
                    m.cubuk(A, B, 0.16, renk=rgb('d5dade'), uc=False, nv=1)
                    m.cubuk(A - v3(0, 0.9, 0), A, 0.13, renk=rgb('d5dade'), uc=False, nv=1)
            if kopru:
                n = max(1, int((s1 - s0) / 5))
                for u, v in zip(np.linspace(s0, s1, n + 1), np.linspace(s0, s1, n + 1)[1:]):
                    yuz(m, (b.nokta(u, -w, -1.5), b.nokta(u, w, -1.5), b.nokta(v, w, -1.5), b.nokta(v, -w, -1.5)), (0, -1, 0), 'duz', rgb('8f897c'))
                kule = q.get('kule', [])
                bos = q.get('aciklik', [min(kule) - 1, max(kule) + 1] if kule else None)
                ara = 24.0
                for s in np.arange(s0 + 14, s1 - 8, ara):
                    if bos and bos[0] - 12 < s < bos[1] + 12:
                        continue
                    a, c = b.nokta(s, -en * 0.62), b.nokta(s, en * 0.62)
                    ust = b.yuk(s) - 2.6
                    m.cubuk(b.nokta(s, -w * 0.96, -2.1), b.nokta(s, w * 0.96, -2.1), 2.0, 1.2, bet, 'beton')
                    for p in (a, c):
                        m.silindir((p[0], SU - 3, p[2]), (p[0], max(ust, SU + 0.4), p[2]), 1.05 + ust * 0.012, 1.0, 10, 'beton', bet)
                        m.silindir((p[0], SU - 3, p[2]), (p[0], SU + 0.5, p[2]), 2.1, 2.0, 10, 'beton', rgb('b3ab9c'))
                for s in kule:
                    asma_kule(m, b, s, 34.0)
            else:
                for x in (-w, w):
                    yan_yuz(m, b, s0, s1, x, x + math.copysign(4.6, x), 0, -0.85, rgb('9a917f'), 'kaya', sabit=SU - 2.4)
                    for s in np.arange(s0, s1, 1.5):
                        d = r2.random()
                        p = b.nokta(s, x + math.copysign(0.9 + d * 3.6, x))
                        if ic.contains(Point(p[0], p[2])):
                            continue
                        m.ekle(M.kaya(r2, 1.1 + r2.random() * 0.9), (p[0], -1.3 - d * 1.9, p[2]), r2.random() * 360)
        # isiklar
        k = 0
        for s in np.arange(22, b.L - 16, 34.0):
            k += 1
            x = w - 0.35 if k % 2 else -w + 0.35
            p = b.nokta(s, x, 0.4)
            m.ekle(M.lamba(8.0), tuple(p), b.yon(s) + (0 if k % 2 else 180))
            if p[1] < 1.2:
                yol_isik.append([round(p[0], 2), 8.5, round(p[2], 2)])
    return m


yol_isik = []              # baglanti yollarinin lambalari


def dalgakiran():
    m = Ag()
    su = Ag()
    if YER:
        return dalgakiran_plan()
    hatlar = [([(-150, -268), (-35, -268)], 5.5, 2.2), ([(-35, -266), (-36, -322), (5, -322)], 4.5, 2.2), ([(346, -286), (290, -318), (236, -346)], 8.0, 2.4),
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
    for (x, z) in ((236, -346),):
        for i in range(44):
            a = rng.random() * 6.28
            d = 6 + rng.random() * 6
            m.ekle(M.kaya(rng, 2.2 * (0.7 + rng.random() * 0.5)), (x + d * math.cos(a), -1.2 - (d - 6) * 0.35, z + d * math.sin(a)), rng.random() * 360)
    # mol yolu
    for a, b, w in (((344, -285), (292, -316), 5.0), ((292, -316), (238, -345), 5.0)):
        a, b = np.array(a, float), np.array(b, float)
        m.cubuk((a[0], -1.2, a[1]), (b[0], -1.2, b[1]), w, 2.9, rgb('c9bda8'), 'beton', nv=5)
    m.ekle(M.deniz_feneri(False), (8, 0, -313), -30)
    m.ekle(M.deniz_feneri(True), (236, 0.2, -346), 40)
    return m


def lamba_koy(m, x, z, yaw=0, cift=False, yuk=9.0):
    m.ekle(M.lamba(yuk, cift), (x, 0, z), yaw)
    a = math.radians(yaw)
    for s in ((1, -1) if cift else (1,)):
        lambalar.setdefault(AKTIF[0], []).append([round(x + s * 2 * math.cos(a), 2), yuk + 0.1, round(z - s * 2 * math.sin(a), 2)])


def projektor_koy(m, x, z, yuk=24.0):
    m.ekle(M.projektor(yuk), (x, 0, z))
    projektorler.setdefault(AKTIF[0], []).append([x, yuk - 0.7, z])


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
    # elevator kovani: bant agza girer, mal kapali kovanin icinde yukari cikip egik galeriye dokulur
    m.kutu(x, 0, kz - 1.5, 3.6, 5.4, 3.4, 'panel', rgb('dfd7c6'))
    m.kutu(x, 3.4, kz - 1.5, 3.75, 0.5, 3.55, 'duz', M.SARI)
    m.kutu(x, y - 1.0, kz + 0.6, 2.7, 3.0, 0.9, 'metal', M.SARI)
    m.kutu(x, y - 0.05, kz + 1.0, 2.1, 1.5, 0.2, 'duz', M.KOYU)
    m.kutu(x, 5.4, kz + 0.6, 2.6, 5.9, 2.4, 'metal', M.GRI)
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
    for i in (0.27, 0.6, 0.93):
        p = A + (B - A) * i
        for s in (1, -1):
            m.cubuk((p[0], 0, p[2] + s * 1.8), (p[0], p[1] - 0.5, p[2] + s * 1.3), 0.4, renk=r)
        m.cubuk((p[0], p[1] * 0.5, p[2] - 1.5), (p[0], p[1] * 0.5, p[2] + 1.5), 0.25, renk=r)


def bant_eki(k):
    """Bant gelistirmesinin gorunen parcalari: 1 yuruyus yolu, yeni boya, isiklar; 2 kapali galeri ve kemer ortuler."""
    m = Ag()
    b = H['bant']
    q, e = b['rihtim'], b['egik']
    x, y = q['x'], q['y']
    ana, ek = (rgb('2f74b8'), M.SARI) if k == 1 else (M.BEYAZ, rgb('e8622a'))
    for s in (1, -1):
        m.cubuk((x + s * 1.12, y - 0.3, q['z0']), (x + s * 1.12, y - 0.3, q['z1'] + 4), 0.14, 0.75, ana, 'duz')
    m.kutu(x - 1.9, y - 0.75, (q['z0'] + q['z1']) / 2, 1.2, 0.14, abs(q['z1'] - q['z0']) - 8, 'izgara', M.GRI)
    m.korkuluk([(x - 2.4, y - 0.6, q['z0'] - 2), (x - 2.4, y - 0.6, q['z1'] + 6)], 1.1, ek, 4.0, 0.1)
    for z in np.arange(q['z0'] - 6, q['z1'] + 5, -16):
        m.cubuk((x - 2.4, y - 0.6, z), (x - 2.4, y + 3.4, z), 0.16, renk=ana, uc=False)
        m.kutu(x - 1.9, y + 3.2, z, 1.2, 0.22, 0.5, 'far', (1, 0.97, 0.85), alt=True)
    A, B = v3(e['x0'], e['y0'], e['z']), v3(e['x1'], e['y1'], e['z'])
    n = 12
    for i in range(n):
        p, r = A + (B - A) * i / n, A + (B - A) * (i + 1) / n
        for s in (1, -1):
            yan = [p + v3(0, -0.5, s * 1.62), r + v3(0, -0.5, s * 1.62), r + v3(0, 0.9 if k == 1 else 2.3, s * 1.62), p + v3(0, 0.9 if k == 1 else 2.3, s * 1.62)]
            m.dortgen(*(yan[::-1] if s > 0 else yan), 'sac' if k == 1 else 'panel', ana if (k == 1 or i % 4) else ek)
        if k == 2:
            for (z0, h0, z1, h1) in ((1.62, 2.3, 0.9, 3.0), (0.9, 3.0, -0.9, 3.0), (-0.9, 3.0, -1.62, 2.3)):
                m.dortgen(p + v3(0, h0, z0), p + v3(0, h1, z1), r + v3(0, h1, z1), r + v3(0, h0, z0), 'sac', ek)
    if k == 2:
        # aktarma kulesinin yeni cephesi
        kz = q['z1']
        m.kutu(x, 9.6, kz, 7.7, 1.1, 7.7, 'duz', ek)
        m.kutu(x, 11.9, kz, 4.0, 2.4, 4.0, 'panel', M.BEYAZ, ust='duz', ust_renk=ek)
    return m


def bolge_dokme():
    bolge('dokme')
    m = Ag()
    s = H['silo']
    m.ekle(M.silo_kulesi(30.0), (s['x'] + s['sutun'] * s['ara'] / 2 + 5.2, 0, s['z']))
    bant_yapisi(m)
    # kantarlar
    k = H['kamyon_yolu']
    m.ekle(M.kantar(), (k['kantar_giris'][0], 0, k['kantar_giris'][1]))
    m.ekle(M.kantar(), (k['kantar_cikis'][0], 0, k['kantar_cikis'][1]))
    m.ekle(M.kantar_kulubesi(), (-38, 0, k['kantar_giris'][1]))
    # rihtim donanimi
    for z in np.arange(-198, -6, 9.5):
        M.usturmaca(m, K1, z)
        M.baba(m, K1 - 1.5, z + 4)
    for z in np.arange(-190, -20, 30):
        lamba_koy(m, -28.5, z, 180)
    for z in (-110, -86, -40, 10)[:3 if YER else 4]:
        lamba_koy(m, -47.5, z, 0)
    for (x, z) in ((-27, -188), (-54, -128), (-139, -132)):
        projektor_koy(m, x, z)
    # genis rihtimin donanimi: yedek kepce, forkliftler, torba yiginlari, puantaj kulubesi
    m.ekle(M.kantar_kulubesi(), (-10.0, 0, -62), 90)
    for (z, y) in ((-34, 20), (-146, 200)):
        m.ekle(M.forklift(), (-16.5 if z != -146 else -9.8, 0, z), y)
    for z in (-24,):
        m.ekle(M.kepce_ust(), (-9.5, 2.6, z), 90)
        for s in (0, 180):
            m.ekle(M.kepce_yarim(), (-9.5, 2.6, z), 90 + s)
    for (z0, n) in ((-50, 4), (-160, 4)):
        for i in range(n):
            for j in range(2):
                m.kutu(-10.8 + j * 1.9, 0, z0 + i * 1.9, 1.6, 1.25 + 0.15 * ((i + j) % 2), 1.6, 'cadir', M.BEYAZ)
    for z in np.arange(-184, -8, 16):
        m.kutu(-11.9, 0, z, 0.55, 0.85, 3.2, 'tehlike')
    # bakim atolyesi ve cuval yiginlari
    m.ekle(M.depo(46, 19, 7, rgb('b9c3c4'), rgb('ddd5c4')), (-84, 0, -118))
    for i in range(5):
        m.kutu(-57 + 0.2 * i, 0, -108 - i * 2.4, 2.2, 1.2, 2.0, 'cadir', M.BEYAZ)
    return m


def bolge_ihracat():
    """Ihracat rihtimi: silo kulesinden inen galeri, aktarma kulesi, rihtim boyu bant ve yukleyicinin yolu."""
    bolge('ihracat')
    m = Ag()
    Y = H['yukleyici']
    x, y, (z0, z1), kz = Y['x'], Y['y'], Y['bant'], Y['kule']
    krem, mavi, koyu = rgb('ece4d2'), rgb('2f74b8'), rgb('24557f')
    for s in (1, -1):
        m.cubuk((x + s * 0.95, y - 0.35, z0), (x + s * 0.95, y - 0.35, z1), 0.22, 0.55, mavi, 'metal')
    for z in np.arange(z0, z1 - 0.1, -6.6):
        for s in (1, -1):
            m.cubuk((x + s * 1.0, 0, z), (x + s * 0.95, y - 0.3, z), 0.24, renk=mavi, uc=False)
        m.cubuk((x - 0.95, y - 0.55, z), (x + 0.95, y - 0.55, z), 0.2, renk=mavi, uc=False)
        m.silindir((x - 0.8, y - 0.2, z), (x + 0.8, y - 0.2, z), 0.14, 0.14, 6, renk=M.KOYU)
    m.kutu(x, 0, z1 - 1, 2.6, y + 0.4, 1.8, 'metal', M.SARI)
    # yuruyus yolu
    m.kutu(x - 1.9, y - 0.75, (z0 + z1) / 2, 1.2, 0.14, z0 - z1 - 4, 'izgara', M.GRI)
    m.korkuluk([(x - 2.4, y - 0.6, z0 - 2), (x - 2.4, y - 0.6, z1 + 2)], 1.1, M.SARI, 5.0, 0.1)
    # aktarma kulesi
    for sx in (1, -1):
        for sz in (1, -1):
            m.cubuk((x + sx * 3.2, 0, kz + sz * 3.2), (x + sx * 3.2, 13, kz + sz * 3.2), 0.5, renk=mavi)
        m.cubuk((x + sx * 3.2, 0.4, kz + 3.2), (x + sx * 3.2, 5.6, kz - 3.2), 0.24, renk=mavi, uc=False)
    m.kutu(x, 5.6, kz, 7.6, 0.3, 7.6, 'izgara', M.GRI, alt=True)
    m.kutu(x, 5.9, kz, 7.0, 7.4, 7.0, 'panel', krem, ust='sac', ust_renk=mavi)
    m.kutu(x, 9.2, kz, 7.15, 0.9, 7.15, 'duz', mavi)
    m.kutu(x, 13.3, kz, 7.8, 0.5, 7.8, 'sac', koyu, ust='sac', ust_renk=mavi, alt=True)
    # bant ustune dokum olugu: huni, boru ve bandin iki yaninda etek
    m.kutu(x, 4.7, kz - 1.2, 3.6, 1.0, 3.6, 'metal', M.GRI, alt=True)
    m.kutu(x, 3.9, kz - 1.2, 2.6, 0.9, 2.6, 'metal', M.SARI, alt=True)
    m.kutu(x, 3.0, kz - 1.2, 1.7, 1.0, 1.9, 'metal', M.GRI, alt=True)
    for s in (1, -1):
        m.kutu(x + s * 1.0, y - 0.1, kz - 2.4, 0.14, 0.75, 6.4, 'metal', M.SARI, alt=True)
    galeri(m, [v3(*q) for q in Y['galeri']], mavi)
    for (a, h, b) in Y['ayak']:
        for s in (1, -1):
            m.cubuk((a, 0, b + s * 2.2), (a, h, b + s * 1.1), 0.42, renk=koyu)
        m.cubuk((a, h * 0.5, b - 1.7), (a, h * 0.5, b + 1.7), 0.26, renk=koyu)
    # rihtim donanimi
    for z in np.arange(-312, -199, 9.5):
        M.usturmaca(m, K1, z)
        M.baba(m, K1 - 1.5, z + 4)
    for z in (-220, -250, -280, -306):
        lamba_koy(m, -27.0, z, 180)
    projektor_koy(m, -25, -298, 22)
    # trafo ve kumanda odasi, yedek makaralar, cuvallar
    m.kutu(-23.5, 0, -262, 5.5, 3.4, 11, 'panel', krem, ust='sac', ust_renk=mavi)
    m.kutu(-20.7, 1.3, -260, 0.12, 1.3, 5, 'cam_serit', rgb('dfe8ea'))
    m.kutu(-23.5, 0, -272, 3.2, 2.4, 3.2, 'metal', M.GRI)
    m.ekle(M.kantar_kulubesi(), (-10.5, 0, -216), 90)
    m.ekle(M.forklift(), (-16.5, 0, -286), 160)
    for i in range(4):
        m.silindir((-11.4, 0.55, -232 - i * 1.5), (-8.8, 0.55, -232 - i * 1.5), 0.55, 0.55, 8, renk=M.KOYU)
    for i in range(5):
        for j in range(2):
            m.kutu(-10.8 + j * 1.9, 0, -300 + i * 1.9, 1.6, 1.25 + 0.15 * ((i + j) % 2), 1.6, 'cadir', M.BEYAZ)
    return m


def silo_x(k):
    """k. kurulan silonun x yeri; 0 kuleye en yakin olandir."""
    s = H['silo']
    return s['x'] + ((s['sutun'] - 1 - k) - (s['sutun'] - 1) / 2) * s['ara']


def silolar():
    s = H['silo']
    l = []
    for k in range(s['sutun']):
        m = Ag()
        m.ekle(M.silo_sutunu(s['yaricap'], 30.0, s['ara']), (silo_x(k), 0, s['z']))
        l.append(m)
    return l


def dolum_agizlari():
    l = []
    for (x, z), uz, kay in zip(H['kamyon_yolu']['dolum'], (31, 26), (0, 0)):
        m = Ag()
        m.ekle(M.yukleme_sundurmasi(uz), (x + kay, 0, z))
        m.ekle(M.yukleme_agzi(), (x, 0, z))
        l.append(m)
    return l


def mudur_ofisi():
    m = Ag()
    e = H['ekler']['ofis']
    m.ekle(M.ofis(13, 2, 9, rgb('ece4d3')), (e['x'], 0, e['z']), 90)
    m.kutu(e['x'], 7.4, e['z'], 4.2, 2.6, 4.2, 'kabin_cam', M.BEYAZ, ust='bitum', ust_renk=rgb('4e7aa2'))
    m.cubuk((e['x'], 10.0, e['z']), (e['x'], 14.5, e['z']), 0.16, renk=M.BEYAZ, uc=False)
    return m


def bolge_derin():
    """Derin su rihtimi: raylar, bantlar, acik yiginlar ve tepedeki fabrikaya giden uzun bant.
    Vincler, yigma makinesi ve mal oyunda ayrica cizilir."""
    bolge('derin_su')
    m = Ag()
    q = H['derin']
    kx, bx = q['kenar_x'], q['bunker_x']
    ist, tb = q['istif_x'], q['bant_x']
    r, bet = rgb('2f74b8'), rgb('a9a498')
    for z in np.arange(-260, -178, 9.0):
        m.kutu(kx - 0.4, -2.2, z, 0.8, 2.0, 2.0, 'lastik')
        M.baba(m, kx + 1.5, z + 4)
    # ray hatlari
    for x in (*q['ray_x'], ist - 2.9, ist + 2.9):
        m.kutu(x, 0, -220, 0.9, 0.09, 87, 'duz', bet)
        m.kutu(x, 0.09, -220, 0.16, 0.14, 87, 'duz', rgb('6b6f75'))
    # rihtim bandi: vinc hunilerinin altinda, ucunda yer alti galerisine iner
    for s in (1, -1):
        m.cubuk((bx + s * 1.05, 2.5, -177.5), (bx + s * 1.05, 2.5, -263), 0.22, 0.6, r, 'metal')
    for z in np.arange(-178, -262, -7):
        for s in (1, -1):
            m.cubuk((bx + s * 1.1, 0, z), (bx + s * 1.0, 2.4, z), 0.26, renk=r, uc=False)
    m.kutu(bx, 0, -262.6, 3.4, 3.8, 2.6, 'panel', M.SARI)
    m.kutu((bx + ist) / 2, 0, -262.8, ist - bx - 2, 0.14, 2.4, 'izgara', M.GRI)
    # yigma bandi: yer altindan cikar, makinenin altinda yatak boyunca gider
    m.kutu(ist, 0, -262.6, 3.2, 3.0, 2.2, 'panel', M.SARI)
    for s in (1, -1):
        m.cubuk((ist + s * 0.95, 1.5, -177.5), (ist + s * 0.95, 1.5, -262), 0.2, 0.5, r, 'metal')
    # yigin yataklari ve aralarindaki duvarlar
    (yx, _), (a, b) = q['yigin'][0], q['yigin_boy']
    for i, (x, z) in enumerate(q['yigin']):
        m.kutu(x, 0, z, 2 * a + 2, 0.06, 2 * b + 1.6, 'duz', rgb('7d776c'))
        for s in (1, -1):
            m.silindir((x + s * (a + 2.4), 0, z + b + 1.1), (x + s * (a + 2.4), 4.6, z + b + 1.1), 0.16, 0.16, 6, renk=r)
            m.silindir((x + s * (a + 2.4), 4.6, z + b + 1.1), (x + s * (a + 0.6), 5.3, z + b + 1.1), 0.22, 0.12, 6, renk=M.SARI)
    for i in range(3):
        z = (q['yigin'][i][1] + q['yigin'][i + 1][1]) / 2
        for x in np.arange(yx - a + 1.4, yx + a, 2.9):
            m.kutu(x, 0, z, 2.8, 1.5, 0.9, 'duz', rgb('b9b3a6'))
    # toplama bandi ve fabrikaya giden yuksek bant
    for s in (1, -1):
        m.cubuk((tb + s * 1.0, 1.6, -258), (tb + s * 1.0, 1.6, -182), 0.22, 0.6, r, 'metal')
    for z in np.arange(-256, -183, 6):
        m.kutu(tb, 0, z, 1.6, 1.3, 0.5, 'duz', bet)
    m.kutu(tb, 0, -220, 7.0, 7.4, 8.0, 'panel', rgb('dfd7c6'), ust='sac', ust_renk=r)
    yol3 = [v3(tb + 2, 6.4, -220), v3(306, 15.6, -220), v3(384, 17.0, -220)]
    for A, B in zip(yol3[:-1], yol3[1:]):
        n = max(2, int(np.linalg.norm(B - A) / 6))
        for s in (1, -1):
            o = v3(0, 0, s * 1.5)
            m.cubuk(A + o, B + o, 0.35, 0.55, r, 'metal')
            m.cubuk(A + o + v3(0, 2.4, 0), B + o + v3(0, 2.4, 0), 0.24, renk=r, uc=False)
            for i in range(n):
                p, u = A + (B - A) * i / n, A + (B - A) * (i + 1) / n
                m.cubuk(p + o + v3(0, 2.4 * (i % 2), 0), u + o + v3(0, 2.4 * ((i + 1) % 2), 0), 0.17, renk=r, uc=False)
        # kapali catisi: mal yagmurdan korunur
        for (z0, h0, z1, h1) in ((1.7, 2.4, 0.8, 3.2), (0.8, 3.2, -0.8, 3.2), (-0.8, 3.2, -1.7, 2.4)):
            m.dortgen(A + v3(0, h0, z0), B + v3(0, h0, z0), B + v3(0, h1, z1), A + v3(0, h1, z1), 'sac', rgb('d8d3c6'), n, 1)
        m.dortgen(B + v3(0, -0.3, 1.4), A + v3(0, -0.3, 1.4), A + v3(0, -0.3, -1.4), B + v3(0, -0.3, -1.4), 'izgara', M.GRI, n, 1)
    for x in (303, 334, 352, 370):
        yy = 15.2 + max(0, x - 306) * 0.018 - max(0, 306 - x) * 0.7
        for s in (1, -1):
            m.cubuk((x, 0, -220 + s * 2.6), (x, yy, -220 + s * 1.5), 0.55, renk=r)
        for h in (0.35, 0.7):
            m.cubuk((x, yy * h, -222.3), (x, yy * h, -217.7), 0.3, renk=r)
    # tepenin eteginde fabrika
    m.kutu(393, -1, -220, 20, 21, 26, 'panel', rgb('cfc8b8'), ust='sac', ust_renk=rgb('8c97a0'))
    m.kutu(393, 20, -226, 12, 7, 10, 'panel', rgb('dfd7c6'), ust='sac', ust_renk=r)
    m.kutu(393, 13, -220, 20.3, 1.4, 26.3, 'duz', r)
    for z in (-229, -213):
        m.silindir((408, 0, z), (408, 30, z), 1.7, 1.3, 10, renk=rgb('d8d3c6'))
        m.silindir((408, 26, z), (408, 28.4, z), 1.42, 1.38, 10, renk=M.KIRMIZI)
    # su tankerleri, bakim binasi, isiklar
    m.ekle(M.kantar_kulubesi(), (226, 0, -180), 90)
    m.silindir((282, 0, -180.5), (282, 5.0, -180.5), 2.6, 2.6, 14, renk=rgb('dfe6e8'))
    m.silindir((282, 5.0, -180.5), (282, 5.9, -180.5), 2.7, 0.6, 14, renk=r)
    for (x, z) in ((222.8, -177.8), (227.0, -260.6), (296.5, -186), (296.5, -254)):
        projektor_koy(m, x, z)
    return m


def bolge_kuzey():
    """Yem fabrikasi: tahil kulesinden galeriyle tane alir, yemi dolum agizlarina geri yollar.
    Ek hatlar (fabrika.glb) oyunda gelistikce gorunur."""
    bolge('kuzey')
    m = Ag()
    krem, yesil, koyu = rgb('ece4d2'), rgb('4f8a5b'), rgb('3c6b47')
    F = H['fabrika']
    # degirmen kulesi
    x, z = F['kule']
    m.kutu(x, 0, z, 15, 27, 13, 'panel', krem, ust='bitum', ust_renk=rgb('b8b1a4'))
    m.kutu(x, 27, z, 8, 4.4, 8, 'panel', rgb('dfd7c6'), ust='sac', ust_renk=yesil)
    for y in (8.6, 17.4, 26.2):
        m.kutu(x, y, z, 15.3, 0.9, 13.3, 'duz', yesil)
    for k in range(4):
        for y in (3.0, 11.5, 20.2):
            m.kutu(x - 5.1 + k * 3.4, y, z + 6.55, 1.7, 2.6, 0.12, 'cam_serit', rgb('dfe8ea'))
    for s in (1, -1):
        m.cubuk((x + s * 7.9, 0, z - 3), (x + s * 7.9, 27, z - 3), 0.35, renk=M.GRI)
    # isleme salonu ve ambar
    m.ekle(M.depo(30, 20, 9, rgb('c3cbbf'), krem), (x - 24, 0, z - 14))
    m.ekle(M.depo(26, 15, 7, rgb('cfc9bc'), rgb('d9d0be')), (x - 25, 0, z + 9.5))
    m.kutu(x - 25, 0, z + 17.6, 18, 0.9, 1.8, 'beton', M.BETON)
    for i in range(5):
        m.kutu(x - 32 + i * 3.5, 0.9, z + 17.6, 2.2, 1.3, 1.5, 'cadir', rgb('e9dfc2') if i % 2 else yesil)
    # urun silolari: konik celik
    for (a, b) in F['silo']:
        celik_silo(m, a, b)
    # kurutma bacalari
    for q in (-4.5, 4.5):
        m.silindir((x - 24 + q, 9, z - 14), (x - 24 + q, 21, z - 14), 1.0, 0.85, 10, renk=rgb('c9cdd0'))
        m.silindir((x - 24 + q, 19, z - 14), (x - 24 + q, 20.4, z - 14), 1.02, 1.0, 10, renk=yesil)
    # tahil galerisi: silo kulesinden degirmene; yem galerisi: urun silolarindan dolum agzina
    galeri(m, [v3(*p) for p in F['gelis']], yesil)
    galeri(m, [v3(*p) for p in F['gidis']], yesil)
    for (a, h, b) in F['ayak']:
        for s in (1, -1):
            m.cubuk((a + s * 1.6, 0, b), (a + s * 1.0, h, b), 0.36, renk=koyu)
        m.cubuk((a - 1.4, h * 0.5, b), (a + 1.4, h * 0.5, b), 0.24, renk=koyu)
    m.ekle(M.kantar_kulubesi(), (-36, 0, -203), 0)
    for (a, b) in ((-33, -247), (-133, -201)):
        projektor_koy(m, a, b, 20)
    for a in (-100, -70, -45):
        lamba_koy(m, a, -249, 270)
    ayrinti.fabrika(m, F)
    return m


def celik_silo(m, x, z, r=4.2, h=15.0):
    for i in range(6):
        a = i * math.pi / 3
        m.cubuk((x + r * 0.9 * math.cos(a), 0, z + r * 0.9 * math.sin(a)), (x + r * 0.9 * math.cos(a), 5, z + r * 0.9 * math.sin(a)), 0.36, renk=M.GRI)
    m.silindir((x, 2.6, z), (x, 5.2, z), 0.7, r, 16, 'metal', rgb('c9cfd2'), ust=False)
    m.silindir((x, 5.2, z), (x, h, z), r, r, 16, 'metal', rgb('d9dee0'), ust=False)
    m.silindir((x, h * 0.72, z), (x, h * 0.72 + 1.2, z), r + 0.05, r + 0.05, 16, renk=rgb('4f8a5b'), ust=False)
    m.silindir((x, h, z), (x, h + 2.2, z), r + 0.15, 0.7, 16, 'metal', rgb('c9cfd2'))
    m.silindir((x, h + 2.0, z), (x, h + 3.0, z), 0.8, 0.8, 8, renk=rgb('4f8a5b'))


def yuz(m, q, dis, bolge='duz', renk=(1, 1, 1), nu=1, nv=1):
    """Dortgeni disariya (dis yonune) bakacak sirada ekler."""
    n = np.cross(np.subtract(q[1], q[0]), np.subtract(q[3], q[0]))
    m.dortgen(*(q if np.dot(n, dis) > 0 else (q[1], q[0], q[3], q[2])), bolge, renk, nu, nv)


def galeri(m, nk, renk):
    """Kapali bant ya da yolcu galerisi; noktalar taban ekseni."""
    for A, B in zip(nk[:-1], nk[1:]):
        d = B - A
        L = float(np.linalg.norm(d))
        d = d / L
        y = np.array([d[2], 0, -d[0]])
        y = y / np.linalg.norm(y) * 1.35
        u = v3(0, 2.3, 0)
        n = max(1, int(L / 5))
        A, B = A - d * 0.6, B + d * 0.6
        for s in (1, -1):
            yuz(m, (A + y * s, B + y * s, B + y * s + u, A + y * s + u), y * s, 'panel', rgb('e6ddca'), n, 1)
            yuz(m, (A + y * s * 1.03 + u * 0.36, B + y * s * 1.03 + u * 0.36, B + y * s * 1.03 + u * 0.66, A + y * s * 1.03 + u * 0.66), y * s, 'duz', renk)
        yuz(m, (A + y * 1.12 + u, B + y * 1.12 + u, B - y * 1.12 + u, A - y * 1.12 + u), u, 'sac', renk, n, 1)
        yuz(m, (B + y, A + y, A - y, B - y), -u, 'izgara', M.GRI, n, 1)
        for P, w in ((A, -d), (B, d)):
            yuz(m, (P - y, P + y, P + y + u, P - y + u), w, 'panel', rgb('dfd7c6'))


def bolge_yolcu():
    """Yolcu terminali: salon, on alan, dolasim yolu ve kruvaziyer iskelesi. Ek yapilar (yolcu.glb) gelistikce gorunur."""
    bolge('yolcu')
    m = Ag()
    Y = H['yolcu']
    x, z = Y['salon']
    ak, mavi, cam = rgb('f4f1ea'), rgb('2a7fa8'), rgb('dfe8ea')
    en, uz = 20.0, 30.0
    # salon: cam cephe, kivrik beyaz cati
    m.kutu(x, 0, z, en, 1.0, uz, 'beton', rgb('cfc8b8'))
    m.kutu(x, 1.0, z, en - 1, 6.4, uz - 1, 'cam_serit', cam, doseme=(4.0, 3.2))
    n = 12
    for i in range(n):
        a0, a1 = math.pi * i / n, math.pi * (i + 1) / n
        p = lambda a, r=0.0: (x - (en / 2 + 1.6 - r) * math.cos(a), 7.2 + (4.4 - r) * math.sin(a))
        (u0, h0), (u1, h1) = p(a0), p(a1)
        z0, z1 = z - uz / 2 - 1.4, z + uz / 2 + 1.4
        r = (u0 + u1 - 2 * x, h0 + h1 - 14.4, 0)
        yuz(m, ((u0, h0, z1), (u1, h1, z1), (u1, h1, z0), (u0, h0, z0)), r, 'duz', ak if i not in (2, 9) else mavi, 1, 6)
        (v0, k0), (v1, k1) = p(a0, 0.5), p(a1, 0.5)
        yuz(m, ((v1, k1, z1), (v0, k0, z1), (v0, k0, z0), (v1, k1, z0)), (-r[0], -r[1], 0), 'duz', rgb('d8d2c4'), 1, 6)
        for zz, w in ((z1, 1), (z0, -1)):
            yuz(m, ((v0, k0, zz), (v1, k1, zz), (u1, h1, zz), (u0, h0, zz)), (0, 0, w), 'duz', ak)
            c = zz - w * 1.9
            t = [np.array(q, float) for q in ((x, 7.2, c), (v1, k1, c), (v0, k0, c))]
            if np.cross(t[1] - t[0], t[2] - t[0])[2] * w < 0:
                t = [t[0], t[2], t[1]]
            m.ucgen_ekle(*t, cam, 'cam_serit')
    # saat kulesi gibi incecik yolcu kulesi
    m.kutu(x - 12.5, 0, z + 12, 3.0, 15, 3.0, 'panel', ak, ust='duz', ust_renk=mavi)
    m.kutu(x - 12.5, 11, z + 12, 3.2, 2.2, 3.2, 'duz', mavi)
    # giris sacagi ve bekleme yolu
    m.kutu(x - en / 2 - 2.0, 4.2, z - 4, 4.0, 0.35, 16, 'duz', mavi, alt=True)
    for q in (-11, 3):
        m.cubuk((x - en / 2 - 3.6, 0, z + q), (x - en / 2 - 3.6, 4.2, z + q), 0.3, renk=M.BEYAZ)
    for q in (-10, -6, -2, 2):
        m.kutu(x - en / 2 - 2.2, 0, z + q, 0.7, 0.5, 2.2, 'ahsap', rgb('b98a55'))
    # iskele: kaziklar ustunde uzun platform
    x0, z0, x1, z1 = Y['iskele']
    mx, L = (x0 + x1) / 2, z1 - z0
    m.kutu(mx, -0.75, (z0 + z1) / 2, x1 - x0, 0.95, L, 'beton', rgb('c9c1b0'), alt=True)
    m.kutu(mx, 0.2, (z0 + z1) / 2, 4.4, 0.06, L - 2, 'duz', rgb('b98a55'))
    for zz in np.arange(z1 - 8, z0, -11):
        for xx in (x0 + 1, x1 - 1):
            m.silindir((xx, -5, zz), (xx, -0.7, zz), 0.55, 0.55, 8, renk=rgb('8f8676'), ust=False)
    for zz in np.arange(z1 - 22, z0 + 3, -11):
        m.kutu(x1 + 0.35, -2.0, zz, 0.7, 1.9, 1.7, 'lastik')
        M.baba(m, x1 - 0.9, zz + 5)
    m.korkuluk([(x0 + 0.3, 0.2, z1), (x0 + 0.3, 0.2, z0 + 0.3), (x1 - 0.3, 0.2, z0 + 0.3)], 1.1, M.BEYAZ, 5.0, 0.1)
    for zz in np.arange(z1 - 14, z0 + 5, -26):
        lamba_koy(m, x0 + 1.2, zz, 0, yuk=7.0)
    # kapali yolcu koprusu: salondan gemi kapisina
    galeri(m, [v3(mx + 1.5, 4.4, z - uz / 2), v3(mx + 1.5, 4.4, Y['kopru_z'])], mavi)
    for zz in np.arange(z - uz / 2 - 8, Y['kopru_z'], -12):
        for s in (1, -1):
            m.cubuk((mx + 1.5 + s, 0, zz), (mx + 1.5 + s, 4.4, zz), 0.3, renk=M.BEYAZ)
    # on alan: palmiyeler, bayraklar, taksi duragi
    rng = np.random.default_rng(31)
    for q in Y['agac']:
        m.ekle(agac(rng, 0) if T['agac'] == 'cam' else M.palmiye(rng), (q[0], 0, q[1]), rng.random() * 360, 1.0)
    for i, c in enumerate((mavi, M.BEYAZ, rgb('e8622a'))):
        a, b = x - 12.5, z + 17 + i * 3.6
        m.cubuk((a, 0, b), (a, 8.5, b), 0.16, renk=M.BEYAZ)
        m.kutu(a, 6.9, b + 1.1, 0.08, 1.3, 2.0, 'duz', c)
    for (a, b) in Y['lamba']:
        lamba_koy(m, a, b, 180, yuk=7.5)
    projektor_koy(m, 389, -243, 18)
    return m


def ek_yapilar():
    """Gelistirmeyle eklenen yapilar: (fabrika.glb parcalari, yolcu.glb parcalari); yerleri dunya konumunda."""
    F, Y = H['fabrika'], H['yolcu']
    f1, f2, f3 = Ag(), Ag(), Ag()
    yesil = rgb('4f8a5b')
    x, z = F['kule']
    for (a, b) in F['silo_ek'][:2]:
        celik_silo(f1, a, b)
    for (a, b) in F['silo_ek'][2:]:
        celik_silo(f2, a, b, h=18.0)
    f2.kutu(x, 0, z - 11.6, 15, 21, 10, 'panel', rgb('ece4d2'), ust='bitum', ust_renk=rgb('b8b1a4'))
    f2.kutu(x, 19.4, z - 11.6, 15.3, 0.9, 10.3, 'duz', yesil)
    # paketleme hatti
    f3.kutu(x - 48, 0, z - 14, 14, 8, 18, 'panel', rgb('e9e2d3'), ust='sac', ust_renk=rgb('e0a23a'))
    f3.kutu(x - 48, 5.2, z - 14, 14.3, 1.1, 18.3, 'duz', rgb('e0a23a'))
    for i in range(5):
        for j in range(2):
            f3.kutu(x - 43.5 + j * 2.3, 0, z + 1.0 + i * 2.6, 1.6, 1.4, 1.6, 'cadir', (rgb('e9dfc2'), rgb('e0a23a'), yesil)[(i + j) % 3])
    cuval = Ag()
    ayrinti.fabrika_ek(f1, f2, f3, cuval, F)
    a, b = Y['salon']
    ak, mavi = rgb('f4f1ea'), rgb('2a7fa8')
    y1, y2, c1, c2 = Ag(), Ag(), Ag(), Ag()
    # ikinci salon kanadi
    y1.kutu(a, 0, b + 21.4, 18, 7.2, 12, 'cam_serit', rgb('dfe8ea'), doseme=(4.0, 3.2), ust='duz', ust_renk=ak)
    y1.kutu(a, 7.2, b + 21.4, 19.4, 0.8, 13.0, 'duz', mavi)
    # iskele ustu cam yolcu tuneli ve ikinci kopru ayagi
    ix0, iz0, ix1, iz1 = Y['iskele']
    mx = (ix0 + ix1) / 2 + 1.5
    galeri(y2, [v3(mx, 4.4, Y['kopru_z']), v3(mx, 4.4, Y['kopru_z'] - 52)], mavi)
    for zz in np.arange(Y['kopru_z'] - 8, Y['kopru_z'] - 52, -12):
        for s in (1, -1):
            y2.cubuk((mx + s, 0, zz), (mx + s, 4.4, zz), 0.3, renk=M.BEYAZ)
    # carsi: renkli dukkanlar, sonra seyir terasi ve donme dolap
    for i, r in enumerate(('d9694f', 'e0a23a', '3f8f86', '7a62a8')):
        p, q = Y['dukkan'][i]
        c1.kutu(p, 0, q, 5.0, 3.6, 4.4, 'pencere_tek', rgb('f0e7d6'), ust='duz', ust_renk=rgb(r))
        c1.kutu(p - 3.1, 2.7, q, 1.4, 0.18, 4.2, 'cadir', rgb(r), alt=True)
    p, q = Y['dolap']
    c2.cubuk((p, 0, q - 2.6), (p, 13, q), 0.5, renk=M.BEYAZ)
    c2.cubuk((p, 0, q + 2.6), (p, 13, q), 0.5, renk=M.BEYAZ)
    k = 16
    for i in range(k):
        u0, u1 = 2 * math.pi * i / k, 2 * math.pi * (i + 1) / k
        P = lambda u, r, dz=0: (p + r * math.cos(u), 13 + r * math.sin(u), q + dz)
        for dz in (-0.8, 0.8):
            c2.cubuk(P(u0, 10.5, dz), P(u1, 10.5, dz), 0.26, renk=mavi, uc=False)
        c2.cubuk(P(u0, 0.4), P(u0, 10.5), 0.12, renk=M.BEYAZ, uc=False)
        if i % 2 == 0:
            g = P(u0, 10.5)
            c2.kutu(g[0], g[1] - 2.2, g[2], 1.7, 1.8, 1.7, 'kabin_cam', rgb(('d9694f', 'e0a23a', '3f8f86', '7a62a8')[(i // 2) % 4]), alt=True)
    return [('ek_0', f1), ('ek_1', f2), ('ek_2', f3), ('cuval', cuval)], [('salon_0', y1), ('salon_1', y2), ('carsi_0', c1), ('carsi_1', c2)]


def bos_arsa(ad):
    """Kilitli bolgenin cit, tabela ve otlardan olusan hali."""
    r2 = np.random.default_rng(len(ad) * 11 + 5)
    bolge('bos_' + ad)
    b = BOLGELER[ad]
    m = Ag()
    for q in b['alan'][:1]:
        x0, z0, x1, z1 = q
        x0, z0, x1, z1 = x0 + 0.6, z0 + 0.6, x1 - 0.6, z1 - 0.6
        if ad != 'demiryolu':
            kap = 9.0
            hat = {'konteyner': [[(x0, z0), (x1, z0), (x1, 26.4)], [(x1, 35.2), (x1, z1), (x0, z1), (x0, 35.2)], [(x0, 26.4), (x0, z0)]],
                   'sivi': [[(-118.3, -45.6), (-140.4, -45.6), (-140.4, -126.4), (-62.1, -126.4), (-62.1, -45.6), (-64, -45.6), (-64, -18.5), (-107, -18.5)],
                            [(-117, -18.5), (-118.3, -18.5), (-118.3, -45.6)]],
                   'rihtim2': [[(x0, z1), (x0, z0), (x1, z0), (x1, z1), (270 + kap, z1)], [(270, z1), (x0, z1)]]}.get(
                ad, [[(x0 + kap, z1), (x0, z1), (x0, z0), (x1, z0), (x1, z1), (x0 + 2 * kap, z1)]])
            for h in hat:
                m.korkuluk([(a, 0, c) for a, c in h], 1.7, rgb('d9b13c'), 5.0, 0.13)
        n = int((x1 - x0) * (z1 - z0) / (260 if ad != 'demiryolu' else 120))
        for i in range(n):
            x, z = x0 + 2 + r2.random() * (x1 - x0 - 4), z0 + 2 + r2.random() * (z1 - z0 - 4)
            if ad == 'demiryolu' and min(abs(x + 38), abs(x - 112), abs(x - 190)) < 9:
                continue
            u = r2.random()
            if u < 0.62:
                m.ekle(M.cali(r2), (x, 0, z), r2.random() * 360)
            elif u < 0.80:
                m.ekle(M.kaya(r2, 0.5 + r2.random() * 0.9), (x, -0.1, z), r2.random() * 360, boya=(1.0, 0.88, 0.7))
            elif u < 0.92 and ad != 'demiryolu':
                m.cubuk((x, 0, z), (x, 1.5, z), 0.14, renk=rgb('d8c8a4'))
                m.kutu(x, 1.3, z, 0.3, 0.35, 0.3, 'duz', M.TURUNCU)
        if ad in ('konteyner', 'derin_su', 'rihtim2', 'ihracat'):
            for i in range(3 if ad == 'konteyner' else 2):
                m.ekle(M.toprak_yigini(r2, 3.5 + r2.random() * 2.5, 1.8 + r2.random()), (x0 + (x1 - x0) * (0.55 + 0.13 * i), 0, z0 + (z1 - z0) * (0.2 + 0.06 * i)))
        if ad == 'konteyner':
            for (x, z) in ((60, 90), (66, 93), (188, 88), (194, 14)):
                m.ekle(agac(r2, int(r2.integers(2))), (x, 0, z), r2.random() * 360, 1.15)
    if 'tabela' in b:
        x, z = b['tabela']
        m.ekle(M.tabela(), (x, 0, z), (L_TANIM['kamera']['yon'] - YER.get(blok(x, z), (0, 0, 0))[2]) if YER else T.get('yon', 45))
        projektor_koy(m, x - 7, z - 3, 13)
    return m


def gemi_genel():
    m = Ag()
    m.ekle(M.dokme_gemi(rgb('33546d'), rgb('8b9a8c'), kapali=True, baca=rgb('d8a23a')), (K1 + 9.2, SU + 0.2, -222), 0, (0.82, 0.86, 0.72))
    return m


def boru(m, noktalar, y=1.1, ayak=True, renkler=None, ara=0.75):
    """Yan yana uc boru; noktalar (x, z). Duz ve dik acili gider."""
    renkler = renkler or (rgb('d9b13c'), rgb('8a4a22'), rgb('3fae9c'))
    for (x0, z0), (x1, z1) in zip(noktalar[:-1], noktalar[1:]):
        L = math.hypot(x1 - x0, z1 - z0)
        dx, dz = (x1 - x0) / L, (z1 - z0) / L
        for i, r in enumerate(renkler):
            o = (i - 1) * ara
            uz = 0.36
            m.silindir((x0 - dz * o - dx * uz, y, z0 + dx * o - dz * uz), (x1 - dz * o + dx * uz, y, z1 + dx * o + dz * uz), 0.27, 0.27, 7, renk=r, alt=True, ust_renk=r)
        if ayak:
            n = max(1, int(L / 6))
            for k in range(n):
                t = (k + 0.5) * L / n
                m.kutu(x0 + dx * t, 0, z0 + dz * t, 2.4 if abs(dz) > 0.5 else 0.3, y - 0.27, 0.3 if abs(dz) > 0.5 else 2.4, 'beton', M.BETON)


def bolge_sivi():
    """Sivi terminalinin sabit donanimi. Tanklar, pompa, kollar ve dolum koprusu oyunda ayrica cizilir."""
    bolge('sivi')
    S = H['sivi']
    m = Ag()
    for z in np.arange(-212, -84, 11):
        M.baba(m, -148.6, z)
        m.kutu(-150.35, -2.2, z + 4, 0.7, 1.9, 1.7, 'lastik')
    for z in S['kol_z']:
        m.ekle(M.kol_taban(), (S['kol_x'], 0, z))
    # iskele giris merdiveni kulesi
    m.kafes((-147.4, 0, -154), (-147.4, 8.5, -154), 2.0, 2.0, 4, M.SARI, 0.16, 0.1)
    m.kutu(-147.4, 8.5, -154, 2.4, 0.2, 2.4, 'izgara', M.GRI)
    # ana boru hatti: iskele, tank arasi, dolum koprusu
    boru(m, [(-144.2, -149), (-144.2, -128.6), (-119, -128.6), (-119, -58), (-123.4, -58)])
    boru(m, [(-119, -86.2), (-91.5, -86.2), (-91.5, -62)])
    for (x, z) in S['tank']:
        k = -1 if x < -119 else 1
        m.silindir((-119 + k * 0.6, 1.1, z + 2.6), (x - k * 7.6, 1.1, z + 2.6), 0.3, 0.3, 7, renk=M.CELIK)
        m.silindir((-119 + k * 1.5 - 0.09, 1.9, z + 2.6), (-119 + k * 1.5 + 0.09, 1.9, z + 2.6), 0.5, 0.5, 10, renk=M.KIRMIZI, alt=True)
        m.cubuk((-119 + k * 1.5, 1.1, z + 2.6), (-119 + k * 1.5, 1.9, z + 2.6), 0.14, renk=M.KOYU)
    # tasma seddi
    sed = [(-139.4, -125.8), (-120.8, -125.8), (-117.2, -125.8), (-117.2, -107.0), (-98.0, -107.0), (-98.0, -88.4)]
    sed2 = [(-98.0, -84.0), (-98.0, -45.8), (-139.4, -45.8), (-139.4, -125.8)]
    for l in (sed, sed2):
        for a, b in zip(l[:-1], l[1:]):
            if a == (-120.8, -125.8):
                continue
            m.cubuk((a[0], 0.4, a[1]), (b[0], 0.4, b[1]), 0.4, 0.8, rgb('d5cbb8'), 'beton')
    # kumanda odasi
    M.ofis(6, 2, 8.4, rgb('eee8db'), 'cam_serit', m=m, x=-94.6, z=-54)
    m.kutu(-94.6, 6.8, -54, 6.4, 0.4, 8.8, 'duz', rgb('2f74b8'))
    for x in (-95.6, -93.6):
        m.kutu(x, 7.2, -52, 1.2, 0.8, 1.2, 'panel', M.BEYAZ)
    # kapi ve yangin toplari
    m.ekle(M.kapi_kopru(5.1), (-112, 0, -24.0))
    for (x, z) in ((-139.4, -106), (-98.0, -68)):
        m.cubuk((x, 0.8, z), (x, 2.2, z), 0.2, renk=M.KIRMIZI)
        m.cubuk((x, 2.2, z), (x + (1.2 if x < -100 else -1.2), 2.7, z), 0.24, renk=M.KIRMIZI)
    for (x, z) in ((-76, -70), (-142.4, -47)):
        projektor_koy(m, x, z)
    for z in (-94, -52):
        lamba_koy(m, -63.6, z, 180)
    for i in range(4):
        m.silindir((-76 + (i % 2) * 1.2, 0, -84 + (i // 2) * 1.2), (-76 + (i % 2) * 1.2, 1.1, -84 + (i // 2) * 1.2), 0.45, 0.45, 8, renk=(M.MAVI, M.KIRMIZI, rgb('3fae9c'), M.SARI)[i])
    return m


def bolge_konteyner():
    """Terminalin sabit donanimi. Vincler, araclar ve kutular oyunda ayrica cizilir."""
    bolge('konteyner')
    m = Ag()
    for x in np.arange(K1 + 6, K2 - 3, 9.5):
        M.usturmaca(m, x, 0, 'z')
        M.baba(m, x + 4, 1.6)
    for x in np.arange(20, 200, 30):
        lamba_koy(m, x, 26.3, 90)
    for (x, z) in ((5, 58), (203, 40), (5, 94), (204, 97)):
        projektor_koy(m, x, z)
    # terminal ofisi, atolye ve kapilar
    M.ofis(10, 3, 12, rgb('eee8db'), 'cam_serit', m=m, x=202, z=64)
    m.kutu(202, 10.2, 64, 10.4, 0.5, 12.4, 'duz', rgb('2f74b8'))
    m.ekle(M.kapi_kopru(), (_ty[0][0], 0, 98.0), 0)
    m.ekle(M.kapi_kopru(), (_ty[5][0], 0, 98.0), 0)
    # gelistirmeyle eklenen parcalar kademe.glb icindedir (ayrinti.py)
    # yukleme bekleyen bos yayicilar ve takozlar
    for x in (196, 199.5):
        m.ekle(M.yayici(), (x, 0.3, 48), 90)
    return m


def gemi_konteyner():
    rng = np.random.default_rng(13)
    m = Ag()
    m.ekle(M.konteyner_gemisi(rng), (98, SU, -13.4), 90)
    return m


def demiryolu():
    """Raylar, istasyon ve sivi boru koprusu. Katarlar, dolum raflari ve ray vinci oyunda cizilir."""
    bolge('demiryolu')
    rng = np.random.default_rng(14)
    m = Ag()
    travers = Ag()
    D = H['demiryolu']
    for z in D['ray_z'].values():
        for s in (0.75, -0.75):
            m.cubuk((-900, 0.16, z + s), (330, 0.16, z + s), 0.14, 0.2, rgb('8b8379'), nv=20, uc=False)
        for x in np.arange(-330, 330, 2.6):
            if min(abs(x + 38) - 7.5, abs(x + 112) - 4.4) < 0.6:
                continue
            travers.dortgen((x - .5, 0.03, z + 1.35), (x + .5, 0.03, z + 1.35), (x + .5, 0.03, z - 1.35), (x - .5, 0.03, z - 1.35), 'ahsap', rgb('6f5c4b'))
        # hemzemin gecit kaplamasi
        for x, w in ((-38, 15), (-112, 8.8)):
            for o, g in ((0, 1.24), (1.45, 1.1), (-1.45, 1.1)):
                m.kutu(x, 0, z + o, w, 0.12, g, 'ahsap', rgb('5b524a'))
    m.ekle(travers)
    # ray vincinin yurume raylari
    for z in D['vinc']['z_ayak']:
        m.cubuk((-25, 0.14, z), (107, 0.14, z), 0.3, 0.24, rgb('7d776e'), nv=8)
        for x in (-25.4, 107.4):
            m.kutu(x, 0, z, 0.8, 1.2, 0.8, 'tehlike')
    # yan hatta bekleyen vagonlar
    renk = [rgb('8c4a38'), rgb('c18a34'), rgb('5c7a86'), rgb('9d3f34')]
    for i in range(3):
        m.ekle(M.vagon(renk[i]), (134 + i * 14.6, 0.2, 117.5), 90)
    for i in range(5):
        m.ekle(M.vagon(renk[(i + 1) % 4]), (-96 + i * 0.0 + (i - 0) * 0.0 - 150 - i * 14.6, 0.2, 117.5), 90)
    # tank sahasindan gelen borular: yolun ustunden kopruyle gecer
    boru(m, [(-137.2, -47.5), (-141, -47.5), (-141, -20)], ara=0.6)
    boru(m, [(-141, -8), (-141, 101.7)], ara=0.6)
    boru(m, [(-141, -20), (-141, -8)], y=6.0, ayak=False, ara=0.6)
    for z in (-20, -8):
        boru_dik = [(-141 + o * 0.6, z) for o in (-1, 0, 1)]
        for (x, zz), r in zip(boru_dik, (rgb('3fae9c'), rgb('8a4a22'), rgb('d9b13c'))):
            m.silindir((x, 0.9, zz), (x, 6.2, zz), 0.27, 0.27, 7, renk=r)
        for x in (-143, -139):
            m.cubuk((x, 0, z), (x, 6.6, z), 0.36, renk=M.GRI, bolge='metal')
        m.cubuk((-143, 5.5, z), (-139, 5.5, z), 0.36, renk=M.GRI)
    for i, r in enumerate((rgb('d9b13c'), rgb('8a4a22'), rgb('3fae9c'))):
        m.silindir((-141 + (1 - i) * 0.6, 0.9, 101.9 - i * 0.1), (-141 + (1 - i) * 0.6, 5.7, 101.9 - i * 0.1), 0.27, 0.27, 7, renk=r)
    # istasyon binasi ve gecit kulubeleri
    M.ofis(14, 2, 6.0, rgb('e9dfc8'), 'pencere_tek', m=m, x=-66, z=126.6)
    m.kutu(-66, 7.0, 126.6, 15.4, 0.5, 7.4, 'duz', rgb('b8503c'))
    m.kutu(-66, 0, 122.8, 34, 0.5, 1.6, 'beton', M.BETON)
    for (x, z) in ((-27.6, 125.2), (-105.0, 125.2)):
        m.kutu(x, 0, z, 2.0, 2.6, 2.0, 'kabin_cam', rgb('ece6d8'), ust_renk=rgb('b8503c'))
    for (x, z) in ((-29.0, 123.6), (-46.8, 99.6), (-106.6, 123.6), (-117.4, 99.6)):
        m.cubuk((x, 0, z), (x, 3.6, z), 0.18, renk=M.BEYAZ)
        m.cubuk((x - 0.7, 3.0, z), (x + 0.7, 3.9, z), 0.2, renk=M.KIRMIZI)
        m.cubuk((x - 0.7, 3.9, z), (x + 0.7, 3.0, z), 0.2, renk=M.BEYAZ)
    for x in (*np.arange(-4, 104, 42), *np.arange(-318, -128, 38)):
        lamba_koy(m, x, 124.5, 90)
    return m


def bolge_rihtim2():
    """Dogu rihtimi: raylar, depolar, kantarlar. Donen vinc ve huni oyunda ayrica cizilir."""
    bolge('rihtim2')
    m = Ag()
    for z in np.arange(-124, -6, 9.5):
        m.kutu(K2 - 0.4, -2.2, z, 0.7, 1.9, 1.7, 'lastik')
        M.baba(m, K2 + 1.6, z + 4)
    m.ekle(M.depo(58, 26, 8, rgb('cfc9bc'), rgb('d9d0be')), (274, 0, -92), 90)
    m.ekle(M.depo(40, 24, 7, rgb('b8b3a8'), rgb('d5cbb8'), 'sac_pasli'), (273, 0, -34), 90)
    k = H['kamyon_yolu_2']
    m.ekle(M.kantar(), (k['kantar_giris'][0], 0, k['kantar_giris'][1]))
    m.ekle(M.kantar(), (k['kantar_cikis'][0], 0, k['kantar_cikis'][1]))
    m.ekle(M.kantar_kulubesi(), (240.6, 0, k['kantar_cikis'][1]))
    # genis rihtimin donanimi
    m.ekle(M.kantar_kulubesi(), (227.4, 0, -44), 90)
    for (x, z, y) in ((220, -26, 10), (227.5, -98, 190)):
        m.ekle(M.forklift(), (x, 0, z), y)
    for (z0, n) in ((-114, 4), (-32, 4)):
        for i in range(n):
            for j in range(2):
                m.kutu(226.6 + j * 1.9, 0, z0 + i * 1.9, 1.6, 1.25 + 0.15 * ((i + j) % 2), 1.6, 'cadir', M.BEYAZ)
    for z in np.arange(-116, -8, 16):
        m.kutu(215.4, 0, z, 0.55, 0.85, 3.2, 'tehlike')
    # celik rulo, torba ve kereste yiginlari
    r2 = np.random.default_rng(21)
    for i in range(9):
        for j in range(4):
            m.silindir((296 + j * 2.6, 1.0, -118 + i * 2.6), (298 + j * 2.6, 1.0, -118 + i * 2.6), 1.0, 1.0, 8, renk=rgb('9aa3aa'), alt=True)
    for i in range(18):
        m.kutu(297 + (i % 3) * 3.0, 0, -76 + (i // 3) * 3.2, 2.4, 1.3 + r2.random(), 2.6, 'ahsap', rgb('d6a65e'))
    for i in range(6):
        c = Ag()
        c.ekle(M.cekici([M.BEYAZ, M.SARI, M.KIRMIZI, M.MAVI][i % 4]))
        c.ekle(M.dorse_konteyner(M.BEYAZ if i % 2 else M.KONT_RENK[i]))
        m.ekle(c, (296 + i * 4.3, 0, -18), 180)
    for (x, z) in ((228.5, -122), (258, 2), (326, -60)):
        projektor_koy(m, x, z)
    for z in np.arange(-100, 20, 30):
        lamba_koy(m, 243, z, 0, cift=True)
    return m


def bolge_idare():
    """Liman idaresi, kapi, otopark ve komsu ambarlar: bastan beri var."""
    bolge('dokme')
    rng = np.random.default_rng(17)
    m = Ag()
    kz = Ag()
    kz.ekle(M.depo(46, 30, 7, rgb('c6c1b5'), rgb('d5cbb8'), bol=2), (315, 0, -160), 90)
    kz.ekle(M.depo(40, 22, 7, rgb('d3cdc0'), rgb('d5cbb8')), (316, 0, -224), 90)
    m.ekle(tasi_ag(kz, 'derin'))
    m.ekle(M.idare_binasi(), (232, 0, 84), 180)
    m.ekle(M.giris_kapisi(5), (296, 0, 82), 90)
    # otoparktaki arabalar oyunda cizilir: aksam eve gider, sabah doner (harita.json personel)
    for i in range(8):
        c = Ag()
        c.ekle(M.cekici([M.BEYAZ, M.SARI, M.KIRMIZI, M.MAVI][i % 4]))
        c.ekle(M.dorse_konteyner(M.BEYAZ if i % 2 else M.KONT_RENK[i]))
        m.ekle(c, (252 + i * 4.3, 0, 122), 180)
    for (x, z) in ((330 if not YER else 322, 60), (300, 140), (212, 60)):
        projektor_koy(m, x, z)
    for i in range(16):
        m.ekle(agac(rng, i % 2), (209 + (i % 8) * 4.6, 0, 102 + (i // 8) * 6))
    return m




def sehir():
    bolge('dokme')
    rng = np.random.default_rng(42)
    bati, guney, guney2 = Ag(), Ag(), Ag()
    # yarimadanin guneybatisi: ambarlar ve ofisler
    bati.ekle(M.depo(52, 34, 7.5, rgb('c9c4b8'), rgb('d6ccb9'), bol=2), (-82 + (3 if YER else 0), 0, 14 + (4 if YER else 0)))
    bati.ekle(M.depo(46, 17, 7, rgb('bdb7ab'), rgb('d6ccb9'), 'sac_pasli'), (-82, 0, 48))
    bati.ekle(M.depo(46, 17, 7, rgb('d2cdc2'), rgb('d6ccb9')), (-82, 0, 72))
    bati.ekle(M.ofis(24, 4, 12, rgb('eee8db'), 'cam_serit'), (-129 if YER else -128, 0, 14 if YER else 4), 90)
    bati.ekle(M.ofis(18, 6, 13, rgb('e9e2d3')), (-130, 0, 34), 90)
    bati.ekle(M.ofis(26, 3, 13, rgb('f0e7d6'), 'ofis'), (-131, 0, 68), 90)
    arabalar = []
    # dogu yani da ayni yerlestirici ile kurulur; yapilar en yakin sokaga doner
    sokak = unary_union([yol_ana[1], arka_cadde, *sokaklar, *[LineString([(x, 158), (x, 222)]) for x in (-112, -38, 112, 190, 342)]])
    dolu_yol = unary_union([yol.buffer(2.6), *[dik(x - y - 3, 210, x + y + 3, 226) for x, y in TUNEL], dik(RAMPA[0] - 8, RAMPA[2] - 5, RAMPA[1] + 9, 226), MEYDAN.buffer(1), *[q.buffer(2.2) for q in BAHCE]])
    ada = dik(-556, 167.5, 676, 222.2).difference(dolu_yol).buffer(-0.4)
    PARK = [Polygon([(75, 170), (105, 170), (105, 196), (72, 198)]), dik(-300, 172, -262, 196), dik(496, 172, 550, 194)]
    ada = ada.difference(unary_union(PARK))
    yapi = []            # yerlesmis izler

    def iz(x, z, w, d, yaw):
        c, sn = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
        return Polygon([(x + i * w / 2 * c + j * d / 2 * sn, z - i * w / 2 * sn + j * d / 2 * c) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))])

    def yonel(x, z, hat):
        q = hat.interpolate(hat.project(Point(x, z)))
        return math.degrees(math.atan2(q.x - x, q.y - z)), hat.distance(Point(x, z))

    def yerlestir(bolgem, hat, adet, sec, ara=2.2, uzak=40.0, sap=5.0):
        """Rastgele yer dener; buyukten kucuge. sec(x, z, tur) -> (en, derinlik, kur(tip) -> Ag)."""
        x0, z0, x1, z1 = bolgem.bounds
        for tur in range(3):
            for _ in range(adet):
                x, z = x0 + rng.random() * (x1 - x0), z0 + rng.random() * (z1 - z0)
                if not bolgem.contains(Point(x, z)):
                    continue
                w, d, kur = sec(x, z, tur)
                yaw, u = yonel(x, z, hat)
                if u > uzak:
                    continue
                yaw += rng.normal() * sap
                q = iz(x, z, w, d, yaw)
                if not bolgem.contains(q) or any(abs(o.centroid.x - x) < 34 and q.distance(o) < ara for o in yapi):
                    continue
                yapi.append(q)
                (guney if x < 30 else guney2).ekle(kur(int(rng.integers(100))), (x, 0, z), yaw)

    def merkez(x):
        """1: carsi, 0: kenar mahalle"""
        return max(math.exp(-((x - 40) / 150.0) ** 2), 0.55 * math.exp(-((x + 200) / 70.0) ** 2), 0.5 * math.exp(-((x - 400) / 60.0) ** 2))

    def sec(x, z, tur):
        k = merkez(x) * (0.7 + 0.6 * rng.random())
        if T['sehir'] == 'gokdelen':
            if tur == 0 and k > 0.35:
                w = 13 + rng.random() * 6
                return w + 3, w + 1, lambda t: M.gokdelen(w, int(8 + 20 * k * rng.random() + 4 * k), w - 2, t, rng)
            w, d = (12, 8.5, 7)[tur] + rng.random() * 4, (10, 8, 7)[tur] + rng.random() * 3
            return w, d, lambda t: M.konut_blok(w, max(1, int(1 + 6 * k * rng.random() + (2 if tur == 0 else 0))), d, t, rng)
        if T['sehir'] == 'ahsap':
            w, d = (11, 8.5, 6.5)[tur] + rng.random() * 3, (9, 8, 6.5)[tur] + rng.random() * 2.5
            return w, d, lambda t: M.ahsap_ev(w, int(np.clip(round(1.4 + 3.2 * k), 1, 4)), d, t, rng)
        w, d = (15, 10, 7.5)[tur] + rng.random() * (8, 5, 3)[tur], (11, 9, 7)[tur] + rng.random() * 3
        kat = int(np.clip(round(1.2 + 7.0 * k * (1.0, 0.8, 0.5)[tur]), 1, 9))
        if kat <= 2 or tur == 2:
            return w, d, lambda t: M.mustakil_ev(w, min(kat, 3), d, t, rng)
        if tur == 0 and rng.random() < 0.35:
            return w, d + 4, lambda t: M.koseli_blok(w, kat, d + 4, t, rng)
        return w, d, lambda t: M.konut_blok(w, kat, d, t, rng)

    yerlestir(ada, sokak, 6500, sec, 1.7)
    # carsi meydani: saat kulesi, cinarlar, kucuk dukkanlar
    guney.ekle(M.saat_kulesi(), (0, 0, 184), 180)
    for x, z in ((-14, 176), (11, 175), (14, 193), (-15, 189), (4, 196), (-4, 172)):
        guney.ekle(agac(rng, 0), (x, 0, z), rng.random() * 360, 1.35)
    # yol kiyisindaki iki bahceli ev: cit, agac, garaj onunde araba
    for no, (q, ex) in enumerate(zip(BAHCE, (209.2, 231.4))):
        x0, z0, x1, z1 = q.bounds
        ev = M.ahsap_ev(11, 2, 9, 7 + no * 5, rng) if T['sehir'] == 'ahsap' else M.mustakil_ev(11.5 - no, 2, 9, 3 + no * 5, rng)
        guney2.ekle(ev, (ex - 1.5, 0, 181.5), 180)
        kapi = [(ex - 1.2, z0), (x0, z0), (x0, z1), (x1, z1), (x1, z0), (x1 - 0.8, z0)]
        guney2.korkuluk([(a, 0, b) for a, b in kapi], 1.0, M.BEYAZ, 2.4, 0.1)
        for a, b, o in ((x0 + 2.5, z1 - 2.5, 1.1), (x1 - 3, z1 - 3, 0.9), (x0 + 2.2, z0 + 3, 0.7)):
            guney2.ekle(agac(rng, int(rng.integers(2))), (a, 0, b), rng.random() * 360, o)
        for a in range(3):
            guney2.ekle(M.cali(rng), (x0 + 4 + a * 2.4, 0, z0 + 1.2), rng.random() * 360)
        guney2.ekle(M.otomobil((M.KIRMIZI, rgb('55595e'))[no]), ((216.3, 238.1)[no], 0, 177), 180)
    # agaclar: parklarda koru, yapilarin arasinda tek tuk
    izler = unary_union(yapi)
    bos = unary_union([ada, *PARK]).difference(izler.buffer(1.3))
    koru = unary_union(PARK)
    say = 0
    while say < 300:
        x, z = -552 + rng.random() * 1220, 168 + rng.random() * 54
        q = Point(x, z)
        if not bos.contains(q) or (rng.random() > 0.35 and not koru.contains(q)):
            continue
        say += 1
        (guney if x < 30 else guney2).ekle(agac(rng, int(rng.integers(3)) if koru.contains(q) else int(rng.integers(2))), (x, 0, z), rng.random() * 360, 0.75 + rng.random() * 0.6)
    # sokak kenarina park etmis arabalar
    say = 0
    while say < 34:
        h = sokaklar[int(rng.integers(5, 11))] if rng.random() < 0.5 else arka_cadde
        q = h.interpolate(rng.random() * h.length)
        yaw, _ = yonel(q.x + 0.01, q.y, h)
        d = h.interpolate(h.project(q) + 1.0)
        t = np.array([d.x - q.x, d.y - q.y])
        if np.linalg.norm(t) < 0.5 or not -240 < q.x < 440:
            continue
        t /= np.linalg.norm(t)
        r = (4.2 if h is arka_cadde else 3.6) - 1.15
        x, z = q.x - t[1] * r, q.y + t[0] * r
        if any(o.distance(Point(x, z)) < 3.2 for o in arabalar) or any(abs(x - a) < 12 for a in (-112, -38, 112, 190, 342)) or z < 171:
            continue
        arabalar.append(Point(x, z))
        say += 1
        (guney if x < 30 else guney2).ekle(M.otomobil([M.KIRMIZI, M.BEYAZ, M.MAVI, rgb('55595e'), rgb('b9bcbd')][say % 5]), (x, 0, z), math.degrees(math.atan2(t[0], t[1])))
    # yol boyu agac ve lambalar
    x = -345.0
    while x < 640:
        x += 8 + rng.random() ** 2 * 22
        if abs(x + 38) > 14 and abs(x + 112) > 8 and abs(x - 342) > 12 and abs(x - 420) > 8 and abs(x - _ty[0][0]) > 8 and abs(x - _ty[5][0]) > 8:
            guney.ekle(agac(rng, int(rng.integers(2))), (x, 0, 147.2 + (rng.random() - 0.5) * 1.6), rng.random() * 360, 0.65 + rng.random() * 0.4)
    for x in np.arange(-190, 420, 34):
        x += next((8 if x >= t else -8 for t in (_ty[0][0], _ty[5][0]) if abs(x - t) < 8), 0)
        if abs(x + 38) > 14 and abs(x - 342) > 10:
            lamba_koy(guney, x, 167.5, 90)
    for z in np.arange(16 if not YER else 44, 100, 28):
        lamba_koy(bati, -47.5, z, 0)
    for z in np.arange(-34 if not YER else 6, 96, 9):
        if KORIDOR.distance(Point(-146, z)) > 8:
            bati.ekle(agac(rng, 2), (-146, 0, z), 0, 0.8)
        if z > 24:
            bati.ekle(agac(rng, 0), (-51.0, 0, z), 0, 0.7)
    # bati tarafi: kumsal arkasi yesillik ve evler
    for i in range(70):
        x, z = -160 - rng.random() * 90, -20 + rng.random() * 150
        if yol.buffer(4).contains(Point(x, z)) or 98 < z < 126 or YER and not kara_d.buffer(-9).contains(Point(x, z)):
            continue
        if KORIDOR.distance(Point(x, z)) < 10:
            continue
        bati.ekle(agac(rng, int(rng.integers(3))), (x, 0, z), rng.random() * 360, 0.9 + rng.random() * 0.5)
    for (x, z, y) in ((-172, 6, 70), (-192, 30, 118), (-174, 52, 84), (-206, 74, 40), (-178, 86, 102), (-222, 44, 150), (-200, 2, 95), (-228, 88, 20)):
        if YER and not kara_d.buffer(-9).contains(Point(x, z)):
            continue
        if KORIDOR.distance(Point(x, z)) < 15:
            z += 15 - KORIDOR.distance(Point(x, z)) if z > 50 else KORIDOR.distance(Point(x, z)) - 15
            if KORIDOR.distance(Point(x, z)) < 13.5:
                continue
        ev = M.ahsap_ev(11, 2, 9, int(rng.integers(100)), rng) if T['sehir'] == 'ahsap' else M.mustakil_ev(10 + rng.random() * 3, 2, 9, int(rng.integers(100)), rng)
        bati.ekle(ev, (x, 0, z), y)
    # dogu yani: yol ile tepe arasinda bahceli evler, sonra koruluk
    dogu = unary_union([dik(354, -156, 378, 40), dik(354, 40, 402, 104)]).difference(yol.buffer(3))
    if YER:
        dogu = dogu.intersection(kara_d.buffer(-9)).difference(liman_d.buffer(1))
        dogu = max(dogu.geoms, key=lambda g: g.area) if hasattr(dogu, 'geoms') else dogu
    yerlestir(dogu, yol_ana[2], 260, lambda x, z, tur: (lambda w, d: (w, d, (lambda t: M.ahsap_ev(w, 2, d, t, rng)) if T['sehir'] == 'ahsap' else (lambda t: M.mustakil_ev(w, 1 + int(rng.integers(2)), d, t, rng))))((13, 10.5, 9)[tur] + rng.random() * 2, 8.5 + rng.random() * 2), 6.0, 60.0, 14.0)
    ev_izi = unary_union(yapi).buffer(2.5)
    for i in range(210):
        x, z = 352 + rng.random() * (250 if i > 80 else 60), (-230 + rng.random() * 370) if i <= 80 else (64 + rng.random() * 80)
        if z < -200 and (abs(z + 220) < 6 or x > 376) or yol.buffer(4).contains(Point(x, z)) or ev_izi.contains(Point(x, z)) or YER and (not kara_d.buffer(-7).contains(Point(x, z)) or liman_d.contains(Point(x, z))):
            continue
        guney.ekle(agac(rng, int(rng.integers(3))), (x, 0, z), rng.random() * 360, 0.9 + rng.random() * 0.5)
    return bati, guney, guney2


def plan_yapilari():
    """Tasinmis limanin bos kalan dolgu alanlarindaki ambar, agac ve isiklar."""
    m = Ag()
    r2 = np.random.default_rng(91)
    AKTIF[0] = 'dokme'
    for tur, x, z, *ek in PLAN.get('yapi', []):
        if tur == 'depo':
            m.ekle(M.depo(ek[0], ek[1], 7, rgb(ek[3]), rgb('d5cbb8')), (x, 0, z), ek[2])
        elif tur == 'agac':
            for _ in range(ek[0]):
                ax, az = x + (r2.random() - .5) * ek[1], z + (r2.random() - .5) * ek[2]
                if KORIDOR.distance(Point(ax, az)) > 11:
                    m.ekle(agac(r2, int(r2.integers(2))), (ax, 0, az), r2.random() * 360, 0.8 + r2.random() * 0.5)
        elif tur == 'isik':
            m.ekle(M.projektor(22), (x, 0, z))
            sabit_isik.append([x, 21.3, z])
        elif tur == 'kutu':
            for i in range(ek[0]):
                for j in range(1 + int(r2.integers(3))):
                    m.kutu(x + i * 2.7 * ek[1], j * 2.6, z + i * 2.7 * ek[2], 2.44 if ek[1] else 6.1, 2.55, 6.1 if ek[1] else 2.44, 'metal', M.KONT_RENK[int(r2.integers(len(M.KONT_RENK)))])
    return m


sabit_isik = []            # dunya konumundaki projektorler


# ================================================================== URETIM
SONRAKI = ('gemi_genel', 'gemi_konteyner')


def pisir_ve_yaz():
    t0 = time.time()
    os.makedirs(MODEL, exist_ok=True)
    os.makedirs(DOKU, exist_ok=True)
    if LIMAN == 'ana':
        atlas.uret(os.path.join(DOKU, 'atlas.png'))
    else:
        atlas.uret(os.path.join('/tmp', 'atlas_%s.png' % LIMAN))
    parca = katmanla(katman)
    arsa = unary_union([tasi(alan(z), BLOK_BOLGE[z]) for z in BOLGELER])
    kes = lambda A: [(q.intersection(A), t, r) for q, t, r in parca]
    zemin = {'ana': zemin_agi([(q.difference(arsa), t, r) for q, t, r in parca])}
    for z in BOLGELER:
        zemin[z + '_dolu'] = zemin_agi(kes(tasi(alan(z), BLOK_BOLGE[z])))
        zemin[z + '_bos'] = tasi_ag(bos_zemin(z), BLOK_BOLGE[z])
    c_ek = []
    for x in (_ty[0][0], _ty[5][0]):
        kesik(c_ek, (x - 4.2, 101), (x - 4.2, 151), 0.2, dolu=8, bos=0.01)
        kesik(c_ek, (x + 4.2, 101), (x + 4.2, 151), 0.2, dolu=8, bos=0.01)
    c_ek = unary_union(c_ek)
    zemin['konteyner_ek'] = zemin_agi(katmanla([(tir_ek, 'asfalt', rgb('86817a')), (c_ek, 'cizgi', rgb('e9e4d8'))]))
    kiyi = kiyi_duvari()
    tep, tag = tepeler()
    # her zaman gorunen parcalar
    ana = {'bolge_dokme': bolge_dokme(), 'bolge_idare': bolge_idare(), 'dalgakiran': dalgakiran(), 'kiyi': kiyi, 'tepeler': tep, 'tepe_agaclari': tag}
    ana['dalgakiran'].ekle(baglantilar())
    if YER:
        ana['dalgakiran'].ekle(plan_yapilari())
    ana['sehir_bati'], ana['sehir_guney'], ana['sehir_guney2'] = sehir()
    # oyuncu actikca kurulanlar
    kurulu = {'bolge_rihtim2': bolge_rihtim2(), 'bolge_sivi': bolge_sivi(), 'bolge_konteyner': bolge_konteyner(), 'bolge_demiryolu': demiryolu(),
              'bolge_derin_su': bolge_derin(), 'bolge_kuzey': bolge_kuzey(), 'bolge_yolcu': bolge_yolcu(), 'bolge_ihracat': bolge_ihracat(), 'gemi_genel': gemi_genel(), 'gemi_konteyner': gemi_konteyner()}
    silo, agiz, ofis = silolar(), dolum_agizlari(), mudur_ofisi()
    fab, yol_ek = ek_yapilar()
    bos = {'bos_' + z: bos_arsa(z) for z in BOLGELER}
    su = Ag()
    su.dortgen((-900, SU, 700), (1100, SU, 700), (1100, SU, -900), (-900, SU, -900))
    print('ag uretimi %.1fs' % (time.time() - t0))
    rng = np.random.default_rng(9)
    for m in [*ana.values(), *kurulu.values(), *silo, *agiz, ofis, *bos.values()]:
        m.gurultu(0.05, rng)
    # oyunda bloguyla tasinan parcalar yerinde kalir, sabit olanlar tasinmis yazilir
    k_dokme, k_kuzey, k_yolcu = ana['bolge_dokme'], kurulu['bolge_kuzey'], kurulu['bolge_yolcu']
    y_silo, y_agiz, y_ofis = silo, agiz, ofis
    if YER:
        ana['bolge_dokme'] = tasi_ag(k_dokme, 'bati')
        for z, b in BLOK_BOLGE.items():
            if z != 'dokme':
                kurulu['bolge_' + z] = tasi_ag(kurulu['bolge_' + z], b)
                bos['bos_' + z] = tasi_ag(bos['bos_' + z], b)
        y_silo, y_agiz, y_ofis = [tasi_ag(m, 'bati') for m in silo], [tasi_ag(m, 'bati') for m in agiz], tasi_ag(ofis, 'bati')
    yer = [zemin['ana'], *[zemin[z + '_dolu'] for z in BOLGELER], su]
    golge_pisir([*ana.values(), *kurulu.values()], None, yer + y_silo + y_agiz, isin=40, mesafe=20)
    golge_pisir(list(bos.values()), None, yer + [ana['bolge_dokme'], ana['bolge_idare']], isin=32, mesafe=12)
    for k, m in enumerate(silo):
        golge_pisir([m], 0.0, [k_dokme, *silo[:k]], isin=40, mesafe=20)
    golge_pisir(agiz, 0.0, [k_dokme, *silo], isin=40, mesafe=12)
    golge_pisir([ofis], 0.0, [k_dokme], isin=40, mesafe=12)
    golge_pisir([m for _, m in fab], 0.0, [k_kuzey], isin=40, mesafe=14)
    golge_pisir([m for _, m in yol_ek], 0.0, [k_yolcu], isin=40, mesafe=14)
    glb_yaz(os.path.join(MODEL, 'fabrika.glb'), [(ad, m, (0, 0, 0)) for ad, m in fab])
    glb_yaz(os.path.join(MODEL, 'yolcu.glb'), [(ad, m, (0, 0, 0)) for ad, m in yol_ek])
    print('golge %.1fs' % (time.time() - t0))
    top = 0
    for ad, m in {**ana, **kurulu, **bos}.items():
        if LIMAN != 'ana' and ad in SONRAKI:
            continue
        glb_yaz(os.path.join(MODEL, ad + '.glb'), dilimle(ad, m) if ad in ('tepeler', 'tepe_agaclari', 'sehir_guney', 'sehir_guney2') else [(ad, m, (0, 0, 0))])
        print('  %-18s %7d ucgen' % (ad, m.ucgen()))
        top += m.ucgen() if ad not in SONRAKI else 0
    kok = [(silo_x(k), 0, H['silo']['z']) for k in range(len(silo))]
    merkez = lambda m, o: Ag().ekle(m, (-o[0], 0, -o[2]))
    glb_yaz(os.path.join(MODEL, 'silolar.glb'), [('silo_%d' % k, merkez(m, kok[k]), (0, 0, 0)) for k, m in enumerate(silo)])
    d = H['kamyon_yolu']['dolum']
    glb_yaz(os.path.join(MODEL, 'ekler.glb'), [('agiz_%d' % k, merkez(m, (d[k][0], 0, d[k][1])), (0, 0, 0)) for k, m in enumerate(agiz)]
            + [('ofis', merkez(ofis, (H['ekler']['ofis']['x'], 0, H['ekler']['ofis']['z'])), (0, 0, 0))])
    glb_yaz(os.path.join(MODEL, 'zemin.glb'), [(ad, m, (0, 0, 0)) for ad, m in zemin.items()])
    print('  zemin %d ucgen, gorunen sabit toplam en cok %d' % (sum(m.ucgen() for m in zemin.values()), top))

    # -- zemin golge haritasi: R her sey kurulu, G her sey bos
    x0, z0, boy, n = *PLAN.get('golge_alani', (-330.0, -370.0, 720.0)), 1024
    xs = x0 + (np.arange(n) + 0.5) * boy / n
    zs = z0 + (np.arange(n) + 0.5) * boy / n
    X, Z = np.meshgrid(xs, zs)
    P = np.column_stack([X.ravel(), np.full(X.size, 0.05), Z.ravel()])

    def ao(liste):
        dz = [m.dizi() for m in liste]
        g = Golgeleyici([(d[0], d[4]) for d in dz]).hesapla(P, np.tile([0.0, 1, 0], (len(P), 1)), 32, 16.0).reshape(n, n)
        return (np.clip(ndimage.gaussian_filter(g, 0.7), 0, 1) * 255).astype('u1')
    A = ao([*ana.values(), *kurulu.values(), *y_silo, *y_agiz, y_ofis])
    B = ao([*ana.values(), *bos.values(), y_agiz[0]])
    Image.fromarray(np.dstack([A, B, np.zeros_like(A)]), 'RGB').save(os.path.join(DOKU, 'zemin_golge.png'))
    print('zemin golgesi %.1fs' % (time.time() - t0))

    # -- kiyi uzaklik haritasi (su kopugu ve sig su rengi)
    import shapely
    x0s, z0s, boys, ns = *PLAN.get('kiyi_alani', (-500.0, -640.0, 1000.0)), 1024
    xs = x0s + (np.arange(ns) + 0.5) * boys / ns
    zs = z0s + (np.arange(ns) + 0.5) * boys / ns
    X, Z = np.meshgrid(xs, zs)
    dogal_ek = unary_union([*[LineString(q).buffer(12) for q in KIYILAR], *[Point(x, z).buffer(r * 0.95) for x, z, r in PLAN.get('adalar', T['adalar'])]])
    kaya_ek = unary_union([LineString([(-150, -268), (-35, -268)]).buffer(6.5), LineString([(-35, -266), (-36, -322), (5, -322)]).buffer(5.5), LineString([(346, -286), (290, -318), (236, -346)]).buffer(9),
                           Point(236, -346).buffer(13), LineString([(-153, -262), (-153, -240)]).buffer(3)])
    if YER:
        kaya_ek = unary_union([*[LineString(q['cizgi']).buffer(q.get('en', 8.0) + 1) for q in PLAN['dalgakiran']], *[Point(f).buffer(13) for q in PLAN['dalgakiran'] for f in q.get('fener', [])],
                              *[Baglanti(q).hat.buffer(q['en'] + 3) for q in L_TANIM.get('baglanti', []) if 'y' not in q], Point(9e3, 9e3).buffer(1)])
    icinde = shapely.contains_xy(unary_union([kara_d, dogal_ek, kaya_ek]), X, Z)
    d = ndimage.distance_transform_edt(~icinde) * boys / ns
    sig = shapely.contains_xy(unary_union([dogal_ek]).buffer(0.1), X, Z) | shapely.contains_xy(dogal_ek, X, Z)
    ds = ndimage.distance_transform_edt(~sig) * boys / ns
    R = np.clip(d / 32.0, 0, 1)
    Gk = np.clip(ds / 80.0, 0, 1)
    Image.fromarray(np.dstack([(R * 255).astype('u1'), (Gk * 255).astype('u1'), np.zeros_like(R, 'u1')]), 'RGB').save(os.path.join(DOKU, 'kiyi.png'))

    if LIMAN == 'ana':
        detay_dokusu()
    mini = mini_harita()
    for d_ in (lambalar, projektorler):
        for z, l in d_.items():
            for q in l:
                q[0], q[2] = (round(v, 2) for v in tasi_n(q[0], q[2]))
    projektorler.setdefault('dokme', []).extend(sabit_isik)
    lambalar.setdefault('dokme', []).extend(yol_isik)
    json.dump({'mini': mini, 'lambalar': lambalar, 'projektorler': projektorler,
               'golge_alani': [x0, z0, boy], 'kiyi_alani': [x0s, z0s, boys]},
              open(os.path.join(CIKTI, 'harita_uretim.json'), 'w'))
    print('bitti %.1fs' % (time.time() - t0))


def mini_harita():
    """mini.png: arsalar bos; mini_dolu.png: her sey kurulu. Oyun, acilan bolgeleri ikinciden kopyalar."""
    from PIL import ImageDraw
    n, x0, z0, boy = 512, *PLAN.get('mini', (-212.0, -452.0, 608.0))
    bt = lambda g: tasi(g, 'bati')
    for dolu in (False, True):
        im = Image.new('RGB', (n * 2, n * 2), (28, 74, 96))
        d = ImageDraw.Draw(im)

        def ciz(g, renk):
            for q in (g.geoms if hasattr(g, 'geoms') else [g]):
                if q.geom_type == 'Polygon' and not q.is_empty:
                    d.polygon([((x - x0) / boy * n * 2, (z - z0) / boy * n * 2) for x, z in q.exterior.coords], fill=renk)
        ciz(kara_d.buffer(7), (46, 104, 122))
        ciz(kara_d, (72, 98, 82))
        ciz(kum_d, (196, 176, 132))
        ciz(liman_d, (112, 122, 130))
        ciz(dunya(yol), (84, 94, 104))
        ciz(dunya(apron), (150, 156, 158))
        ciz(bt(dik(-61, -187, -50, -165)), (232, 226, 212))
        if dolu:
            for k in range(H['silo']['sutun']):
                ciz(bt(dik(silo_x(k) - 5, -187, silo_x(k) + 5, -165)), (224, 218, 204))
            ix0, iz0, ix1, iz1 = H['yolcu']['iskele']
            ciz(tasi(dik(ix0, iz0, ix1, iz1), 'yolcu'), (206, 200, 188))
            sx, sz = H['yolcu']['salon']
            for q in (bt(dik(-94, -240, -52, -206)), tasi(dik(sx - 10, sz - 15, sx + 10, sz + 15), 'yolcu')):
                ciz(q, (236, 230, 216))
            for q in (dik(18, 52, 180, 64.6),):
                ciz(q, (150, 92, 74))
            for (x, z) in H['sivi']['tank']:
                ciz(bt(Point(x, z).buffer(8)), (228, 224, 212))
            for z in (105.5, 111.5, 117.5):
                ciz(LineString([(-900, z), (330, z)]).buffer(1.2), (196, 190, 178))
            for (x, z), c in zip(H['derin']['yigin'], ((58, 58, 64), (165, 73, 46), (63, 154, 134), (58, 58, 64))):
                ciz(tasi(dik(x - 24, z - 7, x + 24, z + 7), 'derin'), c)
            for q in (dik(261, -121, 287, -63), dik(261, -54, 285, -14)):
                ciz(tasi(q, 'dogu'), (206, 200, 188))
        else:
            for z in BOLGELER:
                if z != 'demiryolu':
                    ciz(tasi(alan(z), BLOK_BOLGE[z]), (150, 128, 88))
                    ciz(tasi(alan(z).buffer(-4), BLOK_BOLGE[z]), (172, 148, 100))
        for q in L_TANIM.get('baglanti', []):
            b = Baglanti(q)
            ciz(b.hat.buffer(b.en + 1.5), (126, 132, 136))
            ciz(b.hat.buffer(b.en - 2), (84, 94, 104))
        for l in [q['cizgi'] for q in PLAN['dalgakiran']] if YER else ([(-150, -268), (-35, -268), (-36, -322), (5, -322)], [(346, -286), (290, -318), (236, -346)]):
            ciz(LineString(l).buffer(5), (150, 146, 138))
        im.resize((n, n), Image.LANCZOS).save(os.path.join(DOKU, 'mini_dolu.png' if dolu else 'mini.png'))
    return [x0, z0, boy]


def dilimle(ad, m, boy=170.0):
    """Buyuk agi karelere boler: kamera disinda kalan kare hic cizilmez."""
    p, n, u, c, f = m.dizi()
    o = p[f].mean(1)
    kare = np.floor(o[:, 0] / boy).astype(int) * 1000 + np.floor(o[:, 2] / boy).astype(int)
    d = []
    for k, q in enumerate(np.unique(kare)):
        g = f[kare == q]
        ix, ters = np.unique(g, return_inverse=True)
        a = Ag()
        a._ekle(p[ix], n[ix], u[ix], c[ix], ters.reshape(-1, 3))
        d.append(('%s_%d' % (ad, k), a, (0, 0, 0)))
    return d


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
    # hucre dokusu: cakil tanesi / ot obegi (karolanir)
    from scipy.spatial import cKDTree
    nk = r2.random((1900, 2)) * n
    kar = np.concatenate([nk + (i * n, j * n) for i in (-1, 0, 1) for j in (-1, 0, 1)])
    dd, no = cKDTree(kar).query(np.stack(np.meshgrid(np.arange(n), np.arange(n)), -1).reshape(-1, 2), k=2)
    tane = (np.clip((dd[:, 1] - dd[:, 0]) / 6.0, 0, 1) ** 0.6 * (0.62 + 0.38 * r2.random(1900)[no[:, 0] % 1900])).reshape(n, n)
    # beton: ince catlak, yag lekesi, kum tanesi
    cat = np.abs(g(4, 4) - 0.5)
    beton -= np.clip(0.005 - cat, 0, 0.005) * 34 * (g(3, 2) > 0.52)
    beton += 0.10 * (ince - 0.5)
    yy, xx = np.mgrid[0:n, 0:n]
    for _ in range(26):
        q, w, r = r2.random() * n, r2.random() * n, 4 + r2.random() ** 2 * 16
        m = np.hypot((xx - q + n / 2) % n - n / 2, (yy - w + n / 2) % n - n / 2)
        beton -= np.clip(1 - m / r, 0, 1) ** 0.7 * (0.05 + 0.10 * r2.random())
    asf = 0.5 + 0.30 * (ince - 0.5) + 0.26 * (a - 0.5) + 0.10 * (tane - 0.5)
    catlak = np.abs(g(5, 3) - 0.5)
    asf -= np.clip(0.006 - catlak, 0, 0.006) * 9
    asf[60:150, 300:420] -= 0.05
    asf[330:400, 80:260] += 0.045
    for x in (118, 131, 402, 415):          # lastik izleri
        iz = np.clip(1 - np.abs(xx - x - 5 * np.sin(yy / n * 2 * np.pi + x)) / 4.0, 0, 1)
        asf -= iz * 0.07 * (0.4 + g(5, 2))
    cim = 0.5 + 0.42 * (g(12, 4) - 0.5) + 0.42 * (tane - 0.45)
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
    govde = [M.vinc_kademe(k) for k in range(3)]
    araba = M.vinc_arabasi()
    kus, kya = M.kepce_ust(), M.kepce_yarim()
    for g in govde:
        golge_pisir([g], 0.0, mesafe=16, taban=0.3)
    golge_pisir([araba], None, mesafe=6)
    golge_pisir([kus], None, mesafe=3)
    golge_pisir([kya], None, mesafe=4, taban=0.25)
    glb_yaz(os.path.join(MODEL, 'vinc.glb'), [*[('govde_%d' % k, g, (0, 0, 0)) for k, g in enumerate(govde)], ('araba', araba, (0, 0, 0)), ('kepce_ust', kus, (0, 0, 0)), ('kepce_yarim', kya, (0, 0, 0))])
    renkler = {'gemi_dokme_a': (rgb('2e333d'), rgb('ad5a42'), M.KIRMIZI), 'gemi_dokme_b': (rgb('2f5876'), rgb('9a5442'), rgb('e0a83a')),
               'gemi_dokme_c': (rgb('8c2f2a'), rgb('7f8f82'), rgb('2f5d86'))}
    for ad, (r, g, b) in renkler.items():
        kap = M.kapak_paneli(tuple(min(1, q * 1.08) for q in g))
        golge_pisir([kap], None, mesafe=4, taban=0.3)
        for n, tur in ((3, 'dokme'), (2, 'orta'), (1, 'koster')):
            gemi = M.dokme_gemi(r, g, baca=b, ambar=n)
            golge_pisir([gemi], None, mesafe=14, taban=0.15)
            glb_yaz(os.path.join(MODEL, ad.replace('dokme', tur) + '.glb'), [('govde', gemi, (0, 0, 0)), ('kapak', kap, (0, 0, 0))])
    yk = M.yuk_yuzeyi(M.AMBAR_YG, M.AMBAR_YU, 8, 10, 1.3, 2)
    yk2 = M.yuk_yuzeyi(1.16, 4.7, 4, 12, 0.55, 3)
    yk3 = M.yuk_yuzeyi(1.55, 1.55, 5, 5, 0.75, 4)
    yk4 = M.yuk_yuzeyi(4.4, 4.4, 7, 7, 1.0, 5)
    glb_yaz(os.path.join(MODEL, 'yukler.glb'), [('ambar', yk, (0, 0, 0)), ('kamyon', yk2, (0, 0, 0)), ('kepce', yk3, (0, 0, 0)), ('bunker', yk4, (0, 0, 0))])
    for ad, r, u, b in (('romorkor_a', rgb('2b3036'), rgb('ece5d4'), M.KIRMIZI), ('romorkor_b', rgb('27405c'), rgb('ece5d4'), M.SARI),
                        ('romorkor_c', rgb('1f4f86'), M.BEYAZ, rgb('e8622a')), ('romorkor_d', rgb('e8622a'), M.BEYAZ, rgb('1f4f86'))):
        q = M.romorkor(r, u, b)
        golge_pisir([q], None, mesafe=5)
        glb_yaz(os.path.join(MODEL, ad + '.glb'), [('govde', q, (0, 0, 0))])
    dugum = []
    for i, r in enumerate((M.KIRMIZI, M.BEYAZ, M.SARI, rgb('3f78a8'), M.TURUNCU, rgb('5d8a57'))):
        dugum.append(('cekici_%d' % i, golge_pisir([M.cekici(r)], 0.0, mesafe=4)[0], (0, 0, 0)))
    for k in (1, 2):
        for i in range(3 if k == 1 else 1):
            dugum.append(('cekici_k%d_%d' % (k, i), golge_pisir([M.cekici_kademe(k, i)], 0.0, mesafe=4)[0], (0, 0, 0)))
        dugum.append(('dorse_k%d' % k, golge_pisir([M.dorse_kademe(k)], 0.0, mesafe=4)[0], (0, 0, 0)))
    for i, r in enumerate((rgb('c9d2d6'), rgb('3f78a8'), rgb('b8503c'))):
        dugum.append(('dorse_%d' % i, golge_pisir([M.dorse_tahil(r)], 0.0, mesafe=4)[0], (0, 0, 0)))
    for i in range(5):
        dugum.append(('kdorse_%d' % i, golge_pisir([M.dorse_konteyner(M.KONT_RENK[(i * 4) % 14])], 0.0, mesafe=4)[0], (0, 0, 0)))
    for i, r in enumerate((M.KIRMIZI, M.BEYAZ, rgb('4d7fa9'), rgb('4a4f55'), rgb('d3b256'))):
        dugum.append(('oto_%d' % i, golge_pisir([M.otomobil(r)], 0.0, mesafe=3)[0], (0, 0, 0)))
    for i, r in enumerate((M.BEYAZ, rgb('2a7fa8'))):
        dugum.append(('otobus_%d' % i, golge_pisir([M.otobus(r)], 0.0, mesafe=4)[0], (0, 0, 0)))
    dugum.append(('forklift', golge_pisir([M.forklift()], 0.0, mesafe=3)[0], (0, 0, 0)))
    glb_yaz(os.path.join(MODEL, 'araclar.glb'), dugum)
    gemi = M.yolcu_gemisi()
    golge_pisir([gemi], None, mesafe=12, taban=0.2)
    glb_yaz(os.path.join(MODEL, 'gemi_yolcu.glb'), [('govde', gemi, (0, 0, 0))])
    g, b = M.isci()
    g2, b2 = M.isci(rgb('c9e23a'), M.BEYAZ)
    golge_pisir([g], None, mesafe=1.2, taban=0.3)
    golge_pisir([g2], None, mesafe=1.2, taban=0.3)
    glb_yaz(os.path.join(MODEL, 'isci.glb'), [('govde_0', g, (0, 0, 0)), ('govde_1', g2, (0, 0, 0)), ('bacak', b, (0, 0, 0))])
    y, t = M.yelkenli(), M.tekne_kucuk()
    glb_yaz(os.path.join(MODEL, 'tekneler.glb'), [('yelkenli', golge_pisir([y], None, mesafe=3)[0], (0, 0, 0)), ('balikci', golge_pisir([t], None, mesafe=3)[0], (0, 0, 0))])
    bar = Ag()
    bar.cubuk((-0.2, 0, 0), (3.9, 0, 0), 0.16, renk=(1, 1, 1), bolge='cizgili')
    bar.kutu(-0.62, -0.22, 0, 0.7, 0.44, 0.2, 'duz', rgb('3a4046'))    # karsi agirlik kolla doner
    direk = Ag()                                                      # ayak yerde sabit kalir
    direk.kutu(-0.05, -1.15, 0.36, 0.55, 1.5, 0.44, 'duz', M.SARI)
    direk.kutu(-0.05, 0.35, 0.36, 0.63, 0.08, 0.52, 'duz', rgb('3a4046'))
    direk.kutu(-0.05, -1.15, 0.36, 0.8, 0.12, 0.7, 'duz', rgb('8b8f92'))
    glb_yaz(os.path.join(MODEL, 'bariyer.glb'), [('bariyer', bar, (0, 0, 0)), ('direk', direk, (0, 0, 0))])
    yk = M.gemi_yukleyici()
    for q, y in zip(yk[:2], (0.0, None)):
        golge_pisir([q], y, mesafe=7, taban=0.3)
    glb_yaz(os.path.join(MODEL, 'yukleyici.glb'), [(ad, q, (0, 0, 0)) for ad, q in zip(('govde', 'kol', 'boru'), yk)])
    huni = M.seyyar_bunker()
    donen = []
    for k in range(3):
        ayak, ust, bom = M.portal_kademe(k, H['vinc2']['bom'])
        golge_pisir([ayak], 0.0, mesafe=14, taban=0.2)
        golge_pisir([ust, bom], None, mesafe=10, taban=0.25)
        donen += [('ayak_%d' % k, ayak, (0, 0, 0)), ('ust_%d' % k, ust, (0, 0, 0)), ('bom_%d' % k, bom, (0, 0, 0))]
    ekler = [golge_pisir([bant_eki(k)], None, mesafe=6, taban=0.3)[0] for k in (1, 2)]
    glb_yaz(os.path.join(MODEL, 'bant_ek.glb'), [('ek_%d' % (k + 1), m, (0, 0, 0)) for k, m in enumerate(ekler)])
    golge_pisir([huni], 0.0, mesafe=8, taban=0.2)
    glb_yaz(os.path.join(MODEL, 'vinc2.glb'), [*donen, ('huni', huni, (0, 0, 0))])
    glb_yaz(os.path.join(MODEL, 'kademe.glb'), [(ad, golge_pisir([m], 0.0, mesafe=5, taban=0.35)[0], (0, 0, 0)) for ad, m in ayrinti.parcalar(H).items()])
    kg, ku = M.kule_vinc_govde(), M.kule_vinc_ust()
    golge_pisir([kg], 0.0, mesafe=8, taban=0.3)
    golge_pisir([ku], None, mesafe=8, taban=0.3)
    isk = [golge_pisir([M.iskele_kafesi(*b)], 0.0, mesafe=5, taban=0.45)[0] for b in ((12.5, 33, 26), (16, 11, 12))]
    glb_yaz(os.path.join(MODEL, 'insaat.glb'), [('kule', kg, (0, 0, 0)), ('kol', ku, (0, 0, 0)), ('iskele_0', isk[0], (0, 0, 0)), ('iskele_1', isk[1], (0, 0, 0))])
    # konteyner terminali
    kp = []
    for k in range(3):
        kp.append(('sts_%d' % k, golge_pisir([M.sts_kademe(k)], 0.0, mesafe=16, taban=0.3)[0], (0, 0, 0)))
        kp.append(('tcekici_%d' % k, golge_pisir([M.terminal_cekici(k)], 0.0, mesafe=4)[0], (0, 0, 0)))
        kp.append(('istif_%d' % k, golge_pisir([M.istif_govde(k)], 0.0, mesafe=5, taban=0.15)[0], (0, 0, 0)))
        kp.append(('bom_%d' % k, golge_pisir([M.istif_bom(k, False)], None, mesafe=4, taban=0.3)[0], (0, 0, 0)))
    kp += [('bom_ic', golge_pisir([M.istif_bom(0, True)], None, mesafe=4, taban=0.3)[0], (0, 0, 0)),
           ('yayici', golge_pisir([M.yayici()], None, mesafe=4, taban=0.3)[0], (0, 0, 0)),
           ('sts_araba', golge_pisir([M.vinc_arabasi()], None, mesafe=6)[0], (0, 0, 0)),
           ('sasi', golge_pisir([M.sasi_konteyner()], 0.0, mesafe=4)[0], (0, 0, 0)),
           ('kutu', golge_pisir([M.tek_kutu()], None, mesafe=4, taban=0.6)[0], (0, 0, 0)),
           *[('kutu_m%d' % i, golge_pisir([M.tek_kutu(marka=i)], None, mesafe=4, taban=0.6)[0], (0, 0, 0)) for i in range(len(atlas.MARKA))],
           ('kutu_s', golge_pisir([M.tek_kutu(True)], None, mesafe=4, taban=0.6)[0], (0, 0, 0)),
           ('fis_raf', golge_pisir([M.fis_raf()], 0.0, mesafe=5, taban=0.3)[0], (0, 0, 0))]
    glb_yaz(os.path.join(MODEL, 'konteyner.glb'), kp)
    # her hattin gemisi kendi renginde: (borda, su alti, baca)
    hat = [('25282c', 'a23c2e', 'f7c316'), ('d61a72', '8f2f4c', 'ffffff'), ('62b4d8', '9c4a3a', '1b7fb9'), ('0f7a40', 'a04433', 'f6fbf2'),
           ('1d3a6e', 'b03a30', 'd9342c'), ('e06d1c', '3b4a63', '27466f'), ('2a7f7a', '8f4a3c', 'f1eee4'), ('38506c', 'a23c2e', 'e9e4d8')]
    for i, (r, a, b) in enumerate(hat):
        gemi = M.feeder(rgb(r), rgb(a), rgb(b), 3 + i, i)
        golge_pisir([gemi], None, mesafe=14, taban=0.15)
        glb_yaz(os.path.join(MODEL, 'gemi_kont_%d.glb' % i), [('govde', gemi, (0, 0, 0))])
    # derin su rihtimi
    dp = [('govde_%d' % k, golge_pisir([M.dev_vinc(k)], 0.0, mesafe=16, taban=0.3)[0], (0, 0, 0)) for k in range(3)]
    dp += [('istif', golge_pisir([M.dev_istif()], 0.0, mesafe=10, taban=0.3)[0], (0, 0, 0)),
           ('ambar', M.yuk_yuzeyi(M.DEV_YG, M.DEV_YU, 8, 6, 1.6, 6), (0, 0, 0)),
           ('yigin', M.yuk_yuzeyi(H['derin']['yigin_boy'][0], H['derin']['yigin_boy'][1], 22, 10, 1.0, 7), (0, 0, 0))]
    glb_yaz(os.path.join(MODEL, 'derin.glb'), dp)
    for ad, r, g, b, s in (('gemi_dev_a', rgb('22394f'), rgb('9c5140'), M.SARI, rgb('e0a020')), ('gemi_dev_b', rgb('3b3f3a'), rgb('6f8578'), M.KIRMIZI, rgb('efe9dc'))):
        gemi, kap = M.dev_gemi(r, g, b, s), M.dev_kapak(tuple(min(1, q * 1.1) for q in g))
        golge_pisir([gemi], None, mesafe=16, taban=0.15)
        glb_yaz(os.path.join(MODEL, ad + '.glb'), [('govde', gemi, (0, 0, 0)), ('kapak', kap, (0, 0, 0))])
    # sivi terminali ve demiryolu
    S, R = H['sivi'], H['demiryolu']['vinc']
    sp = [('tank', golge_pisir([M.sivi_tank(S['r'], S['boy'])], 0.0, mesafe=12, taban=0.25)[0], (0, 0, 0)),
          ('kol_ic', golge_pisir([M.kol_parca(6.2, M.BEYAZ, True)], None, mesafe=3, taban=0.4)[0], (0, 0, 0)),
          ('kol_dis', golge_pisir([M.kol_parca(6.0, M.BEYAZ)], None, mesafe=3, taban=0.4)[0], (0, 0, 0)),
          ('hortum', golge_pisir([M.dolum_hortumu()], None, mesafe=2, taban=0.5)[0], (0, 0, 0)),
          ('raf', golge_pisir([M.ray_rafi()], 0.0, mesafe=8, taban=0.3)[0], (0, 0, 0)),
          ('sarnic', golge_pisir([M.vagon_sarnic()], 0.0, mesafe=5)[0], (0, 0, 0)),
          ('duz_vagon', golge_pisir([M.vagon_duz()], 0.0, mesafe=5)[0], (0, 0, 0)),
          ('ray_araba', golge_pisir([M.ray_arabasi()], None, mesafe=5)[0], (0, 0, 0))]
    for k in range(3):
        sp += [('pompa_%d' % k, golge_pisir([M.pompa_evi(k)], 0.0, mesafe=8, taban=0.25)[0], (0, 0, 0)),
               ('dolum_%d' % k, golge_pisir([M.tanker_dolum(k)], 0.0, mesafe=8, taban=0.25)[0], (0, 0, 0)),
               ('tdorse_%d' % k, golge_pisir([M.dorse_tanker(k)], 0.0, mesafe=4)[0], (0, 0, 0)),
               ('lok_%d' % k, golge_pisir([M.lokomotif(k)], 0.0, mesafe=5)[0], (0, 0, 0)),
               ('ray_vinci_%d' % k, golge_pisir([M.ray_vinci(k, *R['z_ayak'], yuk=R['ust_y'])], 0.0, mesafe=16, taban=0.3)[0], (0, 0, 0))]
    glb_yaz(os.path.join(MODEL, 'sivi.glb'), sp)
    for ad, (g, a, d, b) in {'gemi_tanker_a': (rgb('3a3336'), rgb('a23c2e'), rgb('b4553c'), rgb('2f5d86')),
                             'gemi_tanker_b': (rgb('1f5a52'), rgb('8f3b30'), rgb('6f8f7c'), rgb('e0a83a'))}.items():
        gemi = M.tanker(g, a, d, b)
        golge_pisir([gemi], None, mesafe=14, taban=0.15)
        glb_yaz(os.path.join(MODEL, ad + '.glb'), [('govde', gemi, (0, 0, 0))])
    print('hareketli parcalar yazildi')


if __name__ == '__main__':
    if len(sys.argv) < 2 or sys.argv[1] == 'dunya':
        pisir_ve_yaz()
    if len(sys.argv) < 2 or sys.argv[1] == 'parca':
        hareketli()
