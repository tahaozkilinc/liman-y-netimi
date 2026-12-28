"""Kara araclari ve isciler binalardan, vinc ayaklarindan ve birbirinin icinden geciyor mu?
Yollar data/harita.json, yapilar assets/modeller dosyalarindan okunur; modeller ya da yollar degisince calistirilir.
  python3 araclar/yol_denetimi.py        (deniz trafigi: test/deniz_testi.gd)"""
import json
import math
import sys
import numpy as np
import trimesh
from shapely import STRtree
from shapely.geometry import Polygon, box
from shapely.ops import unary_union

H = json.load(open('data/harita.json', encoding='utf-8'))
MODEL = 'assets/modeller/%s.glb'


def aglar(dosya):
    s = trimesh.load(MODEL % dosya)
    d = {}
    for n in s.graph.nodes_geometry:
        t, g = s.graph[n]
        m = s.geometry[g].copy()
        m.apply_transform(t)
        d[n] = m
    return d


def golge(m, y0, y1, yer=(0, 0)):
    """Agin y0-y1 arasinda kalan ucgenlerinin plandaki izdusumleri."""
    u = m.triangles
    u = u[(u[:, :, 1].min(1) < y1) & (u[:, :, 1].max(1) > y0)]
    cik = []
    for t in u:
        p = list(t)
        for sinir, yon in ((y0, 1), (y1, -1)):
            q = []
            for a, b in zip(p, p[1:] + p[:1]):
                da, db = (a[1] - sinir) * yon, (b[1] - sinir) * yon
                if da >= 0:
                    q.append(a)
                if da * db < 0:
                    q.append(a + (b - a) * da / (da - db))
            p = q
            if not p:
                break
        if len(p) >= 3:
            g = Polygon([(v[0] + yer[0], v[2] + yer[1]) for v in p])
            cik.append(g if g.area > 1e-4 else g.buffer(0) if g.is_valid and g.area > 0 else Polygon([(v[0] + yer[0], v[2] + yer[1]) for v in p]).convex_hull.buffer(0.02))
    return cik


class Yol:
    """src/dunya/yol.gd ile ayni egri."""
    def __init__(self, ham, r):
        p = [np.array(q[:2], float) for q in ham]
        n = [p[0]]
        for i in range(1, len(p) - 1):
            a, b = p[i - 1] - p[i], p[i + 1] - p[i]
            la, lb = np.linalg.norm(a), np.linalg.norm(b)
            k = min(r, min(la, lb) * 0.49)
            s, e = p[i] + a / la * k, p[i] + b / lb * k
            for j in range(9):
                t = j / 8
                x, y = s + (p[i] - s) * t, p[i] + (e - p[i]) * t
                n.append(x + (y - x) * t)
        n.append(p[-1])
        self.n = np.array(n)
        self.b = np.r_[0, np.cumsum(np.linalg.norm(np.diff(self.n, axis=0), axis=1))]
        self.L = self.b[-1]

    def __call__(self, s):
        s = min(max(s, 0), self.L)
        return np.array([np.interp(s, self.b, self.n[:, 0]), np.interp(s, self.b, self.n[:, 1])])


def kutu(p, yon, en, arka, on):
    c, s = math.cos(yon), math.sin(yon)
    return Polygon([(p[0] + x * c + z * s, p[1] - x * s + z * c) for x, z in ((-en, arka), (en, arka), (en, on), (-en, on))])


def aci(a, b):
    return math.atan2(b[0] - a[0], b[1] - a[1])


def tir(y, s, ileri, geri, dorse):
    p = y(s)
    o = y(s + ileri) if s + ileri < y.L else p + p - y(s - ileri)
    return [kutu(p, aci(p, o), 1.25, -1.6, 4.9 if dorse else 2.2)] if not dorse else \
        [kutu(p, aci(p, o), 1.25, -1.6, 4.9), kutu(p, aci(y(max(s - geri, 0)), p), 1.25, dorse, 0.9)]


