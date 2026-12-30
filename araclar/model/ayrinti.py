"""Vinc, silo ve fabrikaya eklenen ayrintilar ile gelistirme kademelerinin gorunen parcalari (kademe.glb)."""
import math

import numpy as np

import modeller as M
from kit import Ag, rgb

IKAZ = (1.0, 0.16, 0.10)
ACIK = rgb('dfe4e6')
LAMBA = (1, 0.97, 0.85)


def halka(m, x, y, z, r, renk, eksen='x', w=0.3, n=16, dis=5):
    """Dik duran jant: cember, gobek ve kollar."""
    P = (lambda a, q: (x, y + q * math.sin(a), z + q * math.cos(a))) if eksen == 'x' else (lambda a, q: (x + q * math.cos(a), y + q * math.sin(a), z))
    for i in range(n):
        m.cubuk(P(2 * math.pi * i / n, r), P(2 * math.pi * (i + 1) / n, r), w, w * 1.6, renk, uc=False)
    for i in range(dis):
        m.cubuk(P(2 * math.pi * i / dis, 0.1), P(2 * math.pi * i / dis, r), w * 0.7, renk=renk, uc=False)


def ikaz(m, x, y, z, boy=0.5):
    m.silindir((x, y, z), (x, y + 0.35, z), boy * 0.5, boy * 0.5, 6, renk=M.KOYU)
    m.silindir((x, y + 0.35, z), (x, y + 0.35 + boy, z), boy * 0.42, boy * 0.3, 6, renk=IKAZ)


def merdiven_kafes(m, x, y0, y1, z, yon=(1, 0), renk=M.SARI):
    """Duvara dayali emniyet kafesli dik merdiven; yon: duvardan disari."""
    dx, dz = yon
    for s in (0.32, -0.32):
        m.cubuk((x - dz * s, y0, z + dx * s), (x - dz * s, y1, z + dx * s), 0.09, renk=renk, uc=False)
    n = int((y1 - y0) / 1.1)
    for i in range(n):
        y = y0 + 0.5 + i * 1.1
        m.cubuk((x - dz * 0.32, y, z + dx * 0.32), (x + dz * 0.32, y, z - dx * 0.32), 0.07, renk=renk, uc=False)
        if y > y0 + 2.2 and i % 2 == 0:
            a, b = (x - dz * 0.45 + dx * 0.8, z + dx * 0.45 + dz * 0.8), (x + dz * 0.45 + dx * 0.8, z - dx * 0.45 + dz * 0.8)
            m.cubuk((x - dz * 0.45, y, z + dx * 0.45), (a[0], y, a[1]), 0.07, renk=renk, uc=False)
            m.cubuk((a[0], y, a[1]), (b[0], y, b[1]), 0.07, renk=renk, uc=False)
            m.cubuk((b[0], y, b[1]), (x + dz * 0.45, y, z - dx * 0.45), 0.07, renk=renk, uc=False)


