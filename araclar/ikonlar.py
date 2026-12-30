"""Arayuz simgelerini uretir (beyaz, saydam zemin, 128 px)."""
import math
import os

from PIL import Image, ImageDraw

K = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../assets/ikonlar')
S = 4


def yeni():
    im = Image.new('L', (128 * S, 128 * S), 0)
    return im, ImageDraw.Draw(im)


def p(*a):
    return [(x * S, y * S) for x, y in a]


def r(d, x0, y0, x1, y1, f=255, k=0):
    d.rounded_rectangle((x0 * S, y0 * S, x1 * S, y1 * S), k * S, fill=f)


def c(d, x, y, q, f=255):
    d.ellipse(((x - q) * S, (y - q) * S, (x + q) * S, (y + q) * S), fill=f)


def l(d, a, b, w, f=255):
    d.line(p(a, b), fill=f, width=int(w * S))


def gemi(d):
    d.polygon(p((12, 76), (116, 76), (100, 106), (28, 106)), fill=255)
    r(d, 24, 54, 44, 72); r(d, 48, 54, 68, 72); r(d, 48, 34, 68, 51); r(d, 74, 40, 100, 72)
    r(d, 82, 20, 92, 40); r(d, 79, 48, 95, 55, 0)


def vinc(d):
    r(d, 36, 40, 45, 112); r(d, 74, 40, 83, 112); r(d, 8, 38, 120, 48); r(d, 36, 74, 83, 81)
    d.polygon(p((74, 40), (83, 40), (82, 12), (75, 12)), fill=255)
    l(d, (78, 14), (118, 40), 4); l(d, (78, 14), (14, 40), 4); l(d, (104, 48), (104, 72), 4)
    d.pieslice((90 * S, 64 * S, 118 * S, 92 * S), 0, 180, fill=255); r(d, 94, 68, 114, 79)


def depo(d):
    for x in (12, 48, 84):
        r(d, x, 34, x + 32, 112); d.ellipse((x * S, 22 * S, (x + 32) * S, 46 * S), fill=255)
    r(d, 22, 56, 28, 100, 0); r(d, 58, 56, 64, 100, 0); r(d, 94, 56, 100, 100, 0)
    r(d, 8, 12, 120, 19)


def kamyon(d):
    r(d, 6, 38, 78, 88, 255, 4)
    d.polygon(p((82, 50), (104, 50), (121, 70), (121, 88), (82, 88)), fill=255)
    d.polygon(p((89, 56), (101, 56), (111, 69), (89, 69)), fill=0)
    for x in (28, 98):
        c(d, x, 92, 15, 0); c(d, x, 92, 11)
        c(d, x, 92, 4, 0)


def liman(d):
    d.polygon(p((64, 10), (120, 40), (64, 70), (8, 40)), fill=255)
    for y in (58, 78):
        d.polygon(p((8, y), (22, y - 7), (64, y + 16), (106, y - 7), (120, y), (64, y + 30)), fill=255)


def ayar(d):
    for i in range(8):
        a = math.pi * i / 4
        l(d, (64 + 30 * math.cos(a), 64 + 30 * math.sin(a)), (64 + 52 * math.cos(a), 64 + 52 * math.sin(a)), 20)
    c(d, 64, 64, 38); c(d, 64, 64, 17, 0)


def gunes(d):
    c(d, 64, 64, 25)
    for i in range(8):
        a = math.pi * i / 4
        l(d, (64 + 36 * math.cos(a), 64 + 36 * math.sin(a)), (64 + 54 * math.cos(a), 64 + 54 * math.sin(a)), 9)


def ay(d):
    c(d, 60, 64, 44); c(d, 82, 50, 38, 0)


def bulut_ciz(d, dy=0):
    c(d, 42, 74 + dy, 24); c(d, 68, 58 + dy, 30); c(d, 94, 76 + dy, 21); r(d, 42, 70 + dy, 94, 98 + dy, 255, 8)


def yagmur(d):
    bulut_ciz(d, -18)
    for x in (42, 66, 90):
        l(d, (x, 90), (x - 9, 114), 8)


def kum(d):
    """Kum firtinasi: savrulan seritler."""
    for y, a, b in ((30, 30, 112), (52, 12, 92), (74, 34, 118), (96, 16, 80)):
        r(d, a, y, b, y + 9, 255, 4)
        c(d, b - 2, y - 5, 10); c(d, b - 5, y - 4, 5, 0)
    for x, y in ((14, 34), (104, 56), (20, 78), (96, 100), (112, 98)):
        c(d, x, y, 4)


def anahtar(d):
    """Ingiliz anahtari."""
    l(d, (40, 88), (86, 42), 20)
    for x, y, a, b in ((92, 36, 104, 24), (34, 94, 22, 106)):
        c(d, x, y, 24); l(d, (x, y), (a + (a - x) , b + (b - y)), 17, 0)