def engeller(kurulu, kont=False, sivi=False):
    """[(ad, sekil)] kurulu: rihtim2 acik mi"""
    d = []
    dosya = ['bolge_dokme', 'bolge_idare', 'sehir_guney', 'sehir_guney2', 'sehir_bati', 'dalgakiran', 'tepeler',
             'bolge_konteyner' if kont else 'bos_konteyner', 'bolge_sivi' if sivi else 'bos_sivi', 'bolge_demiryolu' if sivi else 'bos_demiryolu', 'bolge_kuzey' if kont else 'bos_kuzey', 'bolge_yolcu' if kont else 'bos_yolcu', 'bos_derin_su', 'bolge_rihtim2' if kurulu else 'bos_rihtim2']
    for f in dosya:
        for ad, m in aglar(f).items():
            d += [(ad, g) for g in golge(m, 0.45, 3.7)]
    e = aglar('ekler')
    o = H['ekler']['ofis']
    d += [('ofis', g) for g in golge(e['ofis'], 0.45, 3.7, (o['x'], o['z']))]
    for k, (x, z) in enumerate(H['kamyon_yolu']['dolum']):
        d += [('agiz', g) for g in golge(e['agiz_%d' % k], 0.45, 3.7, (x, z))]
    sl = aglar('silolar')
    for k in range(H['silo']['sutun']):
        d += [('silo_%d' % k, g) for g in golge(sl['silo_%d' % k], 0.45, 3.7, (H['silo']['x'] + (H['silo']['sutun'] / 2 - 0.5 - k) * H['silo']['ara'], H['silo']['z']))]
    if kurulu:
        v = H['vinc2']
        a = aglar('vinc2')
        d += [('vinc2', g) for g in golge(a['ayak_2'], 0.45, 3.7, (v['x'], v['z']))]
        d += [('huni', g) for g in golge(a['huni'], 0.45, 3.7, (v['bunker_x'], v['bunker_z']))]
    if sivi:
        S, R = H['sivi'], H['demiryolu']
        a = aglar('sivi')
        yer = [('tank', x, z, 'tank') for x, z in S['tank']] + [('dolum_koprusu', x, z, 'dolum_2') for x, z in H['kamyon_yolu_3']['dolum']]
        yer += [('pompa_evi', -129.5, -56, 'pompa_2')]
        yer += [('ray_rafi', R['dur']['sivi'] - R['lok_boy'] - (i + .5) * R['vagon_boy'], R['ray_z']['sivi'], 'raf') for i in range(12)]
        for ad, x, z, g in yer:
            d += [(ad, q) for q in golge(a[g], 0.45, 3.7, (x, z))]
    return d


def yaz(baslik, vurus):
    if not vurus:
        print('  tamam  ', baslik)
        return 0
    print('  CAKISMA', baslik)
    for ad, l in vurus.items():
        x = [q[0] for q in l]
        z = [q[1] for q in l]
        print('      %-16s %3d yer  x %.0f..%.0f  z %.0f..%.0f' % (ad, len(l), min(x), max(x), min(z), max(z)))
    return 1