def rihtim_vinci(m, ray0, ray1, gz, boom_y, on, arka, tepe, renk, ev, olc, ikinci):
    """Rihtim vinclerinin ortak donanimi: kablo tamburu, pano odasi, yuruyus yollari, ikaz lambalari, bom ucu, kablo perdesi."""
    # kablo tamburu ve pano odasi
    halka(m, ray1 - 1.5, 5.6, -gz * 0.96, 2.1, ikinci, w=0.32)
    m.silindir((ray1 - 1.9, 5.6, -gz * 0.96), (ray1 - 1.1, 5.6, -gz * 0.96), 0.95, 0.95, 10, renk=M.KOYU, alt=True, ust_renk=M.GRI)
    m.kutu(ray1, 2.6, -gz * 0.32, 2.3, 3.0, 4.6, 'panel', M.BEYAZ, ust='duz', ust_renk=ikinci)
    m.kutu(ray1 + 1.18, 2.9, -gz * 0.32, 0.08, 1.9, 1.0, 'duz', renk)
    # bacaklarda baglanti bilezikleri ve kapi kirisi kose takviyeleri
    for s in (1, -1):
        for x in (ray0, ray1):
            for y, f in ((8.4, 0.955), (20.0, 0.89)):
                m.kutu(x, y, s * gz * f, 1.95 * olc, 0.5, 1.95 * olc, 'duz', tuple(q * 0.72 for q in renk), alt=True)
        y = boom_y - 1.8
        m.cubuk((ray0, y - 4.6, s * gz * 0.875), (ray0, y - 0.4, s * gz * 0.55), 0.6 * olc, renk=renk)
        # ayaklar arasi yuruyus yolu
        m.kutu((ray0 + ray1) / 2, 14.75, s * (gz * 0.93 + 0.9), abs(ray1 - ray0) - 1.4, 0.14, 1.2, 'izgara', M.GRI)
        m.korkuluk([(ray1 + 0.8, 14.85, s * (gz * 0.93 + 1.45)), (ray0 - 0.8, 14.85, s * (gz * 0.93 + 1.45))], 1.05, M.SARI, 3.4, 0.09)
        # bom boyunca yuruyus yolu ve bom ucunda kirmizi beyaz bant
        m.kutu((arka + on) / 2, boom_y + 0.86, s * 3.25, on - arka - 2, 0.12, 0.95, 'izgara', M.GRI)
        for i in range(4):
            m.kutu(on - 1.4 - i * 1.7, boom_y - 1.0 * olc, s * 2.6, 1.7, 2.0 * olc, 1.0 * olc, 'duz', M.KIRMIZI if i % 2 == 0 else M.BEYAZ, alt=True)
        # bomun menteseleri
        m.silindir((ray0 + 2.2, boom_y + 0.2, s * 2.0), (ray0 + 2.2, boom_y + 0.2, s * 3.3), 1.15 * olc, 1.15 * olc, 10, renk=M.KOYU, alt=True, ust_renk=ikinci)
        ikaz(m, on - 0.6, boom_y + 1.0, s * 2.6, 0.6)
        ikaz(m, ray0 - 1.5, tepe + 0.6, s * 2.3, 0.75)
        # tepe makaralari
        m.silindir((ray0 - 0.7, tepe + 0.2, s * 1.0 - 0.25), (ray0 - 0.7, tepe + 0.2, s * 1.0 + 0.25), 0.95, 0.95, 10, renk=M.SARI, alt=True, ust_renk=M.KOYU)
    # tepe sahanligi
    m.kutu(ray0 - 2.9, tepe - 0.2, 0, 2.2, 0.14, 5.4, 'izgara', M.GRI)
    m.korkuluk([(ray0 - 2.0, tepe, 2.7), (ray0 - 4.0, tepe, 2.7), (ray0 - 4.0, tepe, -2.7), (ray0 - 2.0, tepe, -2.7)], 1.1, M.SARI, 1.8, 0.09)
    # bom altinda kablo perdesi
    x = arka + 12.0
    while x < on - 9:
        for a, b in (((x, boom_y - 1.0), (x + 1.3, boom_y - 3.0)), ((x + 1.3, boom_y - 3.0), (x + 2.6, boom_y - 1.0))):
            m.cubuk((a[0], a[1], -3.7), (b[0], b[1], -3.7), 0.15, renk=M.KOYU, uc=False)
        x += 2.6
    m.cubuk((arka + 11, boom_y - 0.9, -3.7), (on - 7, boom_y - 0.9, -3.7), 0.2, renk=M.GRI, uc=False)
    # makine dairesi: kapi, panjurlar, cati korkulugu, klimalar, sirket levhasi
    hx = arka + 8
    for s in (1, -1):
        for i in range(3):
            m.kutu(hx - 3.4 + i * 1.7, boom_y + 3.8, s * 3.74, 1.2, 1.3, 0.1, 'izgara', M.GRI)
        m.kutu(hx + 3.6, boom_y + 1.2, s * 3.74, 1.3, 2.6, 0.1, 'duz', ikinci)
    m.korkuluk([(hx - 5.2, boom_y + 6, 3.4), (hx + 5.2, boom_y + 6, 3.4), (hx + 5.2, boom_y + 6, -3.4), (hx - 5.2, boom_y + 6, -3.4), (hx - 5.2, boom_y + 6, 3.4)], 0.95, M.SARI, 2.6, 0.08)
    for i in (-1, 1):
        m.kutu(hx - 2.6, boom_y + 6.0, i * 1.5, 1.7, 1.0, 1.7, 'izgara', M.BEYAZ, ust_renk=ACIK)
    m.cubuk((hx + 4.4, boom_y + 6, -2.6), (hx + 4.4, boom_y + 9.4, -2.6), 0.12, renk=M.KIRMIZI, uc=False)
    # arka bacakta emniyet kafesli merdiven
    merdiven_kafes(m, ray1 - 1.0 * olc, 15.0, boom_y - 1.2, -gz * 0.89, (-1, 0))