def kilit(d):
    c(d, 64, 48, 28); c(d, 64, 48, 17, 0); r(d, 47, 48, 81, 60, 0)
    r(d, 36, 46, 47, 66); r(d, 81, 46, 92, 66); r(d, 26, 58, 102, 112, 255, 8); c(d, 64, 80, 8, 0); r(d, 60, 82, 68, 98, 0)


def kapat(d):
    l(d, (32, 32), (96, 96), 13); l(d, (96, 32), (32, 96), 13)


def saat(d):
    c(d, 64, 64, 50); c(d, 64, 64, 39, 0); l(d, (64, 64), (64, 38), 9); l(d, (64, 64), (84, 74), 9); c(d, 64, 64, 6)


def tamam(d):
    l(d, (24, 66), (52, 94), 15); l(d, (52, 94), (106, 34), 15)


def uyari(d):
    d.polygon(p((64, 14), (118, 110), (10, 110)), fill=255); r(d, 58, 46, 70, 82, 0, 4); c(d, 64, 95, 7, 0)


def bilgi(d):
    c(d, 64, 64, 52); r(d, 57, 56, 71, 96, 0, 3); c(d, 64, 38, 9, 0)


def duraklat(d):
    r(d, 34, 26, 54, 102, 255, 3); r(d, 74, 26, 94, 102, 255, 3)


def ok(d):
    d.polygon(p((22, 30), (106, 30), (64, 102)), fill=255)


def ton(d):
    c(d, 64, 30, 17); c(d, 64, 30, 8, 0); d.polygon(p((34, 44), (94, 44), (112, 110), (16, 110)), fill=255)


def takip(d):
    c(d, 64, 64, 46); c(d, 64, 64, 34, 0); c(d, 64, 64, 12)
    for a, b in (((64, 4), (64, 34)), ((64, 94), (64, 124)), ((4, 64), (34, 64)), ((94, 64), (124, 64))):
        l(d, a, b, 9)


def bant(d):
    r(d, 10, 66, 118, 84, 255, 9)
    for x in (24, 50, 78, 104):
        c(d, x, 75, 5, 0)
    d.polygon(p((22, 60), (34, 40), (46, 60)), fill=255); d.polygon(p((52, 60), (66, 34), (80, 60)), fill=255); d.polygon(p((84, 60), (95, 42), (106, 60)), fill=255)
    r(d, 26, 88, 33, 112); r(d, 95, 88, 102, 112)


def mudur(d):
    c(d, 64, 40, 21)
    d.pieslice((22 * S, 68 * S, 106 * S, 156 * S), 180, 360, fill=255)
    d.polygon(p((56, 70), (72, 70), (64, 104)), fill=0); d.polygon(p((60, 76), (68, 76), (70, 96), (64, 104), (58, 96)), fill=255)
    d.pieslice((40 * S, 12 * S, 88 * S, 56 * S), 180, 360, fill=255); r(d, 34, 31, 94, 38, 255, 3); r(d, 40, 38, 88, 42, 0)


def sozlesme(d):
    d.polygon(p((26, 10), (80, 10), (104, 34), (104, 118), (26, 118)), fill=255)
    d.polygon(p((80, 10), (80, 34), (104, 34)), fill=0); d.polygon(p((85, 16), (85, 29), (98, 29)), fill=255)
    for y in (46, 60, 74):
        r(d, 38, y, 92, y + 6, 0, 2)
    l(d, (40, 100), (52, 92), 5, 0); l(d, (52, 92), (62, 104), 5, 0); l(d, (62, 104), (88, 90), 5, 0)


def piyasa(d):
    for a, b in (((14, 92), (44, 62)), ((44, 62), (66, 80)), ((66, 80), (102, 38))):
        l(d, a, b, 11)
    c(d, 44, 62, 5.5); c(d, 66, 80, 5.5); d.polygon(p((82, 24), (116, 20), (114, 56)), fill=255)
    r(d, 10, 106, 118, 114, 255, 3)


def gelistir(d):
    d.polygon(p((64, 12), (108, 58), (82, 58), (82, 82), (46, 82), (46, 58), (20, 58)), fill=255)
    r(d, 46, 90, 82, 98, 255, 2); r(d, 46, 105, 82, 113, 255, 2)


def yildiz(d):
    q = []
    for i in range(10):
        a = -math.pi / 2 + math.pi * i / 5
        k = 56 if i % 2 == 0 else 24
        q.append((64 + k * math.cos(a), 68 + k * math.sin(a)))
    d.polygon(p(*q), fill=255)


def kasa(d):
    r(d, 10, 34, 118, 98, 255, 7); r(d, 18, 42, 110, 90, 0, 4); r(d, 24, 48, 104, 84, 255, 3); c(d, 64, 66, 13, 0); c(d, 64, 66, 6)


