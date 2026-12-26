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


for ad, f in dict(gemi=gemi, vinc=vinc, depo=depo, kamyon=kamyon, liman=liman, ayar=ayar, gunes=gunes, ay=ay,
                  bulut=bulut_ciz, yagmur=yagmur, kilit=kilit, kapat=kapat, saat=saat, tamam=tamam, uyari=uyari,
                  bilgi=bilgi, duraklat=duraklat, ok=ok, ton=ton, takip=takip).items():
    im, d = yeni()
    f(d)
    a = im.resize((128, 128), Image.LANCZOS)
    o = Image.new('RGBA', (128, 128), (255, 255, 255, 0))
    o.putalpha(a)
    o.save(os.path.join(K, ad + '.png'))
print('simgeler yazildi')