def silo_dilimi(m, r, yuk, ara, zf):
    """Havalandirma borulari, renkli kusak, filtreler ve kapi."""
    mavi = rgb('2f74b8')
    for s in (1, -1):
        z = s * ara / 2
        m.silindir((0, yuk - 4.4, z), (0, yuk - 2.6, z), r + 0.05, r + 0.05, 20, renk=mavi, ust=False)
        m.silindir((0, yuk - 2.2, z), (0, yuk - 1.8, z), r + 0.05, r + 0.05, 20, renk=M.SARI, ust=False)
        # tepe filtresi ve davlumbazi
        m.kutu(-2.3, yuk + 0.7, z + s * 2.0, 1.7, 1.9, 1.5, 'panel', M.BEYAZ, ust='duz', ust_renk=mavi)
        m.cubuk((-2.3, yuk + 2.6, z + s * 2.0), (-2.3, yuk + 3.5, z + s * 2.0), 0.4, renk=M.GRI)
    # iki silo arasindaki girintide inen havalandirma borusu ve kaidedeki fan
    x, z = ara / 2, zf - 2.4
    m.silindir((x, 4.6, z), (x, yuk - 0.4, z), 0.42, 0.42, 8, renk=rgb('d9b13c'), ust=False)
    for y in (9.5, 16.0, 22.5):
        m.silindir((x, y, z), (x, y + 0.45, z), 0.62, 0.62, 8, renk=M.KOYU)
    m.kutu(x, 3.4, z + 0.6, 2.0, 1.5, 1.9, 'panel', mavi, ust_renk=mavi)
    m.silindir((x, 4.15, z + 1.5), (x, 4.15, z + 1.75), 0.62, 0.62, 10, renk=M.KOYU, ust_renk=M.GRI)
    # kaide kapisi, kapi lambasi ve numara levhasi yeri
    kz = ara + 0.55
    m.kutu(-3.3, 0, kz, 1.5, 2.4, 0.16, 'duz', mavi)
    m.kutu(-3.3, 2.6, kz + 0.1, 0.6, 0.3, 0.4, 'far', LAMBA, alt=True)
    m.kutu(-3.6, 19.4, zf - 1.05, 2.7, 2.7, 0.24, 'duz', mavi, alt=True)
    # cati galerisinin havalandirma bacalari
    m.silindir((2.2, yuk + 4.7, 0), (2.2, yuk + 6.0, 0), 0.7, 0.7, 8, renk=ACIK, ust=False)
    m.silindir((2.2, yuk + 6.0, 0), (2.2, yuk + 6.7, 0), 1.05, 0.2, 8, renk=mavi)


def silo_kulesi(m, yuk):
    """Asansor kulesinin dis donanimi."""
    mavi = rgb('2f74b8')
    m.kutu(0, yuk + 7.2, 0, 9.6, 3.6, 11.2, 'duz', mavi)
    m.kutu(0, yuk + 10.8, 0, 9.62, 0.5, 11.22, 'duz', M.SARI)
    # yangin merdiveni: dogu yuzunde zikzak
    x = 5.5
    for i in range(8):
        y0, y1 = 0.2 + i * 4.2, 0.2 + (i + 1) * 4.2
        a, b = (-3.9, -0.9) if i % 2 == 0 else (-0.9, -3.9)
        m.cubuk((x, y0, a), (x, y1, b), 0.9, 0.16, rgb('c8ccd0'))
        m.cubuk((x + 0.45, y0 + 1.0, a), (x + 0.45, y1 + 1.0, b), 0.1, renk=M.SARI, uc=False)
        m.kutu(x, y1 - 0.1, b, 1.4, 0.14, 1.3, 'izgara', M.GRI)
        m.cubuk((x + 0.7, y1, b - 0.65), (x + 0.7, y1 + 1.05, b - 0.65), 0.09, renk=M.SARI, uc=False)
    m.korkuluk([(-4.9, yuk + 14.8, 5.6), (4.9, yuk + 14.8, 5.6), (4.9, yuk + 14.8, -5.6)], 1.1, M.SARI, 2.4, 0.09)
    ikaz(m, 2.6, yuk + 23.0, 2, 0.8)
    m.silindir((-3.4, yuk + 14.8, 4.0), (-3.4, yuk + 16.8, 4.0), 0.8, 0.8, 10, renk=ACIK, ust=False)
    m.silindir((-3.4, yuk + 16.8, 4.0), (-3.4, yuk + 17.5, 4.0), 1.2, 0.2, 10, renk=mavi)
    for i in range(2):
        m.kutu(4.9, 1.0 + i * 0.0, 3.2, 0.3, 2.8, 2.2, 'duz', mavi)