def kar(d):
    for i in range(3):
        a = math.pi / 3 * i + math.pi / 2
        u = (math.cos(a), math.sin(a))
        l(d, (64 - 52 * u[0], 64 - 52 * u[1]), (64 + 52 * u[0], 64 + 52 * u[1]), 8)
        for s in (1, -1):
            for e in (0.55, -0.55):
                b = math.atan2(u[1] * s, u[0] * s) + math.pi + e * 1.3
                k = (64 + 32 * s * u[0], 64 + 32 * s * u[1])
                l(d, k, (k[0] - 20 * math.cos(b), k[1] - 20 * math.sin(b)), 7)


def istif(d):
    for x, y in ((8, 82), (66, 82), (37, 50), (37, 18)):
        r(d, x, y, x + 54, y + 28, 255, 3)
        for i in range(4):
            r(d, x + 9 + i * 10, y + 7, x + 13 + i * 10, y + 21, 0)


def damla(d):
    d.polygon(p((64, 8), (98, 66), (30, 66)), fill=255); c(d, 64, 82, 37)
    d.arc((42 * S, 60 * S, 88 * S, 106 * S), 95, 175, fill=0, width=7 * S)


def boru(d):
    r(d, 6, 44, 74, 70); r(d, 56, 44, 82, 118); r(d, 4, 36, 18, 78, 255, 3); r(d, 48, 104, 90, 118, 255, 3)
    r(d, 34, 22, 42, 44); r(d, 20, 14, 56, 24, 255, 4); c(d, 106, 58, 7); c(d, 112, 82, 5); c(d, 102, 36, 5)


def temizlik(d):
    d.arc((14 * S, 14 * S, 114 * S, 114 * S), 200, 330, fill=255, width=11 * S)
    d.arc((14 * S, 14 * S, 114 * S, 114 * S), 20, 150, fill=255, width=11 * S)
    d.polygon(p((122, 30), (112, 62), (88, 40)), fill=255); d.polygon(p((6, 98), (16, 66), (40, 88)), fill=255)
    d.polygon(p((64, 38), (80, 66), (48, 66)), fill=255); c(d, 64, 72, 17)


def tren(d):
    r(d, 28, 10, 100, 92, 255, 14); r(d, 38, 26, 90, 54, 0, 4); c(d, 46, 74, 7, 0); c(d, 82, 74, 7, 0)
    l(d, (44, 92), (22, 118), 8); l(d, (84, 92), (106, 118), 8); r(d, 32, 102, 96, 109)


def magaza(d):
    d.polygon(p((14, 44), (26, 14), (102, 14), (114, 44)), fill=255)
    for k in range(4):
        d.pieslice(((14 + 25 * k) * S, 32 * S, (39 + 25 * k) * S, 58 * S), 0, 180, fill=255 if k % 2 == 0 else 160)
    r(d, 22, 62, 106, 114); r(d, 34, 72, 62, 96, 0); r(d, 72, 72, 92, 114, 0)


def video(d):
    r(d, 10, 26, 118, 102, 255, 14)
    d.polygon(p((50, 44), (86, 64), (50, 84)), fill=0)


def hediye(d):
    r(d, 12, 44, 116, 62, 255, 3); r(d, 20, 68, 108, 116, 255, 3)
    r(d, 58, 44, 70, 116, 0)
    for s in (-1, 1):
        d.ellipse(((64 + s * 20 - 18) * S, 14 * S, (64 + s * 20 + 18) * S, 42 * S), fill=255)
        d.ellipse(((64 + s * 20 - 9) * S, 21 * S, (64 + s * 20 + 9) * S, 35 * S), fill=0)


for ad, f in dict(magaza=magaza, video=video, hediye=hediye, damla=damla, boru=boru, temizlik=temizlik, tren=tren, kar=kar, istif=istif, bant=bant, mudur=mudur, sozlesme=sozlesme, piyasa=piyasa, gelistir=gelistir, yildiz=yildiz, kasa=kasa,
                  gemi=gemi, vinc=vinc, depo=depo, kamyon=kamyon, liman=liman, ayar=ayar, gunes=gunes, ay=ay,
                  bulut=bulut_ciz, yagmur=yagmur, kum=kum, anahtar=anahtar, kilit=kilit, kapat=kapat, saat=saat, tamam=tamam, uyari=uyari,
                  bilgi=bilgi, duraklat=duraklat, ok=ok, ton=ton, takip=takip).items():
    im, d = yeni()
    f(d)
    a = im.resize((128, 128), Image.LANCZOS)
    o = Image.new('RGBA', (128, 128), (255, 255, 255, 0))
    o.putalpha(a)
    o.save(os.path.join(K, ad + '.png'))
print('simgeler yazildi')
