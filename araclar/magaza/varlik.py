"""App Store sayfasinin genis baslik gorseli (3840x1646) ve arama sonucu gorselleri (3840x2560).

Kullanim: python3 araclar/magaza/varlik.py BASLIK_KARE.png ARAMA_KARE.png
Kareler test/goruntu/oyna.tscn ile alinir (varlik_cek.sh). Cikti magaza/varlik/baslik.png ve arama_<dil>.jpg
Onemli kisimlar Apple'in guvenli alaninda kalir: baslik 1097,493 1646x661; arama 836,765 2168x1030.
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageFont
from scipy import ndimage

KOK = os.path.abspath(os.path.join(os.path.dirname(__file__), '../..'))
FONT = os.path.join(KOK, 'assets/fontlar/RobotoCondensed-Bold.ttf')
CIK = os.path.join(KOK, 'magaza/varlik')


def gok(h, w, ufuk, duz):
    """Ufukta karenin kendi rengi, yukari dogru acik mavi; yumusak bulutlar ve sicak bir isik."""
    y = np.clip(1.0 - np.arange(h) / ufuk, 0, 1)[:, None, None]
    taban = np.array([236, 226, 208.]) * .45 + duz * .55
    ust = np.array([38, 118, 196.])
    g = taban + (ust - taban) * y ** .75
    r = np.random.default_rng(4)
    b = np.zeros((h, w))
    for k, a in ((5, 1.), (11, .55), (23, .3), (47, .16)):
        n = r.random((k + 3, int(k * w / h * .45) + 3))
        b += a * np.asarray(Image.fromarray((n * 255).astype('uint8')).resize((w, h), Image.BICUBIC), float) / 255
    b = np.clip((b / 2.01 - .53) / .22, 0, 1)
    b = (b * b * (3 - 2 * b))[..., None] * np.clip(y * 2.2, 0, 1) * .75
    g = g * (1 - b) + np.array([255, 252, 246.]) * b
    yy, xx = np.mgrid[0:h, 0:w]
    s = np.exp(-(((xx - w * .8) / (w * .28)) ** 2 + ((yy - ufuk * .75) / (h * .3)) ** 2))[..., None] * .45
    return g * (1 - s) + np.array([255, 240, 208.]) * s


def isle(yol):
    a = np.asarray(Image.open(yol).convert('RGB'), float)
    h, w = a.shape[:2]
    duz = a[4, 4]
    uz = np.abs(a - duz).max(2)
    et, _ = ndimage.label(uz < 3)
    ust = np.isin(et, np.setdiff1d(np.unique(et[:3]), [0]))
    # halatlarin arasinda kalan kucuk gok parcalari da gokten sayilir
    ufuk = int(np.where(ust.any(1))[0].max())
    ust |= (uz < 3) & (np.arange(h)[:, None] < ufuk)
    kenar = ndimage.binary_dilation(ust, iterations=2)
    m = np.where(ust, 1., np.where(kenar, np.clip(1 - uz / 90, 0, 1), 0.))[..., None]
    a = np.clip(a + (gok(h, w, ufuk, duz) - duz) * m, 0, 255)
    i = Image.fromarray(a.astype('uint8'))
    i = ImageEnhance.Color(i).enhance(1.16)
    i = ImageEnhance.Brightness(i).enhance(1.07)
    i = ImageEnhance.Contrast(i).enhance(1.07)
    return i.filter(ImageFilter.UnsharpMask(2.2, 60, 2))


def satirla(c, yazi, f, en):
    """Iki satira en dengeli bolme."""
    k = yazi.split()
    if len(k) == 1:
        return [yazi]
    s = min((max(c.textlength(' '.join(k[:i]), f), c.textlength(' '.join(k[i:]), f)), i) for i in range(1, len(k)))
    return [' '.join(k[:s[1]]), ' '.join(k[s[1]:])]


def main():
    os.makedirs(CIK, exist_ok=True)
    b = isle(sys.argv[1])
    assert b.size == (3840, 1646)
    b.save(os.path.join(CIK, 'baslik.png'), optimize=True)
    t = isle(sys.argv[2])
    assert t.size == (3840, 2560)
    for d, m in json.load(open(os.path.join(KOK, 'magaza/metin.json')))['diller'].items():
        i = t.copy()
        c = ImageDraw.Draw(i)
        n = 232
        while True:
            f = ImageFont.truetype(FONT, n)
            l = satirla(c, m['goruntu'][0], f, 1180)
            if max(c.textlength(x, f) for x in l) <= 1180:
                break
            n -= 4
        ara = int(n * 1.06)
        alt = 1775
        golge = Image.new('L', i.size, 0)
        gc = ImageDraw.Draw(golge)
        yer = [(2984, alt - ara * (len(l) - 1 - k)) for k in range(len(l))]
        for x, p in zip(l, yer):
            gc.text((p[0], p[1] + 10), x, 255, f, anchor='rs')
        golge = golge.filter(ImageFilter.GaussianBlur(26)).point(lambda v: min(255, int(v * 1.5)))
        i.paste((4, 26, 44), (0, 0), golge.point(lambda v: int(v * .8)))
        for x, p in zip(l, yer):
            c.text(p, x, (255, 255, 255), f, anchor='rs')
        i.save(os.path.join(CIK, f'arama_{d}.jpg'), quality=91, subsampling=0)
        print(d, n, l)


if __name__ == '__main__':
    main()