def siklon(m, x, z, y, r=1.3, renk=ACIK):
    """Toz siklonu: govde, konik alt, cikis borusu."""
    m.silindir((x, y, z), (x, y + 2.4, z), 0.35, r, 12, renk=renk, ust=False)
    m.silindir((x, y + 2.4, z), (x, y + 5.0, z), r, r, 12, 'metal', renk)
    m.silindir((x, y + 5.0, z), (x, y + 6.2, z), r * 0.45, r * 0.45, 8, renk=M.GRI)


def fabrika(m, F):
    """Yem fabrikasinin sabit donanimi."""
    yesil, koyu, turuncu = rgb('4f8a5b'), rgb('3c6b47'), rgb('e0a23a')
    x, z = F['kule']
    # degirmen: cam asansor, cati makineleri, dis merdiven, siklonlar
    m.kutu(x + 6.0, 0, z + 7.1, 2.8, 27, 1.4, 'cam_serit', rgb('dfe8ea'), doseme=(2.8, 3.0), ust='duz', ust_renk=yesil)
    m.korkuluk([(x - 7.2, 27.1, z + 6.2), (x + 7.2, 27.1, z + 6.2), (x + 7.2, 27.1, z - 6.2)], 1.1, M.SARI, 2.4, 0.09)
    for i, (a, b) in enumerate(((-5.6, 4.0), (5.6, 4.4), (5.6, -1.0))):
        m.kutu(x + a, 27, z + b, 2.0, 1.3, 2.0, 'izgara', M.BEYAZ, ust_renk=ACIK)
    m.kafes((x, 31.4, z), (x, 38.5, z), 0.8, 0.8, 5, M.KIRMIZI, 0.13, 0.08)
    ikaz(m, x, 38.4, z, 0.8)
    for i in range(6):
        y0, y1 = i * 4.4, (i + 1) * 4.4
        a, b = (-4.6, -0.8) if i % 2 == 0 else (-0.8, -4.6)
        m.cubuk((x + 8.4, y0, z + a), (x + 8.4, y1, z + b), 0.9, 0.15, rgb('c8ccd0'))
        m.cubuk((x + 8.85, y0 + 1, z + a), (x + 8.85, y1 + 1, z + b), 0.1, renk=M.SARI, uc=False)
        m.kutu(x + 8.4, y1 - 0.1, z + b, 1.4, 0.14, 1.3, 'izgara', M.GRI)
    for q in (-31.5, -17.0):
        siklon(m, x + q, z - 4.6, 6.4)
        m.cubuk((x + q, 12.4, z - 4.6), (x + q, 12.4, z - 9.0), 0.6, renk=ACIK)
        for s in (-0.9, 0.9):
            m.cubuk((x + q + s, 0, z - 4.0), (x + q + s, 9.0, z - 4.0), 0.22, renk=koyu)
    # salon catisinda havalandirma, ambarda gunes paneli
    for i in range(4):
        a = x - 35 + i * 7.2
        m.silindir((a, 10.6, z - 9.6), (a, 11.9, z - 9.6), 0.75, 0.75, 8, renk=ACIK, ust=False)
        m.silindir((a, 11.9, z - 9.6), (a, 12.5, z - 9.6), 1.1, 0.2, 8, renk=yesil)
    # yukleme peronu: sacak, kapi numaralari, kasa kamyonlari
    m.kutu(x - 25, 4.6, z + 18.0, 20, 0.3, 3.4, 'cadir', yesil, alt=True)
    for i in range(5):
        m.cubuk((x - 34.4 + i * 4.7, 0.9, z + 19.4), (x - 34.4 + i * 4.7, 4.6, z + 19.4), 0.2, renk=koyu, uc=False)
    # su deposu, trafo ve boru koprusu
    m.silindir((-39, 0, -241), (-39, 6.4, -241), 3.4, 3.4, 18, 'tank', rgb('dfe6e8'), ust=False)
    m.silindir((-39, 6.4, -241), (-39, 7.5, -241), 3.55, 0.5, 18, renk=yesil)
    merdiven_kafes(m, -36.0, 0.2, 7.2, -239.4, (0.9, 0.4))
    m.kutu(-40, 0, -231, 5.0, 2.6, 3.4, 'panel', M.BEYAZ, ust='duz', ust_renk=turuncu)
    m.kutu(-40, 0.4, -229.25, 1.4, 1.8, 0.1, 'tehlike')
    for q, r in ((0.0, rgb('d9b13c')), (0.7, rgb('3fae9c'))):
        m.cubuk((-42.2, 5.6 + q, -241), (x + 7.4, 5.6 + q, -241 + 13), 0.4, renk=r)
    # bekleyen yem kamyonu ve cuvallar
    k = M.cekici(turuncu)
    m.ekle(k, (-40.5, 0, -212.4), 0)
    m.ekle(M.dorse_tahil(yesil), (-40.5, 0, -212.4), 0)
    for i in range(3):
        for j in range(2):
            m.kutu(x + 2.0 + i * 2.2, 0.0, z + 12.2 + j * 2.2, 1.7, 0.18, 1.7, 'ahsap', rgb('8a6a48'))
            for h in range(3 - (i + j) % 2):
                m.kutu(x + 2.0 + i * 2.2, 0.18 + h * 0.5, z + 12.2 + j * 2.2, 1.55 - 0.05 * h, 0.48, 1.55, 'cadir', (rgb('e9dfc2'), turuncu, rgb('cfe0c8'))[(i + j) % 3])