def main():
    hata = 0
    for kurulu, kont, sivi in ((False, False, False), (True, False, False), (True, True, False), (True, True, True)):
        print('2. rihtim', 'kurulu' if kurulu else 'bos arsa', '- konteyner terminali', 'kurulu' if kont else 'bos arsa', '- sivi ve demiryolu', 'kurulu' if sivi else 'bos arsa')
        en = engeller(kurulu, kont, sivi)
        agac = STRtree([g for _, g in en])

        def dene(baslik, sekiller):
            nonlocal hata
            v = {}
            for g in sekiller:
                for i in agac.query(g, predicate='intersects'):
                    if g.intersection(en[i][1]).area > 0.01:
                        c = g.intersection(en[i][1]).centroid
                        v.setdefault(en[i][0], []).append((c.x, c.y))
            hata += yaz(baslik, v)
        for ad in ('kamyon_yolu', 'kamyon_yolu_2') if kurulu else ('kamyon_yolu',):
            y = Yol(H[ad]['noktalar'], H[ad]['kose_yaricap'])
            dene(ad, [g for s in np.arange(0, y.L - 5, 0.7) for g in tir(y, s, 3.2, 8.0, -8.8)])
        if sivi:
            y = Yol(H['kamyon_yolu_3']['noktalar'], H['kamyon_yolu_3']['kose_yaricap'])
            dene('tanker kamyonu yolu', [g for s in np.arange(0, y.L - 5, 0.7) for g in tir(y, s, 3.2, 8.0, -8.9)])
            R = H['demiryolu']
            for t in ('sivi', 'kutu'):
                z = R['ray_z'][t]
                dene('tren ' + t, [box(x, z - 1.45, x + 6, z + 1.45) for x in np.arange(-655, R['dur'][t], 6)])
            v = R['vinc']
            dene('ray vinci ayaklari', [box(x - 9.8, z - 0.5, x + 9.8, z + 0.5) for x in np.arange(v['x'][0], v['x'][1] + 1, 3) for z in v['z_ayak']])
            # sivi yapilari birbirine ve eski yapilara degmemeli
            S = H['sivi']
            from shapely.geometry import Point
            es = [(a, q) for a, q in en if a.startswith('bolge_dokme') or a.startswith('sehir')]
            sy = [Point(p).buffer(S['r']) for p in S['tank']] + [box(-136.5, -61.5, -122.5, -50.5)]
            hata += yaz('tank ve pompa yerleri', {a: [q.centroid.coords[0]] for a, q in es for g in sy if g.intersection(q).area > 0.01})
        if kont:
            k = H['konteyner']
            y = Yol(k['tir_yolu']['noktalar'], k['tir_yolu']['kose_yaricap'])
            dene('konteyner tir yolu', [g for s in np.arange(6, y.L - 5, 0.7) for g in tir(y, s, 3.0, 8.0, -11.0)])
            x0, z0, x1, z1 = k['halka_kutu'] if 'halka_kutu' in k else (0, 0, 0, 0)
            hal = k['halka']
            hp = hal['noktalar'] if isinstance(hal, dict) else hal
            hy = Yol(hp + hp[1:2], hal.get('kose', 6) if isinstance(hal, dict) else 6)
            dene('terminal cekicisi', [g for s in np.arange(12, hy.L - 5, 0.7) for g in tir(hy, s, 3.0, 8.0, -11.0)])
            for z in k['istif_z']:
                dene('istif makinesi z %d' % z, [kutu((x, z + dz), a, 2.0, -5.0, 3.0) for x in np.arange(26, 184, 2.0) for a in (0, math.pi / 2, math.pi, -math.pi / 2) for dz in (-3, 0, 3)])
            sx = k['sts']['park']
            dene('sts ayaklari', [box(x - 11.2, z - 1, x + 11.2, z + 1) for x in np.arange(40, max(sx) + 1, 4.0) for z in (4, 22)])
            dene('saha kutulari', [box(k['bolme']['x0'] + b * k['bolme']['ara'] - 6.1, z - 1.4, k['bolme']['x0'] + b * k['bolme']['ara'] + 6.1, z + 1.4) for b in range(k['bolme']['adet']) for z in k['sira_z']])
        gor = set()
        for t in H['trafik']:
            k = (t['tur'], str(t['yol']))
            if k in gor or (kurulu and t.get('bolge_yok') == 'rihtim2') or (kont and t.get('bolge_yok') == 'konteyner'):
                continue
            gor.add(k)
            y = Yol(t['yol'], 10)
            dene('trafik %s %s' % (t['tur'], t['yol'][:3]), [g for s in np.arange(12, y.L - 2, 0.7) for g in tir(y, s, 2.5, 9.0, -11 if t['tur'] == 'tir' else 0)])
        for i, w in enumerate(H['isciler']):
            if w['bolge'] == 'rihtim2' and not kurulu:
                continue
            p = w['yol'] + w['yol'][:1]
            g = [box(-.35, -.35, .35, .35)]
            from shapely.affinity import translate
            dene('isci %d' % i, [translate(g[0], *(np.array(a) + (np.array(b) - a) * t)) for a, b in zip(p, p[1:]) for t in np.linspace(0, 1, 30)])
        # vinc ayaklarinin ray boyunca supurdugu alan
        ay = unary_union([g.buffer(0.01) for g in golge(aglar('vinc')['govde_2'], 0.45, 3.7)])
        from shapely.affinity import translate
        # bunker olugu bandin ustunde yurur, o serit sayilmaz
        bx = H['bant']['rihtim']['x']
        serit = box(bx - 1.6, -400, bx + 1.6, 100)
        dene('rihtim vinci ayaklari', [translate(ay, H['vinc']['kenar_x'], z).difference(serit) for z in np.arange(-164, -101, 1.0)])
        # dokme sahasindaki kamyonlar ile vinc
        vs = unary_union([translate(ay, H['vinc']['kenar_x'], z) for z in np.arange(-164, -101, 2.0)])
        for i, w in enumerate(H['isciler']):
            if w['bolge'] == 'dokme' and not kurulu:
                from shapely.geometry import LineString
                if LineString(w['yol']).buffer(.35).intersects(vs):
                    print('  CAKISMA isci %d vinc ayagi' % i)
                    hata += 1
    print('yol denetimi:', 'TAMAM' if not hata else '%d CAKISMA' % hata)
    sys.exit(1 if hata else 0)


main()
