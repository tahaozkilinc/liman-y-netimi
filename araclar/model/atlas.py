"""Doku atlasi (2048x2048). RGB = yuzey dokusu, A = gece isiyan bolge maskesi.

Her bolge 256 veya 512 piksellik bir karedir; kenarlara tasma payi birakilir.
"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

N = 2048
H = 256
PAY = 6

ADLAR = [
    # 8x8 izgara, her hucre 256 px
    'duz', 'kont_yan', 'kont_kapi', 'kont_ust', 'kont_yan2', 'kont_yan3', 'beton', 'silo',
    'sac', 'sac_pasli', 'tugla', 'ofis', 'konut', 'konut2', 'cam_serit', 'depo_kapi',
    'metal', 'guverte', 'ambar_kapak', 'tehlike', 'tane', 'bitum', 'kaya', 'yaprak',
    'ahsap', 'tank', 'pencere_tek', 'izgara', 'lombar', 'govde', 'panel', 'vagon',
    'kiremit', 'cadir', 'lastik', 'far', 'kabin_cam', 'kum', 'cakil', 'cizgili',
    'marka_0', 'marka_1', 'marka_2', 'marka_3', 'marka_4', 'marka_5', 'marka_6', 'marka_7',
]
# uydurma tasima markalari; sira src/dunya/konteyner_gorsel.gd MARKA ile aynidir
MARKA_AD = [('POYRAZ', 'gunes'), ('MANOLYA', 'cicek'), ('KUTUP', 'kristal'), ('ÇINAR', 'yaprak'), ('KUZGUN', 'kanat'), ('ANKA', 'alev'), ('TURKUAZ', 'baklava'), ('YAKAMOZ', 'dalga')]
# [zemin, yazi] renkleri
MARKA = [('f7c316', '17181a'), ('d61a72', 'ffffff'), ('cfd8dc', '1b7fb9'), ('0f8344', 'f6fbf2'), ('1d3a6e', 'f4f4ee'), ('ec7420', 'fff6ea'), ('1f9d95', 'f4fbf8'), ('f1eee4', '27598c')]
BOLGE = {}
for _i, _a in enumerate(ADLAR):
    _x, _y = (_i % 8) * H, (_i // 8) * H
    BOLGE[_a] = ((_x + PAY) / N, (_y + PAY) / N, (_x + H - PAY) / N, (_y + H - PAY) / N)


def _gurultu(rng, n, olcek, okt=3):
    t = np.zeros((n, n))
    gen = 1.0
    top = 0
    for o in range(okt):
        k = max(2, int(olcek * 2 ** o))
        a = rng.random((k, k))
        a = np.pad(a, ((0, 1), (0, 1)), mode='wrap')
        im = Image.fromarray((a * 255).astype('u1')).resize((n + n // k, n + n // k), Image.BICUBIC)
        t += np.asarray(im)[:n, :n] / 255.0 * gen
        top += gen
        gen *= 0.5
    return t / top


def uret(yol):
    rng = np.random.default_rng(11)
    img = np.ones((N, N, 3))
    em = np.zeros((N, N))
    M = H

    def koy(ad, a, e=None):
        i = ADLAR.index(ad)
        x, y = (i % 8) * H, (i // 8) * H
        if a.ndim == 2:
            a = np.repeat(a[..., None], 3, 2)
        img[y:y + H, x:x + H] = np.clip(a, 0, 1)
        if e is not None:
            em[y:y + H, x:x + H] = e

    X, Y = np.meshgrid(np.arange(M), np.arange(M))
    g1 = _gurultu(rng, M, 4, 4)
    g2 = _gurultu(rng, M, 16, 3)
    akinti = np.repeat(_gurultu(rng, M, 24, 3)[:1], M, 0)  # dikey akinti izleri

    def cizim(r=255):
        return Image.new('RGB', (M, M), (r, r, r) if isinstance(r, int) else r)

    koy('duz', 0.93 + 0.10 * (g1 - 0.5))

    # -- konteyner --
    def oluk(per, derin=0.24):
        f = (X % per) / per
        s = np.where(f < 0.38, 1.0, np.where(f < 0.5, 1 - derin * 1.25, np.where(f < 0.88, 1 - derin * 0.55, 1.08 - derin * 0.1)))
        return s
    pas = np.clip((g2 - 0.62) * 5, 0, 1) * np.clip((g1 - 0.45) * 4, 0, 1)
    pas_r = np.array([0.52, 0.34, 0.24])

    def kont(yazi=None, sut=20):
        a = oluk(M / sut) * (0.9 + 0.16 * (g1 - 0.5)) * (0.94 + 0.12 * (akinti - 0.5))
        a[:12] = 0.72
        a[-14:] = 0.55
        a[:, :9] = 0.7
        a[:, -9:] = 0.7
        a[12:15] *= 0.7
        a = np.repeat(a[..., None], 3, 2)
        if yazi:
            t = Image.new('L', (M, M), 0)
            d = ImageDraw.Draw(t)
            yazi(d)
            m = np.asarray(t)[..., None] / 255.0
            a = a * (1 - m) + m * np.minimum(1.6, a * 1.75)
        return a * (1 - pas[..., None] * 0.55) + pas_r * pas[..., None] * 0.55
    koy('kont_yan', kont())

    def logo1(d):
        d.rectangle((40, 90, 58, 150), fill=230)
        d.polygon([(70, 150), (92, 90), (114, 150)], fill=230)
        d.rectangle((126, 90, 200, 104), fill=230)
        d.rectangle((126, 136, 200, 150), fill=230)
        d.rectangle((126, 113, 180, 127), fill=230)

    def logo2(d):
        d.ellipse((28, 82, 92, 146), fill=235)
        d.ellipse((46, 100, 74, 128), fill=0)
        for k in range(4):
            d.rectangle((108 + k * 28, 96, 126 + k * 28, 134), fill=235)
    koy('kont_yan2', kont(logo1))
    koy('kont_yan3', kont(logo2))
    # uydurma tasima markalari: yazi 2 kat enlidir, kutu yuzunde (12.2 x 2.6 m) duzgun gorunur
    yt = os.path.join(os.path.dirname(__file__), '../../assets/fontlar/RobotoCondensed-Bold.ttf')
    for no, (ad, sekil) in enumerate(MARKA_AD):
        w = 1200
        im = Image.new('L', (w, 256), 0)
        d = ImageDraw.Draw(im)
        if sekil == 'gunes':
            for q in range(12):
                u = q * math.pi / 6
                d.line((170 + 62 * math.cos(u), 128 + 62 * math.sin(u), 170 + 92 * math.cos(u), 128 + 92 * math.sin(u)), fill=255, width=16)
            d.ellipse((124, 82, 216, 174), fill=255)
        elif sekil == 'kanat':
            for q in range(3):
                d.polygon([(70, 70 + q * 46), (270 - q * 44, 70 + q * 46), (230 - q * 44, 100 + q * 46), (100, 100 + q * 46)], fill=255)
        elif sekil == 'alev':
            d.polygon([(170, 30), (240, 130), (205, 215), (135, 215), (100, 130)], fill=255)
            d.polygon([(170, 110), (200, 165), (170, 212), (140, 165)], fill=0)
        elif sekil == 'cicek':
            for q in range(5):
                u = q * 2 * math.pi / 5 - math.pi / 2
                d.ellipse((170 + 52 * math.cos(u) - 40, 128 + 52 * math.sin(u) - 40, 170 + 52 * math.cos(u) + 40, 128 + 52 * math.sin(u) + 40), fill=255)
            d.ellipse((146, 104, 194, 152), fill=0)
        elif sekil == 'kristal':
            for q in range(3):
                u = q * math.pi / 3 + math.pi / 2
                d.line((170 - 92 * math.cos(u), 128 - 92 * math.sin(u), 170 + 92 * math.cos(u), 128 + 92 * math.sin(u)), fill=255, width=22)
            for q in range(6):
                u = q * math.pi / 3 + math.pi / 2
                for w in (-0.42, 0.42):
                    d.line((170 + 50 * math.cos(u), 128 + 50 * math.sin(u), 170 + 88 * math.cos(u + w), 128 + 88 * math.sin(u + w)), fill=255, width=14)
        elif sekil == 'yaprak':
            d.polygon([(170, 24), (194, 82), (250, 72), (226, 122), (262, 156), (206, 164), (186, 196), (178, 236), (162, 236), (154, 196), (134, 164), (78, 156), (114, 122), (90, 72), (146, 82)], fill=255)
        elif sekil == 'dalga':
            for q in range(3):
                d.line([(70 + t * 2, 78 + q * 48 + 16 * math.sin(t / 8.0)) for t in range(101)], fill=255, width=20)
        else:
            d.polygon([(170, 36), (262, 128), (170, 220), (78, 128)], fill=255)
            d.polygon([(170, 88), (210, 128), (170, 168), (130, 128)], fill=0)
        y = ImageFont.truetype(yt, 190)
        d.text((310, 128), ad, font=y, fill=255, anchor='lm')
        im = im.crop((40, 0, 330 + int(y.getlength(ad)), 256))
        en = min(228, int(im.size[0] * 0.155))     # yatayda 4.7 kat sikisik doku
        im = im.resize((en, 176), Image.LANCZOS)

        zem, yaz = [np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]) for h in MARKA[no]]
        t = Image.new('L', (M, M), 0)
        t.paste(im, ((M - en) // 2, 42))
        t = np.asarray(t)[..., None] / 255.0
        a = kont(None, 40)
        koy('marka_%d' % no, a * (zem * (1 - t) + yaz * t))
    k = cizim(205)
    d = ImageDraw.Draw(k)
    d.rectangle((4, 4, 251, 251), outline=(120,) * 3, width=10)
    d.line((128, 8, 128, 248), fill=(70,) * 3, width=5)
    for x in (44, 92, 164, 212):
        d.line((x, 14, x, 242), fill=(245,) * 3, width=5)
        d.line((x + 5, 14, x + 5, 242), fill=(120,) * 3, width=3)
        d.rectangle((x - 8, 140, x + 10, 152), fill=(90,) * 3)
    for y in (70, 128, 190):
        d.line((14, y, 122, y), fill=(165,) * 3, width=4)
        d.line((134, y, 242, y), fill=(165,) * 3, width=4)
    koy('kont_kapi', np.asarray(k) / 255.0 * (0.9 + 0.2 * (g1[..., None] - 0.5)))
    a = 0.86 + 0.10 * np.sign(np.sin(Y / M * 2 * np.pi * 16)) * 0.6 + 0.2 * (g1 - 0.5)
    a[:, :8] = a[:, -8:] = 0.65
    a[:8] = a[-8:] = 0.65
    a = np.repeat(a[..., None], 3, 2)
    koy('kont_ust', a * (1 - pas[..., None] * 0.7) + pas_r * pas[..., None] * 0.7)

    # -- yapi --
    a = 0.88 + 0.22 * (g1 - 0.5) + 0.10 * (g2 - 0.5)
    a[:3] = a[:, :3] = 0.66
    koy('beton', a * (0.9 + 0.2 * (akinti - 0.35)))
    a = 0.90 + 0.18 * (g1 - 0.5)
    kir = np.clip((akinti - 0.42) * 2.6, 0, 1) * np.linspace(1, 0.35, M)[:, None]
    a = a * (1 - 0.34 * kir)
    for y in range(0, M, 42):
        a[y:y + 2] *= 0.86
    koy('silo', a[..., None] * np.array([1.0, 0.985, 0.955]))

    def sac_yap(per, pasli):
        f = np.abs(((X % per) / per) * 2 - 1)
        a = 0.80 + 0.20 * f
        a[(X % per) < 2] = 0.62
        a = a * (0.92 + 0.22 * (g1 - 0.5)) * (0.93 + 0.14 * (akinti - 0.5))
        a[126:129] *= 0.75
        a = np.repeat(a[..., None], 3, 2)
        m = (np.clip((akinti - 0.5) * 4, 0, 1) * np.clip((g1 - 0.4) * 3, 0, 1))[..., None] * pasli
        return a * (1 - m) + np.array([0.55, 0.36, 0.25]) * m
    koy('sac', sac_yap(21.33, 0.18))
    koy('sac_pasli', sac_yap(21.33, 0.85))
    im = cizim((150, 84, 62))
    d = ImageDraw.Draw(im)
    for j in range(16):
        for i in range(-1, 9):
            x = i * 32 + (16 if j % 2 else 0)
            q = rng.integers(-18, 18)
            d.rectangle((x + 1, j * 16 + 1, x + 30, j * 16 + 14), fill=(160 + int(q), 88 + int(q) // 2, 66 + int(q) // 2))
    koy('tugla', np.asarray(im) / 255.0)

    def pencereli(duvar, pencereler, cerceve=(225, 225, 220), cam=(58, 78, 96), denizlik=True):
        im = cizim(duvar)
        d = ImageDraw.Draw(im)
        e = Image.new('L', (M, M), 0)
        de = ImageDraw.Draw(e)
        for (x0, y0, x1, y1, bol, yanar) in pencereler:
            d.rectangle((x0 - 5, y0 - 5, x1 + 5, y1 + 5), fill=tuple(int(q * 0.62) for q in duvar))
            d.rectangle((x0 - 2, y0 - 2, x1 + 4, y1 + 4), fill=cerceve)
            d.rectangle((x0, y0, x1, y1), fill=cam)
            d.polygon([(x0, y0), (x0 + (x1 - x0) * 0.6, y0), (x0, y0 + (y1 - y0) * 0.7)], fill=tuple(min(255, int(q * 1.55)) for q in cam))
            for b in range(1, bol):
                x = x0 + (x1 - x0) * b / bol
                d.line((x, y0, x, y1), fill=cerceve, width=4)
            if denizlik:
                d.rectangle((x0 - 8, y1 + 5, x1 + 8, y1 + 11), fill=tuple(int(q * 1.08) if q < 230 else 245 for q in duvar))
            if yanar:
                de.rectangle((x0, y0, x1, y1), fill=int(255 * yanar))
        a = np.asarray(im) / 255.0 * (0.94 + 0.16 * (g1[..., None] - 0.5))
        a[-6:] *= 0.8
        return a, np.asarray(e) / 255.0
    koy('ofis', *pencereli((212, 207, 196), [(14, 70, 118, 180, 3, 0.9), (138, 70, 242, 180, 3, 0.35)]))
    koy('konut', *pencereli((222, 200, 170), [(30, 60, 98, 176, 2, 0.8), (158, 60, 226, 176, 2, 0.0)]))
    koy('konut2', *pencereli((196, 128, 98), [(34, 56, 94, 176, 2, 0.0), (162, 56, 222, 176, 2, 0.85)]))
    koy('cam_serit', *pencereli((205, 203, 196), [(0, 64, 256, 196, 4, 0.75)], denizlik=False))
    im = cizim((196, 192, 182))
    d = ImageDraw.Draw(im)
    d.rectangle((24, 40, 232, 256), fill=(92, 104, 118))
    for y in range(48, 256, 16):
        d.line((24, y, 232, y), fill=(66, 76, 88), width=4)
    d.rectangle((18, 34, 238, 42), fill=(110, 108, 102))
    koy('depo_kapi', np.asarray(im) / 255.0 * (0.95 + 0.2 * (g1[..., None] - 0.5)))

    # -- metal, guverte --
    a = 0.90 + 0.16 * (g1 - 0.5) + 0.06 * (akinti - 0.5)
    a = np.repeat(a[..., None], 3, 2)
    m = np.clip((g2 - 0.66) * 5, 0, 1)[..., None] * 0.35
    koy('metal', a * (1 - m) + pas_r * m)
    a = 0.84 + 0.30 * (g1 - 0.5)
    a[::64] *= 0.8
    a[:, ::64] *= 0.8
    a = np.repeat(a[..., None], 3, 2)
    m = np.clip((g2 - 0.56) * 4, 0, 1)[..., None] * 0.4
    koy('guverte', a * (1 - m) + np.array([0.62, 0.45, 0.36]) * m)
    a = 0.92 + 0.12 * (g1 - 0.5)
    for x in range(0, M, 32):
        a[:, x:x + 4] = 0.72
        a[:, x + 4:x + 8] = 1.0
    a[:8] = a[-8:] = 0.68
    a = np.repeat(a[..., None], 3, 2)
    koy('ambar_kapak', a * (1 - m * 0.7) + np.array([0.5, 0.33, 0.25]) * m * 0.7)
    t = ((X + Y) // 32) % 2
    koy('tehlike', np.where(t[..., None] == 0, np.array([0.95, 0.74, 0.12]), np.array([0.14, 0.14, 0.15])))
    ince = rng.random((M, M))
    a = 0.70 + 0.42 * np.asarray(Image.fromarray((ince * 255).astype('u1')).filter(ImageFilter.GaussianBlur(1.1))) / 255.0
    koy('tane', np.clip(a + 0.35 * (g2 - 0.5), 0, 1.1))
    a = 0.82 + 0.22 * (g1 - 0.5) + 0.08 * (ince - 0.5)
    a[84:87] *= 0.78
    a[170:173] *= 0.78
    koy('bitum', a)
    koy('kaya', 0.72 + 0.7 * (g1 - 0.5) + 0.3 * (g2 - 0.5))
    a = 0.70 + 0.7 * (g2 - 0.5) + 0.25 * (ince - 0.5)
    koy('yaprak', a)
    a = 0.84 + 0.2 * (np.repeat(_gurultu(rng, M, 30, 2)[:, :1], M, 1) - 0.5) + 0.1 * (g1 - 0.5)
    a[::32] = 0.45
    a[1::32] = 0.55
    koy('ahsap', a)
    a = 0.95 + 0.08 * (g1 - 0.5)
    for y in (0, 64, 128, 192):
        a[y:y + 2] *= 0.86
    a[:, ::85] *= 0.9
    koy('tank', a * (1 - 0.18 * np.clip((akinti - 0.55) * 4, 0, 1)))
    koy('pencere_tek', *pencereli((235, 235, 230), [(50, 60, 206, 200, 2, 0.9)], denizlik=False))
    a = np.full((M, M), 0.85)
    a[(X % 24) < 8] = 0.35
    a[(Y % 64) < 10] = 0.9
    koy('izgara', a)
    im = cizim(235)
    d = ImageDraw.Draw(im)
    e = Image.new('L', (M, M), 0)
    de = ImageDraw.Draw(e)
    for i in range(3):
        x = 43 + i * 85
        d.ellipse((x - 20, 90, x + 20, 130), fill=(90, 92, 96))
        d.ellipse((x - 14, 96, x + 14, 124), fill=(34, 46, 60))
        if i != 1:
            de.ellipse((x - 14, 96, x + 14, 124), fill=230)
    koy('lombar', np.asarray(im) / 255.0 * (0.95 + 0.14 * (g1[..., None] - 0.5)), np.asarray(e) / 255.0)
    a = 0.93 + 0.12 * (g1 - 0.5)
    a[:, ::128] *= 0.92
    a[::85] *= 0.93
    a = np.repeat(a[..., None], 3, 2)
    m = (np.clip((akinti - 0.6) * 5, 0, 1) * np.clip((g1 - 0.35) * 3, 0, 1))[..., None] * 0.35
    koy('govde', a * (1 - m) + np.array([0.5, 0.36, 0.28]) * m)
    a = 0.93 + 0.08 * (g1 - 0.5)
    a[:4] = a[:, :4] = 0.7
    a[126:130] = 0.8
    koy('panel', a)
    a = 0.88 + 0.2 * (g1 - 0.5)
    for x in range(0, M, 32):
        a[:, x:x + 6] *= 0.72
    a[:12] = a[-12:] = 0.62
    koy('vagon', np.repeat(a[..., None], 3, 2) * (1 - m) + pas_r * m)
    f = (Y % 32) / 32.0
    a = (0.72 + 0.34 * f) * (0.9 + 0.12 * np.sin(X / M * 2 * np.pi * 12)) * (0.92 + 0.3 * (g2 - 0.5))
    koy('kiremit', a)
    koy('cadir', 0.95 + 0.06 * np.sin(X / M * 2 * np.pi * 4))
    koy('lastik', 0.16 + 0.06 * (g1 - 0.5))
    koy('far', np.full((M, M), 1.0), np.ones((M, M)))
    im = cizim((52, 72, 92))
    d = ImageDraw.Draw(im)
    d.polygon([(0, 0), (150, 0), (40, 256), (0, 256)], fill=(112, 142, 164))
    d.rectangle((0, 0, 255, 255), outline=(190, 192, 190), width=14)
    koy('kabin_cam', np.asarray(im) / 255.0, np.full((M, M), 0.35))
    koy('kum', 0.9 + 0.12 * (ince - 0.5) + 0.1 * (g1 - 0.5))
    koy('cakil', 0.62 + 0.55 * np.asarray(Image.fromarray((ince * 255).astype('u1')).filter(ImageFilter.GaussianBlur(1.8))) / 255.0 - 0.0)
    koy('cizgili', np.where((((X // 32) % 2) == 0)[..., None], np.array([0.95, 0.95, 0.93]), np.array([0.80, 0.22, 0.18])))
    out = np.dstack([np.clip(img, 0, 1), em])
    im = Image.fromarray((out * 255).astype('u1'), 'RGBA')
    im.save(yol)
    return im


if __name__ == '__main__':
    p = os.path.join(os.path.dirname(__file__), '../../assets/dokular/atlas.png')
    os.makedirs(os.path.dirname(p), exist_ok=True)
    uret(p)
    print('atlas yazildi', p)