def fabrika_ek(f1, f2, f3, cuval, F):
    """Yeni uretim hatlarinin ve paketlemenin donanimi; cuval: bant ustunde oyunun yuruttugu parca (orijinde)."""
    yesil, koyu, turuncu = rgb('4f8a5b'), rgb('3c6b47'), rgb('e0a23a')
    x, z = F['kule']
    for m, h, l in ((f1, 18.4, [F['silo'][0], *F['silo_ek'][:1]]), (f1, 18.4, [F['silo'][1], *F['silo_ek'][1:2]]), (f2, 21.4, F['silo_ek'][2:])):
        # silo tepelerini baglayan yuruyus yolu ve bant
        (a, b), (c, d) = l
        m.cubuk((a, h, b), (c, h, d), 1.5, 0.2, M.GRI, 'izgara')
        L = math.hypot(c - a, d - b)
        ux, uz = (c - a) / L, (d - b) / L
        for s in (1, -1):
            m.korkuluk([(a - uz * s * 0.75, h + 0.1, b + ux * s * 0.75), (c - uz * s * 0.75, h + 0.1, d + ux * s * 0.75)], 1.0, M.SARI, 2.6, 0.09)
    for m, (a, b), h in ((f1, F['silo_ek'][0], 17.0), (f2, F['silo_ek'][2], 20.0)):
        # kovali elevator
        m.kutu(a - 5.4, 0, b + 1.0, 1.3, h + 4.0, 1.0, 'panel', M.BEYAZ)
        m.kutu(a - 5.4, h + 4.0, b + 1.0, 1.9, 1.5, 1.5, 'duz', yesil)
        m.cubuk((a - 5.4, h + 4.2, b + 1.0), (a, h + 0.6, b), 0.6, renk=yesil)
    for k in range(4):
        for y in (3.0, 10.0, 16.0):
            f2.kutu(x + 7.55, y, z - 15.2 + k * 2.5, 0.12, 2.2, 1.5, 'cam_serit', rgb('dfe8ea'))
    for a in (-4.5, 0.5, 5.0):
        f2.kutu(x + a, 21, z - 11.0, 2.2, 1.3, 2.2, 'izgara', M.BEYAZ)
    siklon(f2, x - 3.0, z - 14.5, 21.4, 1.2)
    # paketleme binasi: kapilar, cati fanlari, yuruyen bant
    for i in range(2):
        f3.kutu(x - 51.6 + i * 6.6, 0, z - 4.94, 3.6, 4.0, 0.16, 'depo_kapi', M.BEYAZ)
        f3.silindir((x - 51.6 + i * 6.6, 8.0, z - 14), (x - 51.6 + i * 6.6, 9.2, z - 14), 0.9, 0.9, 8, renk=ACIK, ust=False)
        f3.silindir((x - 51.6 + i * 6.6, 9.2, z - 14), (x - 51.6 + i * 6.6, 9.9, z - 14), 1.3, 0.2, 8, renk=turuncu)
    bx = x - 39.6
    f3.kutu(bx, 0.85, z + 5.6, 1.3, 0.22, 21.0, 'duz', M.KOYU)
    for s in (1, -1):
        f3.cubuk((bx + s * 0.72, 1.0, z - 4.9), (bx + s * 0.72, 1.0, z + 16.1), 0.14, 0.4, turuncu)
        for i in range(6):
            f3.cubuk((bx + s * 0.6, 0, z - 4.0 + i * 4.0), (bx + s * 0.6, 0.9, z - 4.0 + i * 4.0), 0.2, renk=M.GRI, uc=False)
    f3.kutu(bx, 0.8, z - 4.4, 2.2, 2.4, 1.6, 'panel', turuncu)
    cuval.pahli_kutu(0, 0, 0, 0.95, 0.42, 1.35, 0.12, 'cadir', rgb('efe4c6'), 'cadir', rgb('efe4c6'))
    cuval.kutu(0, 0.425, 0, 0.55, 0.02, 0.7, 'duz', yesil)


# ------------------------------------------------------------------ kademe parcalari
def _bayrak(m, x, z, renk, h=9.0, y=0.0):
    m.silindir((x, y, z), (x, y + h, z), 0.12, 0.08, 6, renk=ACIK)
    m.dortgen((x, y + h - 1.9, z), (x + 2.7, y + h - 1.7, z + 0.5), (x + 2.7, y + h - 0.1, z + 0.5), (x, y + h - 0.2, z), 'cadir', renk)
    m.dortgen((x + 2.7, y + h - 1.7, z + 0.5), (x, y + h - 1.9, z), (x, y + h - 0.2, z), (x + 2.7, y + h - 0.1, z + 0.5), 'cadir', renk)


def _canak(m, x, y, z, r, yon=(0.6, 0.5, 0.62)):
    """Canak anten."""
    d = np.array(yon) / np.linalg.norm(yon)
    c = np.array([x, y + 1.2 + r * 0.5, z])
    m.cubuk((x, y, z), tuple(c), 0.3, renk=M.GRI)
    m.silindir(tuple(c), tuple(c + d * r * 0.35), r * 0.25, r, 14, renk=M.BEYAZ, ust=False)
    m.silindir(tuple(c + d * r * 0.36), tuple(c + d * r * 0.30), r, r * 0.2, 14, renk=rgb('c9ced2'), ust=True)
    m.cubuk(tuple(c), tuple(c + d * r * 0.95), 0.1, renk=M.KIRMIZI, uc=False)


def parcalar(H):
    """Ad -> ag; oyunda gelistirme o seviyeye gelince gorunur. Yerler ana limanin koordinatlaridir."""
    p = {}
    mavi, turuncu = rgb('2f74b8'), rgb('e8622a')
    # tir kapisi: her seviyede yan yana bir serit daha
    gx = H['konteyner']['tir_yolu']['noktalar'][0][0]
    for i in range(3):
        m = Ag()
        x = gx - 12.8 * (i + 1)
        m.kutu(x, 0, 95.6, 8.4, 0.05, 10.6, 'duz', rgb('6d6c68'))
        for s in (1, -1):
            m.kutu(x + s * 3.9, 0.05, 95.6, 0.18, 0.02, 10.6, 'duz', M.BEYAZ)
        m.ekle(M.kapi_kopru(), (x, 0, 98.0), 0)
        m.kutu(x + 6.6, 2.7, 98.4, 2.6, 0.3, 3.2, 'duz', turuncu)
        m.kutu(x, 7.3, 98.0, 2.6, 1.7, 0.4, 'duz', rgb('1f3f5f'))
        for s in (1, -1):
            m.kutu(x + s * 0.0, 7.6, 98.0 + s * 0.24, 1.0, 1.1, 0.06, 'far', (0.35, 1.0, 0.45))
        m.cubuk((x + 4.2, 1.0, 95.2), (x - 3.2, 1.0, 95.2), 0.16, renk=M.KIRMIZI)
        m.kutu(x + 4.4, 0, 95.2, 0.5, 1.2, 0.5, 'tehlike')
        p['kapi_%d' % (i + 1)] = m
    # saha yazilimi: terminal ofisinin catisi (202, 64)
    a, b, c = Ag(), Ag(), Ag()
    _canak(a, 199.6, 10.7, 60.2, 1.7)
    b.kafes((204.8, 10.7, 60.4), (204.8, 21.5, 60.4), 1.0, 1.0, 7, M.KIRMIZI, 0.15, 0.09)
    for y in (17.0, 19.6):
        b.kutu(204.8, y, 60.4, 1.9, 1.5, 0.3, 'duz', M.BEYAZ, alt=True)
        b.kutu(204.8, y, 60.4, 0.3, 1.5, 1.9, 'duz', M.BEYAZ, alt=True)
    ikaz(b, 204.8, 21.4, 60.4, 0.7)
    c.kutu(202, 10.7, 66.6, 5.0, 4.0, 5.0, 'panel', M.BEYAZ)
    c.kutu(202, 14.7, 66.6, 7.4, 2.8, 7.0, 'kabin_cam', M.BEYAZ, alt=True, ust='duz', ust_renk=mavi)
    c.kutu(202, 17.5, 66.6, 8.0, 0.4, 7.6, 'duz', mavi, alt=True)
    _canak(c, 202, 17.9, 66.6, 1.1)
    p['tos_1'], p['tos_2'], p['tos_3'] = a, b, c
    # mudur ofisi: gunes paneli, anten, sirket araci
    e = H['ekler']['ofis']
    x, z = e['x'], e['z']
    a, b, c = Ag(), Ag(), Ag()
    for s in (1, -1):
        a.dortgen((x - 3.6, 7.8, z + s * 4.4 + 1.2), (x + 3.6, 7.8, z + s * 4.4 + 1.2), (x + 3.6, 9.0, z + s * 4.4 - 1.0), (x - 3.6, 9.0, z + s * 4.4 - 1.0), 'cam_serit', rgb('3b6ea8'), 4, 1)
        a.dortgen((x + 3.6, 7.8, z + s * 4.4 + 1.2), (x - 3.6, 7.8, z + s * 4.4 + 1.2), (x - 3.6, 9.0, z + s * 4.4 - 1.0), (x + 3.6, 9.0, z + s * 4.4 - 1.0), 'duz', M.GRI)
    _canak(b, x + 2.6, 7.4, z - 5.0, 1.2)
    b.kutu(x + 4.75, 4.6, z, 0.3, 1.6, 8.0, 'duz', mavi)
    b.kutu(x + 4.92, 4.9, z, 0.06, 1.0, 7.2, 'duz', M.BEYAZ)
    for i, r in enumerate((mavi, M.BEYAZ, turuncu)):
        _bayrak(c, x + 6.0, z + 4.0 - i * 3.4, r)
    p['mudur_2'], p['mudur_3'], p['mudur_4'] = a, b, c
    # atolye: ofisin guneyindeki bakim kosesi
    ax, az = -57.5, -76.5
    a, b, c = Ag(), Ag(), Ag()
    a.kutu(ax - 3.0, 0, az, 6.1, 2.7, 2.5, 'kont_yan', mavi, ust='kont_ust', ust_renk=mavi)
    a.kutu(ax + 1.6, 0, az, 2.4, 1.1, 1.2, 'ahsap', rgb('a87f52'))
    for i in range(3):
        a.silindir((ax + 3.6, i * 0.45, az - 0.4), (ax + 3.6, i * 0.45 + 0.42, az - 0.4), 0.75, 0.75, 10, renk=M.KOYU)
    b.kutu(ax - 3.0, 0, az + 4.2, 6.1, 2.7, 2.5, 'kont_yan', turuncu, ust='kont_ust', ust_renk=turuncu)
    for s in (0, 1):
        for q in (-6.0, 0.0):
            b.cubuk((ax + q, 2.7, az + s * 4.2), (ax + q, 4.9, az + s * 4.2), 0.24, renk=M.GRI)
    b.kutu(ax - 3.0, 4.9, az + 2.1, 8.0, 0.25, 7.4, 'sac', rgb('d8d3c6'), alt=True)
    c.cubuk((ax + 5.6, 0, az + 4.6), (ax + 5.6, 6.0, az + 4.6), 0.5, renk=M.SARI)
    c.cubuk((ax + 5.6, 5.8, az + 4.6), (ax + 1.4, 5.8, az + 4.6), 0.4, 0.6, M.SARI)
    c.cubuk((ax + 2.0, 5.6, az + 4.6), (ax + 2.0, 3.2, az + 4.6), 0.1, renk=M.KOYU, uc=False)
    c.kutu(ax + 2.0, 1.6, az + 4.6, 1.5, 1.6, 1.3, 'metal', M.KIRMIZI, alt=True)
    p['atolye_1'], p['atolye_2'], p['atolye_3'] = a, b, c
    # yagmur ortusu: rihtim gerisinde branda makaralari ve celik sundurma
    for i in range(3):
        m = Ag()
        z = -87.0 + i * 5.4
        r = (mavi, turuncu, rgb('3f8f86'))[i]
        for s in (1, -1):
            m.cubuk((-24.6 + s * 0.0 - 1.0, 0, z + s * 1.9), (-24.6 + 1.0, 2.0, z + s * 1.9), 0.2, renk=M.GRI)
            m.cubuk((-24.6 + 1.0, 0, z + s * 1.9), (-24.6 - 1.0, 2.0, z + s * 1.9), 0.2, renk=M.GRI)
        m.silindir((-24.6, 1.7, z - 2.1), (-24.6, 1.7, z + 2.1), 0.95, 0.95, 12, 'cadir', r, alt=True, ust_renk=M.BEYAZ)
        p['ortu_%d' % (i + 1)] = m
    # sivi terminali: temizlik unitesi ve kumanda odasi
    for i in range(3):
        m = Ag()
        x, z = -71.6, -120.5 + i * 5.0
        r = (rgb('3fae9c'), M.SARI, M.KIRMIZI)[i]
        m.kutu(x, 0, z, 5.2, 0.4, 3.6, 'beton', M.BETON)
        m.silindir((x - 0.9, 0.4, z), (x - 0.9, 4.0, z), 1.35, 1.35, 14, renk=M.BEYAZ, ust=False)
        m.silindir((x - 0.9, 4.0, z), (x - 0.9, 4.7, z), 1.4, 0.25, 14, renk=r)
        m.silindir((x - 0.9, 2.4, z), (x - 0.9, 2.9, z), 1.39, 1.39, 14, renk=r, ust=False)
        m.kutu(x + 1.6, 0.4, z, 1.3, 1.3, 1.6, 'metal', r)
        m.cubuk((x - 0.9, 1.0, z), (x + 1.6, 1.0, z), 0.3, renk=M.CELIK)
        p['temizlik_%d' % (i + 1)] = m
    a, b, c = Ag(), Ag(), Ag()
    _canak(a, -96.0, 7.2, -56.4, 1.1)
    b.kafes((-92.6, 7.2, -57.0), (-92.6, 15.0, -57.0), 0.8, 0.8, 6, M.KIRMIZI, 0.13, 0.08)
    ikaz(b, -92.6, 14.9, -57.0, 0.6)
    c.kutu(-94.6, 7.2, -54.4, 5.0, 2.6, 4.4, 'kabin_cam', M.BEYAZ, ust='duz', ust_renk=mavi)
    p['vana_1'], p['vana_2'], p['vana_3'] = a, b, c
    # derin su bandi: tahrik odalari
    for i, bx in enumerate((345.0, 327.0, 315.0)):
        m = Ag()
        r = (M.SARI, turuncu, rgb('3f8f86'))[i]
        y = 15.6 + (bx - 306) * 0.018
        m.kutu(bx, y - 0.6, -220, 5.0, 5.0, 5.4, 'panel', M.BEYAZ, alt=True, ust='duz', ust_renk=r)
        m.kutu(bx, y + 1.8, -220, 5.1, 0.7, 5.5, 'duz', r)
        m.kutu(bx, y + 4.4, -221, 1.6, 0.9, 1.6, 'izgara', M.GRI)
        p['dbant_%d' % (i + 1)] = m
    # acente: idare binasinin cati tabelasi, bayraklari ve cam kati (232, 84)
    a, b, c = Ag(), Ag(), Ag()
    a.kutu(232, 11.6, 88.9, 20.0, 2.6, 0.5, 'duz', mavi)
    a.kutu(232, 12.4, 89.2, 17.0, 1.0, 0.1, 'duz', M.BEYAZ)
    for q in (-8, 0, 8):
        a.cubuk((232 + q, 10.8, 87.2), (232 + q, 13.8, 88.7), 0.2, renk=M.GRI)
    for i, r in enumerate((mavi, M.BEYAZ, turuncu, rgb('3f8f86'), M.SARI)):
        _bayrak(b, 220 + i * 6.0, 92.4, r, 11.0)
    c.kutu(223.5, 10.8, 83.0, 13.0, 3.4, 7.4, 'cam_serit', rgb('dfe8ea'), doseme=(4.0, 3.4), ust='duz', ust_renk=M.BEYAZ)
    c.kutu(223.5, 14.2, 83.0, 14.2, 0.4, 8.6, 'duz', mavi, alt=True)
    p['acente_1'], p['acente_2'], p['acente_3'] = a, b, c
    return p
