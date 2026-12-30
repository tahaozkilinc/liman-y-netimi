"""Liman modelleri. Yerel eksen: gemilerde pruva +z, araclarda on +z, y yukari."""
import math

import atlas

import numpy as np

from atlas import BOLGE
from kit import Ag, norm, rgb, v3

MAVI = rgb('56789f')
MAVI_K = rgb('3f5d80')
BEYAZ = rgb('f2efe6')
KREM = rgb('e9dcb8')
SARI = rgb('f0b428')
KIRMIZI = rgb('b9402f')
TURUNCU = rgb('e2722a')
GRI = rgb('b9b5aa')
KOYU = rgb('3a3d42')
SIYAH = rgb('22252a')
BETON = rgb('cfc8b8')
PAS = rgb('a4543c')
YESIL = rgb('4f7a45')
CELIK = rgb('8f979d')

KONT_RENK = [rgb(h) for h in ('c4563c', 'b5492f', 'a63f33', 'd06a3a', '4f7ba6', '3f6590', '5b8fa8', '4d8f86',
                              'd8d2c4', 'c9c3b4', '8e3b37', 'e08a3c', '5f7d55', '7a4038')]


# -- gemi govdesi ----------------------------------------------------------------
def tekne(m, L, B, D, renk, alt_renk=rgb('a5412f'), serit=None, bas=0.30, kic_dar=0.62, taban=-4.0,
          delikler=(), guverte_renk=rgb('a8553f'), parampet=1.1, burun=0.055, ek_z=()):
    """Loft ile gemi govdesi. delikler: [(z0,z1,yarim_gen)] ambar agizlari."""
    y_s = [taban, -1.0, 0.7, D * 0.55 + 0.4, D]
    z0 = -L / 2
    zb = L / 2 - L * bas
    zs = sorted(set([z0, z0 + L * 0.03, z0 + L * 0.07, z0 + L * 0.13, zb] + [q for d in delikler for q in d[:2]] + list(ek_z)))
    nb = 9

    def yarim(j, z, t):
        f = max(0.0, y_s[j]) / D
        if z is not None:
            s = min(1.0, (z - z0) / (L * 0.13))
            tab = kic_dar + (0.90 - kic_dar) * f ** 0.7
            if y_s[j] < 0:
                tab *= 0.75
            return B / 2 * (tab + (1 - tab) * math.sin(s * math.pi / 2) ** 0.9)
        us = 1.75 + 1.05 * f
        return B / 2 * max(0.0, 1 - t ** us) ** (0.92 - 0.2 * f)

    P = []
    for z in zs:
        P.append([v3(yarim(j, z, None), y_s[j], z) for j in range(5)])
    for k in range(1, nb + 1):
        t = k / nb
        t = 1 - (1 - t) ** 1.35
        sat = []
        for j in range(5):
            f = max(0.0, y_s[j]) / D
            uc = L / 2 - L * burun * (1 - f ** 1.3) - (0.02 * L if y_s[j] < 0 else 0)
            kal = 0.0 if k < nb else 0.0
            sat.append(v3(max(yarim(j, None, t), kal), y_s[j] + (D * 0.16 * t ** 2 if j == 4 else 0), zb + (uc - zb) * t))
        P.append(sat)
    P = np.array(P)
    K = len(P)
    # duzgun normaller
    Nm = np.zeros_like(P)
    for k in range(K):
        for j in range(5):
            a, b = P[max(k - 1, 0)][j], P[min(k + 1, K - 1)][j]
            c, d = P[k][max(j - 1, 0)], P[k][min(j + 1, 4)]
            n = np.cross(d - c, b - a)
            nn = np.linalg.norm(n)
            Nm[k][j] = n / nn if nn > 1e-9 else v3(0, 0, 1)
            if k == K - 1:
                Nm[k][j] = v3(0, 0.1, 1)
    AY = np.array([-1, 1, 1])
    for k in range(K - 1):
        for j in range(4):
            r = alt_renk if j < 2 else renk
            if serit and j == 1:
                r = alt_renk
            a, b, c, d = P[k][j], P[k + 1][j], P[k + 1][j + 1], P[k][j + 1]
            na, nb_, nc, nd = Nm[k][j], Nm[k + 1][j], Nm[k + 1][j + 1], Nm[k][j + 1]
            nu = max(1, round((b[2] - a[2]) / 9))
            m.dortgen(b, a, d, c, 'govde', r, nu, 1, normaller=(nb_, na, nd, nc))
            m.dortgen(a * AY, b * AY, c * AY, d * AY, 'govde', r, nu, 1, normaller=(na * AY, nb_ * AY, nc * AY, nd * AY))
    # kic aynasi
    for j in range(4):
        r = alt_renk if j < 2 else renk
        a, d = P[0][j], P[0][j + 1]
        m.dortgen(a, a * AY, d * AY, d, 'govde', r)
    # guverte
    for k in range(K - 1):
        a, b = P[k][4], P[k + 1][4]
        dl = [q for q in delikler if a[2] >= q[0] - 1e-6 and b[2] <= q[1] + 1e-6]
        nv = max(1, round((b[2] - a[2]) / 8))
        if dl:
            w = dl[0][2]
            m.dortgen((w, a[1], a[2]), (w, b[1], b[2]), b, a, 'guverte', guverte_renk, nv, 1) if False else None
            m.dortgen((w, a[1], b[2]), (b[0], b[1], b[2]), (a[0], a[1], a[2]), (w, a[1], a[2]), 'guverte', guverte_renk, 1, nv) if False else None
            for s in (1, -1):
                q = [(s * w, a[1], a[2]), (s * a[0], a[1], a[2]), (s * b[0], b[1], b[2]), (s * w, b[1], b[2])]
                if s > 0:
                    q = [q[3], q[2], q[1], q[0]]
                    q = [(w, b[1], b[2]), (b[0], b[1], b[2]), (a[0], a[1], a[2]), (w, a[1], a[2])]
                else:
                    q = [(-b[0], b[1], b[2]), (-w, b[1], b[2]), (-w, a[1], a[2]), (-a[0], a[1], a[2])]
                m.dortgen(*q, 'guverte', guverte_renk, 1, nv)
        else:
            m.dortgen((-b[0], b[1], b[2]), (b[0], b[1], b[2]), (a[0], a[1], a[2]), (-a[0], a[1], a[2]), 'guverte', guverte_renk, 2, nv)
    # parampet (bas taraf ve kic)
    if parampet:
        for k in range(K - 1):
            a, b = P[k][4], P[k + 1][4]
            if zb - 2 > a[2] and a[2] > z0 + L * 0.12:
                continue
            u = v3(0, parampet, 0)
            for s in (1, -1):
                A, Bb = a * np.array([s, 1, 1]), b * np.array([s, 1, 1])
                if s > 0:
                    m.dortgen(Bb, A, A + u, Bb + u, 'duz', renk)
                    m.dortgen(A * np.array([0.97, 1, 1]), Bb * np.array([0.97, 1, 1]), Bb * np.array([0.97, 1, 1]) + u, A * np.array([0.97, 1, 1]) + u, 'duz', BEYAZ)
                else:
                    m.dortgen(A, Bb, Bb + u, A + u, 'duz', renk)
                    m.dortgen(Bb * np.array([0.97, 1, 1]), A * np.array([0.97, 1, 1]), A * np.array([0.97, 1, 1]) + u, Bb * np.array([0.97, 1, 1]) + u, 'duz', BEYAZ)
    return P


def ust_yapi(m, z, B, D, kat=4, uz=12.0, baca=KIRMIZI, tabaka=2.9, kopru=1.0):
    """Beyaz yasam mahalli, kopru ustu, baca, direk, filika."""
    y = D
    g, u = B * 0.86, uz
    for k in range(kat):
        gg, uu = g - k * 0.7, u - k * 1.0
        m.kutu(0, y, z + k * 0.15, gg, tabaka, uu, 'lombar', BEYAZ, doseme=(5.0, tabaka), ust='duz', ust_renk=rgb('7f9b86'))
        m.kutu(0, y + tabaka - 0.12, z + k * 0.15, gg + 0.9, 0.22, uu + 0.9, 'duz', BEYAZ, ust_renk=rgb('8aa391'))
        kx, kz = gg / 2 + 0.4, uu / 2 + 0.4
        yy = y + tabaka + 0.1
        if k < kat - 1:
            m.korkuluk([(-kx, yy, z + kz), (kx, yy, z + kz)], 0.9, BEYAZ, 3.0, 0.08)
        y += tabaka
    gg = B * 0.98 * kopru
    m.kutu(0, y, z + 1.0, g - 3.0, 2.7, u * 0.52, 'cam_serit', BEYAZ, doseme=(4.2, 2.7), ust_renk=BEYAZ)
    m.kutu(0, y - 0.1, z + 1.4, gg, 0.3, 3.4, 'duz', BEYAZ)
    for s in (1, -1):
        m.kutu(s * (gg / 2 - 0.8), y, z + 1.4, 1.6, 1.3, 3.2, 'duz', BEYAZ)
    m.kutu(0, y + 2.7, z + 1.0, g - 2.4, 0.25, u * 0.6, 'duz', BEYAZ)
    y += 2.9
    m.cubuk((0, y, z + 1), (0, y + 5.5, z + 1), 0.45, renk=KREM)
    m.cubuk((-2.2, y + 3.4, z + 1), (2.2, y + 3.4, z + 1), 0.25, renk=KREM)
    m.kutu(0, y + 4.2, z + 1.2, 2.6, 0.3, 0.4, 'duz', BEYAZ)
    m.silindir((2.0, y, z), (2.0, y + 1.0, z), 0.7, 0.7, 8, renk=BEYAZ)
    # baca
    bz = z - u / 2 - 0.4
    by = D + tabaka * (kat - 2)
    m.kutu(0, D, bz, g * 0.6, tabaka * (kat - 2), 4.6, 'lombar', BEYAZ, doseme=(5, tabaka), ust_renk=rgb('7f9b86'))
    m.pahli_kutu(0, by, bz, 3.8, 5.0, 3.6, 0.5, 'duz', baca, ust_renk=SIYAH)
    m.kutu(0, by + 2.4, bz, 3.9, 0.9, 3.7, 'duz', BEYAZ)
    for s in (0.8, -0.8):
        m.silindir((s, by + 5, bz), (s, by + 6.3, bz - 0.3), 0.35, 0.35, 6, renk=SIYAH)
    # filikalar
    for s in (1, -1):
        fx = s * (B * 0.43 + 0.5)
        m.pahli_kutu(fx, D + tabaka * 1.35, z - 0.5, 1.7, 1.7, 5.4, 0.45, 'duz', TURUNCU)
        m.cubuk((fx, D + tabaka, z + 1.6), (fx, D + tabaka * 2.4, z + 1.6), 0.22, renk=BEYAZ)
        m.cubuk((fx, D + tabaka, z - 2.6), (fx, D + tabaka * 2.4, z - 2.6), 0.22, renk=BEYAZ)


def bas_donanim(m, L, B, D, renk=GRI):
    """Bas ustu: irgat, direk, babalar."""
    y = D + 0.35
    z = L / 2 - L * 0.14
    for s in (1, -1):
        m.kutu(s * B * 0.13, y, z, 1.6, 1.2, 1.5, 'metal', renk)
        m.silindir((s * B * 0.13 - 1.1, y + 0.7, z), (s * B * 0.13 + 1.1, y + 0.7, z), 0.65, 0.65, 8, renk=KOYU, alt=True)
        m.silindir((s * B * 0.22, y, z - 3), (s * B * 0.22, y + 0.9, z - 3), 0.35, 0.4, 6, renk=KOYU)
    m.cubuk((0, y, z + 3), (0, y + 6.5, z + 3), 0.4, renk=KREM)
    m.cubuk((-1, y + 4.8, z + 3), (1, y + 4.8, z + 3), 0.22, renk=KREM)


AMBAR_Z = (20.0, 0.0, -20.0)
AMBAR_YG, AMBAR_YU = 5.0, 7.0     # yarim genislik (x), yarim uzunluk (z)
GEMI_L, GEMI_B, GEMI_D = 98.0, 16.4, 6.0


def dokme_gemi(renk=rgb('30353f'), guverte=rgb('ad5a42'), alt=rgb('a5412f'), kapali=False, baca=KIRMIZI, vincler=True, ambar=3):
    """Kuru yuk gemisi; ambar sayisina gore boyu ve eni degisir. Kapaklar ve yuk yuzeyi ayri."""
    m = Ag()
    D = GEMI_D
    yer = {3: AMBAR_Z, 2: (10.0, -10.0), 1: (0.0,)}[ambar]
    L, B = 2 * (max(yer) + 29.0), {3: GEMI_B, 2: 15.6, 1: 14.4}[ambar]
    kic = min(yer) - 16.5
    dl = [(z - AMBAR_YU, z + AMBAR_YU, AMBAR_YG) for z in yer]
    tekne(m, L, B, D, renk, alt, delikler=dl, guverte_renk=guverte, bas=21.07 / L)
    for z in yer:
        w, u, h = AMBAR_YG, AMBAR_YU, 1.5
        r = tuple(k * 0.92 for k in guverte)
        # mezarna (dis + ic duvar)
        for s in (1, -1):
            m.kutu(s * (w + 0.2), D, z, 0.4, h, 2 * u + 0.8, 'metal', r)
            m.kutu(0, D, z + s * (u + 0.2), 2 * w, h, 0.4, 'metal', r)
            for q in np.linspace(-u + 1, u - 1, 5):
                m.kutu(s * (w + 0.62), D, z + q, 0.5, h - 0.2, 0.25, 'duz', r)
        ic = rgb('7a5446')
        yb, yt = -3.4, D + h
        m.dortgen((-w, yb, z - u), (w, yb, z - u), (w, yt, z - u), (-w, yt, z - u), 'vagon', ic, 3, 2)
        m.dortgen((w, yb, z + u), (-w, yb, z + u), (-w, yt, z + u), (w, yt, z + u), 'vagon', ic, 3, 2)
        m.dortgen((-w, yb, z + u), (-w, yb, z - u), (-w, yt, z - u), (-w, yt, z + u), 'vagon', ic, 4, 2)
        m.dortgen((w, yb, z - u), (w, yb, z + u), (w, yt, z + u), (w, yt, z - u), 'vagon', ic, 4, 2)
        m.dortgen((-w, yb, z + u), (w, yb, z + u), (w, yb, z - u), (-w, yb, z - u), 'guverte', ic, 2, 3)
        if kapali:
            m.ekle(ambar_kapagi_kapali(guverte), (0, D + h, z))
    if vincler:
        for z in {3: (10.0, -10.0), 2: (0.0,), 1: ()}[ambar]:
            x = B / 2 - 1.5
            m.silindir((x, D, z), (x, D + 7.5, z), 0.95, 0.8, 8, 'metal', KREM)
            m.pahli_kutu(x, D + 7.5, z, 2.3, 2.3, 2.6, 0.3, 'metal', KREM)
            m.kutu(x - 0.9, D + 7.9, z + 1.1, 0.9, 1.3, 1.0, 'kabin_cam', BEYAZ)
            m.kafes((x, D + 8.4, z + 1.2), (x, D + 9.0, z + 16.5), 1.0, 0.9, 6, KREM, 0.24, 0.13)
            m.cubuk((x, D + 11.4, z - 0.4), (x, D + 9.6, z + 16.3), 0.1, renk=KOYU, uc=False)
            m.cubuk((x, D + 9.6, z), (x, D + 11.6, z - 0.4), 0.3, renk=KREM)
    ust_yapi(m, kic, B, D, kat=3 if ambar > 1 else 2, uz=11.0, baca=baca)
    bas_donanim(m, L, B, D)
    for s in (1, -1):
        m.korkuluk([(s * (B / 2 - 0.3), D, kic + 6.5), (s * (B / 2 - 0.3), D, max(yer) + 7)], 1.05, rgb('d9d4c6'), 3.6, 0.09)
    m.silindir((0, -1.6, L / 2 - 6), (0, -1.6, L / 2 - 1.2), 1.5, 0.7, 8, renk=alt)
    return m


def ambar_kapagi_kapali(renk):
    m = Ag()
    for i in range(4):
        z = -AMBAR_YU + (i + 0.5) * AMBAR_YU / 2
        m.pahli_kutu(0, 0, z, 2 * AMBAR_YG + 0.9, 0.75, AMBAR_YU / 2 - 0.08, 0.15, 'metal', renk, 'ambar_kapak')
    return m


def kapak_paneli(renk=rgb('b9654b')):
    """Tek katlanir kapak paneli: mentese z=0'da, +z yonunde uzanir."""
    m = Ag()
    u = AMBAR_YU / 2
    m.pahli_kutu(0, 0, u / 2, 2 * AMBAR_YG + 0.9, 0.7, u - 0.08, 0.15, 'metal', renk, 'ambar_kapak')
    m.dortgen((-AMBAR_YG, 0, 0.05), (AMBAR_YG, 0, 0.05), (AMBAR_YG, 0, u - 0.05), (-AMBAR_YG, 0, u - 0.05), 'metal', tuple(k * 0.7 for k in renk))
    return m


def yuk_yuzeyi(w, u, nx, nz, yuk, tohum=1, kenar=0.0):
    """Tane yuk yuzeyi: hafif tumsekli izgara."""
    m = Ag()
    rng = np.random.default_rng(tohum)
    xs, zs = np.linspace(-w, w, nx + 1), np.linspace(-u, u, nz + 1)
    H = np.zeros((nx + 1, nz + 1))
    for i, x in enumerate(xs):
        for j, z in enumerate(zs):
            k = (1 - abs(x / w) ** 1.6) * (1 - abs(z / u) ** 1.6)
            H[i, j] = yuk * k + (rng.random() - 0.5) * 0.35 * (0.3 + k) * min(1.0, yuk) - kenar * (1 - k)
    for i in range(nx):
        for j in range(nz):
            A = (xs[i], H[i, j + 1], zs[j + 1])
            B = (xs[i + 1], H[i + 1, j + 1], zs[j + 1])
            C = (xs[i + 1], H[i + 1, j], zs[j])
            D = (xs[i], H[i, j], zs[j])
            t = 0.92 + rng.random() * 0.16
            m.dortgen(A, B, C, D, 'tane', (t, t, t))
    return m


# -- konteyner --------------------------------------------------------------------
K_U, K_G, K_Y = 12.2, 2.7, 2.8


def konteyner(m, x, y, z, eksen='x', renk=KONT_RENK[0], uz=K_U, atla='', tip=0, soguk=False):
    """eksen: uzun kenar yonu."""
    sx, sz = (uz, K_G) if eksen == 'x' else (K_G, uz)
    yan = ('kont_yan', 'kont_yan2', 'kont_yan3', 'marka_0', 'marka_1', 'marka_2', 'marka_3', 'marka_4', 'marka_5', 'marka_6', 'marka_7')[tip]
    n = 2 if uz > 8 else 1
    x0, x1, z0, z1, y1 = x - sx / 2, x + sx / 2, z - sz / 2, z + sz / 2, y + K_Y
    uzun_z = eksen == 'x'
    kapi = 'panel' if soguk else 'kont_kapi'

    def yuz(ad, a, b, c, d, uzun):
        if ad in atla:
            return
        if uzun:
            if tip > 2:
                m.dortgen(a, b, c, d, yan, (1, 1, 1))
            elif tip:
                a, b, c, d = (np.asarray(q, float) for q in (a, b, c, d))
                mb, mc = (a + b) / 2, (d + c) / 2
                m.dortgen(a, mb, mc, d, yan, renk)
                m.dortgen(mb, b, c, mc, 'kont_yan', renk)
            else:
                m.dortgen(a, b, c, d, 'kont_yan', renk, n, 1)
        else:
            m.dortgen(a, b, c, d, kapi, renk)
    yuz('z+', (x0, y, z1), (x1, y, z1), (x1, y1, z1), (x0, y1, z1), uzun_z)
    yuz('z-', (x1, y, z0), (x0, y, z0), (x0, y1, z0), (x1, y1, z0), uzun_z)
    yuz('x+', (x1, y, z1), (x1, y, z0), (x1, y1, z0), (x1, y1, z1), not uzun_z)
    yuz('x-', (x0, y, z0), (x0, y, z1), (x0, y1, z1), (x0, y1, z0), not uzun_z)
    if 'y+' not in atla:
        if uzun_z:
            m.dortgen((x0, y1, z1), (x1, y1, z1), (x1, y1, z0), (x0, y1, z0), 'kont_ust', renk, n, 1)
        else:
            m.dortgen((x1, y1, z1), (x1, y1, z0), (x0, y1, z0), (x0, y1, z1), 'kont_ust', renk, n, 1)


def konteyner_blok(m, x, z, nx, nz, yuk, rng, eksen='x', y=0.0, azami=5, doluluk=0.92):
    """nx: uzun yonde bay, nz: yan yana sira. Komsu yuzler atlanir."""
    ax, az = (K_U + 0.45, K_G + 0.18) if eksen == 'x' else (K_G + 0.18, K_U + 0.45)
    H = np.zeros((nx + 2, nz + 2), int)
    for i in range(nx):
        t = rng.integers(max(1, yuk - 1), min(azami, yuk + 1) + 1)
        for j in range(nz):
            H[i + 1, j + 1] = max(0, min(azami, t + rng.integers(-1, 2))) if rng.random() < doluluk else 0
    for i in range(nx):
        for j in range(nz):
            h = H[i + 1, j + 1]
            for k in range(h):
                renk = KONT_RENK[rng.integers(len(KONT_RENK))]
                t = 0.9 + rng.random() * 0.2
                atla = ''
                if k < h - 1:
                    atla += 'y+ '
                for (di, dj, ad) in ((1, 0, 'x+'), (-1, 0, 'x-'), (0, 1, 'z+'), (0, -1, 'z-')):
                    if H[i + 1 + di, j + 1 + dj] > k:
                        atla += ad + ' '
                konteyner(m, x + (i - (nx - 1) / 2) * ax, y + k * K_Y, z + (j - (nz - 1) / 2) * az, eksen,
                          tuple(min(1, q * t) for q in renk), atla=atla, tip=int(rng.choice([0, 0, 0, 1, 2])))
    return H


def konteyner_gemisi(rng, renk=rgb('2c3f47'), alt=rgb('a23c2e'), L=172.0, B=25.0, yuk=4, baca=rgb('2f6f8f')):
    m = Ag()
    D = 8.0
    tekne(m, L, B, D, renk, alt, guverte_renk=rgb('6d8b74'), bas=0.2, parampet=1.4)
    ust_yapi(m, -L / 2 + 34, B, D, kat=5, uz=11, baca=baca, tabaka=3.0)
    bas_donanim(m, L, B, D)
    bay = K_U + 0.8
    z = -L / 2 + 11
    while z < L / 2 - L * 0.13:
        if not (-L / 2 + 34 - 16 < z < -L / 2 + 34 + 12):
            dar = z > L / 2 - L * 0.24
            nr = 6 if dar else 8
            for s in (1, -1):
                m.kutu(s * (nr * 2.88 / 2 + 0.35), D, z, 0.35, 2.4 + K_Y, 0.8, 'duz', MAVI_K)
            m.kutu(0, D, z, nr * 2.88 + 0.6, 1.5, K_U + 0.3, 'metal', PAS)
            konteyner_blok(m, 0, z, nr, 1, yuk + (0 if dar else 1), rng, 'z', D + 1.5, azami=6, doluluk=0.97)
        z += bay
    m.silindir((0, -1.7, L / 2 - 10), (0, -1.7, L / 2 - 1.0), 2.1, 1.0, 10, renk=alt)
    return m


def tanker(govde=rgb('3a3336'), alt=rgb('a23c2e'), guverte=rgb('b4553c'), baca=rgb('2f5d86')):
    """Kimyasal/yag tankeri. Yukleme agizlari (manifold) ortada, yerel z 1..7."""
    m = Ag()
    L, B, D = 122.0, 20.0, 6.4
    acik = tuple(min(1, q * 1.2) for q in guverte)
    tekne(m, L, B, D, govde, alt, guverte_renk=guverte, bas=0.2)
    ust_yapi(m, -L / 2 + 15, B, D, kat=4, uz=12, baca=baca)
    bas_donanim(m, L, B, D, guverte)
    for x in (-3.0, -1.5, 0, 1.5, 3.0):
        m.silindir((x, D + 1.3, -L / 2 + 25), (x, D + 1.3, L / 2 - 22), 0.38, 0.38, 6, renk=acik if x else BEYAZ)
    for z in np.arange(-L / 2 + 28, L / 2 - 22, 9):
        m.kutu(0, D, z, 8, 1.0, 0.4, 'duz', PAS)
        for s in (1, -1):
            m.silindir((s * 6.4, D, z), (s * 6.4, D + 1.2, z), 0.8, 0.8, 8, renk=guverte)
            m.silindir((s * 6.4, D + 1.2, z), (s * 6.4, D + 1.45, z), 0.55, 0.55, 8, renk=BEYAZ)
    m.kutu(0, D + 0.8, 4, B * 0.86, 0.9, 7.5, 'metal', acik)
    for z in (1, 4, 7):
        m.silindir((-B * 0.45, D + 2.2, z), (B * 0.45, D + 2.2, z), 0.35, 0.35, 6, renk=BEYAZ, alt=True)
        for s in (1, -1):
            m.silindir((s * B * 0.43, D + 2.2, z), (s * B * 0.455, D + 2.2, z), 0.6, 0.6, 8, renk=SARI, alt=True)
    m.silindir((5.0, D, -6), (5.0, D + 9, -6), 0.6, 0.5, 8, renk=KREM)
    m.cubuk((5.0, D + 8.5, -6), (5.0, D + 10, 8), 0.45, renk=KREM)
    m.cubuk((0, D + 2.6, -L / 2 + 25), (0, D + 2.6, L / 2 - 20), 1.3, 0.12, renk=acik, bolge='izgara')
    m.korkuluk([(0.7, D + 2.7, -L / 2 + 25), (0.7, D + 2.7, L / 2 - 20)], 1.0, SARI, 6.0, 0.09)
    return m


def romorkor(renk=rgb('2b3036'), ust=rgb('e8e2d2'), baca=KIRMIZI):
    m = Ag()
    L, B, D = 21.0, 7.8, 2.4
    tekne(m, L, B, D, renk, rgb('8f3528'), guverte_renk=rgb('9a4a38'), bas=0.42, kic_dar=0.8, taban=-1.6, parampet=0.9, burun=0.03)
    for z in np.linspace(-L * 0.42, L * 0.18, 6):
        for s in (1, -1):
            m.silindir((s * (B / 2 - 0.05), 1.3, z), (s * (B / 2 + 0.45), 1.3, z), 0.75, 0.7, 8, 'lastik', (1, 1, 1), ust_renk=(1, 1, 1), ust_bolge='lastik')
    m.silindir((-1.9, 2.4, L / 2 - 1.8), (1.9, 2.4, L / 2 - 1.8), 0.9, 0.9, 8, 'lastik', alt=True, ust_bolge='lastik')
    m.pahli_kutu(0, D, 0.4, 5.0, 2.4, 8.2, 0.25, 'lombar', ust, 'duz', rgb('86a08c'))
    m.pahli_kutu(0, D + 2.4, 1.6, 3.9, 0.7, 4.2, 0.1, 'duz', ust)
    m.kutu(0, D + 3.1, 1.6, 3.7, 1.8, 4.0, 'cam_serit', ust, doseme=(2.6, 1.8), ust_renk=ust)
    m.pahli_kutu(0, D + 4.9, 1.6, 4.3, 0.35, 4.6, 0.1, 'duz', baca)
    m.cubuk((0, D + 5.2, 1.2), (0, D + 9.4, 0.8), 0.28, renk=KREM)
    m.cubuk((-1.1, D + 7.8, 1.0), (1.1, D + 7.8, 1.0), 0.18, renk=KREM)
    for s in (1, -1):
        m.silindir((s * 1.4, D + 2.3, -2.6), (s * 1.4, D + 5.4, -2.8), 0.55, 0.5, 8, renk=baca, ust_renk=SIYAH)
    m.kutu(0, D, -6.6, 2.0, 1.3, 1.6, 'metal', GRI)
    m.silindir((-1.0, D + 1.0, -6.6), (1.0, D + 1.0, -6.6), 0.7, 0.7, 8, renk=rgb('c9b27a'), alt=True)
    return m


def tekne_kucuk(renk=BEYAZ):
    m = Ag()
    tekne(m, 9.0, 3.0, 1.1, renk, rgb('315f86'), guverte_renk=rgb('b58d5c'), bas=0.5, taban=-0.8, parampet=0.35)
    m.pahli_kutu(0, 1.1, 0.4, 1.9, 1.5, 2.4, 0.2, 'kabin_cam', BEYAZ, 'duz')
    m.cubuk((0, 2.5, 0.2), (0, 5.0, 0.2), 0.12, renk=KREM)
    return m


# -- vincler ----------------------------------------------------------------------
def rihtim_vinci(ray0=-4.0, ray1=-20.0, gen=15.0, boom_y=27.0, on=27.0, arka=-36.0, tepe=45.0, renk=MAVI, bunker=False, ev=BEYAZ, olc=1.0, ikinci=None):
    """Portal rihtim vinci. +x deniz. Araba (trolley) ve kepce ayri parcalar."""
    m = Ag()
    k = 1.35 * olc
    gz = gen / 2
    for s in (1, -1):
        for x in (ray0, ray1):
            m.cubuk((x, 2.2, s * gz), (x, boom_y - 1.0, s * gz * 0.86), k, k, renk, 'metal')
            for b in (-1, 1):       # boji
                bz = s * gz + b * 1.9
                m.kutu(x, 0.35, bz, 1.0, 1.1, 2.6, 'duz', KOYU)
                for w in (-0.75, 0.75):
                    m.silindir((x - 0.42, 0.5, bz + w), (x + 0.42, 0.5, bz + w), 0.5, 0.5, 8, renk=rgb('6b6f75'), alt=True)
            m.kutu(x, 1.35, s * gz, 1.2, 0.9, 5.4, 'tehlike')
        # yan cerceve
        m.cubuk((ray0, 14.0, s * gz * 0.93), (ray1, 14.0, s * gz * 0.93), k * 0.95, k * 1.1, renk, 'metal')
        m.cubuk((ray1, 14.4, s * gz * 0.93), (ray0, boom_y - 1.5, s * gz * 0.86), k * 0.62, renk=renk)
        # A cerceve
        m.cubuk((ray0, boom_y - 1, s * gz * 0.86), (ray0 - 1.5, tepe, s * 2.0), k * 0.85, renk=renk, bolge='metal')
        m.cubuk((ray1, boom_y - 1, s * gz * 0.86), (ray0 - 1.8, tepe - 0.6, s * 2.0), k * 0.6, renk=renk)
        # bom kirisleri
        m.cubuk((arka, boom_y, s * 2.6), (on, boom_y, s * 2.6), 0.9 * olc, 1.9 * olc, renk, 'metal')
        # germe halatlari
        for hx in (on - 2.0, on * 0.45):
            m.cubuk((ray0 - 1.5, tepe - 0.3, s * 1.8), (hx, boom_y + 0.9, s * 2.6), 0.26, renk=renk, uc=False)
        m.cubuk((ray0 - 1.7, tepe - 0.3, s * 1.8), (arka + 3, boom_y + 0.9, s * 2.6), 0.26, renk=renk, uc=False)
        m.korkuluk([(arka + 1, boom_y + 0.95, s * 3.2), (on - 1, boom_y + 0.95, s * 3.2)], 1.0, rgb('d8dde0'), 5.0, 0.09)
    for x in (ray0, ray1):
        m.cubuk((x, 2.0, -gz), (x, 2.0, gz), k * 0.9, k, renk, 'metal')
        m.cubuk((x, boom_y - 1.8, -gz * 0.86), (x, boom_y - 1.8, gz * 0.86), k, k * 1.2, renk, 'metal')
    m.cubuk((ray1, 14.0, -gz * 0.93), (ray1, 14.0, gz * 0.93), k * 0.8, renk=renk)
    m.cubuk((ray0 - 1.5, tepe, -2.6), (ray0 - 1.5, tepe, 2.6), k, renk=renk)
    for x in np.arange(arka, on + 0.1, 7.0):
        m.cubuk((x, boom_y - 0.2, -2.4), (x, boom_y - 0.2, 2.4), 0.5, renk=renk, uc=False)
    m.cubuk((on, boom_y, -3), (on, boom_y, 3), 1.0, 1.6, SARI)
    # makine dairesi
    hx = arka + 8
    m.pahli_kutu(hx, boom_y + 1.0, 0, 11.0, 5.0, 7.4, 0.35, 'panel', ev, 'duz', rgb('d5d2c8'))
    m.kutu(hx, boom_y + 2.6, 0, 11.1, 0.9, 7.5, 'duz', renk)
    m.kutu(hx + 2, boom_y + 6.0, 0, 2.2, 0.8, 2.2, 'izgara', GRI)
    # merdiven
    for i in range(6):
        y0, y1 = 2.4 + i * 3.9, 2.4 + (i + 1) * 3.9
        a, b = (-1.8, 1.8) if i % 2 else (1.8, -1.8)
        m.cubuk((ray1 - 1.3, y0, gz * 0.86 + a), (ray1 - 1.3, y1, gz * 0.86 + b), 0.8, 0.16, renk=rgb('c8ccd0'))
        m.kutu(ray1 - 1.3, y1, gz * 0.86 + b, 1.1, 0.14, 1.2, 'izgara', rgb('c8ccd0'))
    import ayrinti
    ayrinti.rihtim_vinci(m, ray0, ray1, gz, boom_y, on, arka, tepe, renk, ev, olc, ikinci or SARI)
    if bunker:
        cx = (ray0 + ray1) / 2 - 0.5
        w0, w1, yt, ym, yb = 5.2, 1.1, 15.2, 12.6, 5.0
        br = rgb('d9a93a')
        for (sx, sz) in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            def kose(w, y, t):
                return (cx + sx * w + sz * t * w, y, sz * w - sx * t * w)
            for a0, a1, y0, y1 in ((w1, w0, yb, ym), (w0, w0 + 0.3, ym, yt)):
                m.dortgen(kose(a0, y0, -1), kose(a0, y0, 1), kose(a1, y1, 1), kose(a1, y1, -1), 'metal', br)
                m.dortgen(kose(a0 - 0.12, y0, 1), kose(a0 - 0.12, y0, -1), kose(a1 - 0.12, y1, -1), kose(a1 - 0.12, y1, 1), 'metal', rgb('8a7a55'))
            m.cubuk(kose(w0 + 0.3, yt, -1), kose(w0 + 0.3, yt, 1), 0.45, renk=SARI)
        for s in (1, -1):
            m.cubuk((ray0, 12.4, s * 5.3), (ray1, 12.4, s * 5.3), 0.7, renk=renk)
            m.cubuk((cx + s * 5.2, 12.4, -gz * 0.93), (cx + s * 5.2, 12.4, gz * 0.93), 0.6, renk=renk)
        m.silindir((cx, 3.6, 0), (cx, 5.2, 0), 1.0, 1.0, 8, renk=GRI)
    return m


def vinc_kademe(k):
    """Rihtim vincinin gelistirme kademesi: 0 eski, 1 yenilenmis, 2 dev ve modern."""
    renk = (rgb('6f7f86'), rgb('2f74b8'), rgb('f3f1ea'))[k]
    ikinci = (rgb('8d6a4a'), SARI, rgb('e8622a'))[k]
    m = rihtim_vinci(-4, -20, 15.0, 27.0, (24.5, 27.0, 31.0)[k], (-33.0, -38.0, -41.0)[k], (40.5, 45.0, 52.0)[k], renk, bunker=True,
                     ev=(rgb('b9ad98'), BEYAZ, rgb('e8622a'))[k], olc=(0.88, 1.0, 1.22)[k], ikinci=ikinci)
    if k >= 1:
        # bom ucu ve ayaklarda ikaz bantlari, projektorler
        for s in (1, -1):
            for x in (-4, -20):
                m.kutu(x, 4.2, s * 7.3, 1.75, 1.5, 1.75, 'duz', ikinci)
            for x in (-14, 4, 16):
                m.kutu(x, 25.2, s * 3.7, 1.3, 0.5, 0.9, 'far', (1, 0.97, 0.85), alt=True)
        m.cubuk((-5.5, 45.0 if k == 1 else 52.0, 0), (-5.5, 49.5 if k == 1 else 57.5, 0), 0.22, renk=KIRMIZI)
    if k == 2:
        for s in (1, -1):
            # ikinci bom kusagi (kafes) ve genis servis platformu
            m.kafes((-36, 29.6, s * 2.6), (28, 29.6, s * 2.6), 1.1, 1.5, 14, renk, 0.26, 0.15)
            m.cubuk((-20, 8.6, s * 7.2), (-4, 8.6, s * 7.2), 0.95, 1.2, ikinci, 'metal')
            m.kutu(-12, 9.2, s * 8.3, 15.0, 0.2, 1.6, 'izgara', GRI)
            m.korkuluk([(-19.5, 9.4, s * 9.0), (-4.5, 9.4, s * 9.0)], 1.1, SARI, 3.0, 0.1)
            m.cubuk((-5.5, 51.6, s * 1.8), (22.0, 28.4, s * 2.6), 0.3, renk=ikinci, uc=False)
        m.pahli_kutu(-19.5, 28.0, 0, 6.0, 4.0, 7.0, 0.3, 'panel', BEYAZ, 'duz', ikinci)
        m.kutu(-4, 24.0, 0, 1.8, 1.6, 12.0, 'duz', ikinci, alt=True)
    return m


def vinc_arabasi(renk=MAVI):
    """Araba + operator kabini. y=0 bom alti."""
    m = Ag()
    m.kutu(0, 0.2, 0, 4.2, 1.0, 6.4, 'metal', renk)
    m.kutu(0, 1.2, 0, 3.2, 1.1, 4.2, 'panel', GRI)
    for s in (1, -1):
        m.silindir((-0.9 * s, 1.6, -1.4), (-0.9 * s, 1.6, 1.4), 0.8, 0.8, 10, renk=KOYU, alt=True)
    m.kutu(-3.2, -2.9, 2.2, 2.3, 2.6, 2.4, 'kabin_cam', BEYAZ, alt=True, ust_renk=BEYAZ)
    m.kutu(-3.2, -0.3, 2.2, 2.7, 0.3, 2.8, 'duz', SARI)
    m.kutu(-3.2, -3.1, 2.2, 2.6, 0.22, 2.7, 'duz', KOYU, alt=True)
    m.korkuluk([(-4.8, -2.9, 3.7), (-1.6, -2.9, 3.7)], 1.0, SARI, 1.6, 0.08)
    m.kutu(-3.2, -3.0, 3.75, 3.4, 0.12, 0.8, 'izgara', GRI)
    for s in (1, -1):
        m.kutu(1.9, 0.0, s * 2.6, 0.7, 0.4, 0.7, 'far', (1, 0.97, 0.85), alt=True)
    m.cubuk((-2.2, -0.2, 2.2), (-1.6, 0.4, 2.2), 0.5, renk=renk)
    return m


def kepce_ust(renk=SARI):
    """Kepce ust blogu; y=0 mafsal."""
    m = Ag()
    m.kutu(0, 1.7, 0, 1.6, 1.0, 2.6, 'metal', renk)
    for s in (1, -1):
        m.cubuk((0, 1.9, s * 0.9), (1.7, -0.1, s * 1.2), 0.22, renk=renk)
        m.cubuk((0, 1.9, s * 0.9), (-1.7, -0.1, s * 1.2), 0.22, renk=renk)
    m.silindir((0, 2.2, -1.5), (0, 2.2, 1.5), 0.55, 0.55, 8, renk=KOYU, alt=True)
    m.cubuk((0, 0, -1.5), (0, 0, 1.5), 0.4, renk=KOYU)
    return m


def kepce_yarim(renk=rgb('c98f22')):
    """Kepcenin +x yarisi, mafsal orijinde. Kapaliyken ic yuzler bitisir."""
    m = Ag()
    pr = [(0.0, -0.15), (1.9, -0.35), (2.35, -1.3), (1.7, -2.35), (0.0, -2.75)]
    for a, b in zip(pr[:-1], pr[1:]):
        m.dortgen((a[0], a[1], 1.7), (b[0], b[1], 1.7), (b[0], b[1], -1.7), (a[0], a[1], -1.7), 'metal', renk) if a[1] == -0.15 else \
            m.dortgen((b[0], b[1], 1.7), (b[0], b[1], -1.7), (a[0], a[1], -1.7), (a[0], a[1], 1.7), 'metal', renk)
    m.p[0]
    for s in (1, -1):
        for i in range(1, 4):
            a, b, c = pr[0], pr[i], pr[i + 1]
            A, B, C = [(q[0], q[1], s * 1.7) for q in (a, b, c)]
            m.ucgen_ekle(A, C, B, renk, 'metal') if s > 0 else m.ucgen_ekle(A, B, C, renk, 'metal')
            m.ucgen_ekle(A, B, C, tuple(q * 0.6 for q in renk)) if s > 0 else m.ucgen_ekle(A, C, B, tuple(q * 0.6 for q in renk))
    m.cubuk((0.06, -2.75, -1.75), (0.06, -2.75, 1.75), 0.22, 0.3, KOYU)
    return m


def saha_vinci(ac=24.0, yuk=17.0, renk=MAVI, gen=9.0, eksen='z'):
    """Lastik tekerlekli / rayli saha portal vinci. Aciklik x yonunde."""
    m = Ag()
    for s in (1, -1):
        x = s * ac / 2
        for t in (1, -1):
            m.cubuk((x, 1.4, t * gen / 2), (x, yuk, t * gen / 2 * 0.8), 0.85, renk=renk, bolge='metal')
            m.kutu(x, 0.3, t * gen / 2, 1.1, 1.3, 2.6, 'duz', KOYU)
        m.cubuk((x, 1.8, -gen / 2), (x, 1.8, gen / 2), 0.8, renk=renk)
        m.cubuk((x, yuk, -gen / 2 * 0.8), (x, yuk, gen / 2 * 0.8), 0.8, renk=renk)
        m.cubuk((x, yuk * 0.55, -gen / 2 * 0.9), (x, yuk, gen / 2 * 0.8), 0.4, renk=renk)
    for t in (1, -1):
        m.cubuk((-ac / 2 - 1.5, yuk + 0.6, t * 2.4), (ac / 2 + 1.5, yuk + 0.6, t * 2.4), 0.8, 1.6, renk, 'metal')
    m.kutu(ac * 0.12, yuk + 1.4, 0, 4.2, 1.5, 5.8, 'panel', BEYAZ)
    m.kutu(ac * 0.12 + 2.6, yuk - 2.4, 1.8, 1.8, 2.3, 1.9, 'kabin_cam', BEYAZ, alt=True)
    for t in (1, -1):
        for q in (1, -1):
            m.cubuk((ac * 0.12 + q, yuk + 1, t * 1.6), (ac * 0.12 + q, yuk * 0.62, t * 1.6), 0.09, renk=SIYAH, uc=False)
    m.kutu(ac * 0.12, yuk * 0.62 - 0.4, 0, 2.6, 0.5, 6.4, 'duz', SARI)
    m.kutu(-ac / 2, 3.0, 0, 1.8, 2.4, 3.2, 'panel', BEYAZ)
    return m


def portal_ayak(renk=rgb('5279a6')):
    m = Ag()
    for sx in (1, -1):
        for sz in (1, -1):
            m.cubuk((sx * 5.2, 1.2, sz * 5.2), (sx * 2.2, 11.5, sz * 2.2), 0.95, renk=renk, bolge='metal')
            m.kutu(sx * 5.2, 0.2, sz * 5.2, 1.0, 1.3, 3.2, 'duz', KOYU)
        m.cubuk((sx * 5.2, 1.8, -5.2), (sx * 5.2, 1.8, 5.2), 0.7, renk=renk)
    m.cubuk((-3.9, 6, -3.9), (3.9, 6, -3.9), 0.5, renk=renk)
    m.cubuk((-3.9, 6, 3.9), (3.9, 6, 3.9), 0.5, renk=renk)
    m.silindir((0, 11.2, 0), (0, 13.0, 0), 3.2, 3.0, 12, 'metal', KOYU)
    return m


def portal_ust(renk=rgb('5279a6')):
    """Donen ust yapi. +x bom yonu; bom ekseni (2.2, 15, 0)."""
    u = Ag()
    u.pahli_kutu(-2.4, 13.0, 0, 8.4, 4.6, 5.4, 0.3, 'panel', BEYAZ, 'duz')
    u.kutu(-2.4, 14.2, 0, 8.5, 0.8, 5.5, 'duz', renk)
    u.kutu(3.0, 14.0, 2.0, 2.0, 2.6, 2.0, 'kabin_cam', BEYAZ, alt=True)
    for s in (1, -1):
        u.cubuk((1.8, 13.5, s * 2.0), (-1.2, 25.5, s * 1.0), 0.6, renk=renk)
        u.cubuk((-5.2, 17.4, s * 2.0), (-1.4, 25.3, s * 1.0), 0.45, renk=renk)
    u.cubuk((-1.2, 25.4, 0), (-6.8, 22.5, 0), 0.7, renk=renk)
    u.kutu(-7.6, 20.6, 0, 2.2, 2.6, 3.6, 'metal', KOYU)
    u.silindir((-1.2, 25.6, -1.2), (-1.2, 25.6, 1.2), 0.7, 0.7, 8, renk=KOYU, alt=True)
    return u


def portal_bom(L=30.0, renk=rgb('5279a6')):
    """Yatik bom; oyunda z ekseni etrafinda kaldirilir. Uc (L, 0, 0)."""
    u = Ag()
    u.kafes((0, 0, 0), (L * 0.62, 0, 0), 2.3, 1.8, 6, renk, 0.42, 0.2)
    u.kafes((L * 0.62, 0, 0), (L, 0, 0), 1.5, 1.1, 4, renk, 0.34, 0.16)
    u.silindir((L, 0.1, -0.7), (L, 0.1, 0.7), 0.75, 0.75, 10, renk=SARI, alt=True)
    return u


def portal_kademe(k, L):
    """Doner vincin gelistirme kademesi: (ayak, ust, bom)."""
    renk = (rgb('b0573f'), rgb('2f74b8'), rgb('f3f1ea'))[k]
    ek = (KOYU, SARI, rgb('e8622a'))[k]
    a, u, b = portal_ayak(renk), portal_ust(renk), portal_bom(L, renk)
    # kablo tamburu, kabin merdiveni, halat makaralari, ikaz lambasi ve cizgili karsi agirlik
    import ayrinti
    ayrinti.halka(a, -5.9, 4.0, 0, 1.5, SARI, w=0.26, n=14, dis=4)
    a.cubuk((-5.2, 1.8, 0), (-5.9, 4.0, 0), 0.3, renk=KOYU)
    ayrinti.merdiven_kafes(a, -2.9, 1.8, 11.4, 2.9, (-0.7, 0.7))
    u.korkuluk([(1.4, 13.0, 3.1), (4.2, 13.0, 3.1), (4.2, 13.0, 0.9)], 1.1, SARI, 1.6, 0.09)
    u.kutu(2.6, 12.85, 2.0, 3.4, 0.16, 2.6, 'izgara', GRI)
    u.kutu(-3.4, 17.6, -1.2, 1.8, 1.0, 1.6, 'izgara', BEYAZ)
    u.kutu(-8.75, 20.6, 0, 0.1, 2.6, 3.6, 'tehlike')
    ayrinti.ikaz(u, -1.2, 26.2, 0, 0.7)
    for i in range(3):
        b.kutu(L * (0.80 + i * 0.07), -0.62, 0, L * 0.035, 1.3, 1.56, 'duz', KIRMIZI if i % 2 == 0 else BEYAZ, alt=True)
    if k >= 1:
        for sx in (1, -1):
            for sz in (1, -1):
                a.kutu(sx * 4.7, 2.6, sz * 4.7, 1.7, 1.3, 1.7, 'duz', ek)
            u.kutu(1.9, 17.6, sx * 2.4, 0.9, 0.7, 0.5, 'far', (1, 0.97, 0.85), alt=True)
        b.kutu(L * 0.98, -0.2, 0, 1.6, 0.9, 1.9, 'cizgili', BEYAZ)
        u.cubuk((-1.2, 25.6, 0), (-1.2, 29.5, 0), 0.2, renk=KIRMIZI)
    if k == 2:
        a.silindir((0, 7.4, 0), (0, 11.4, 0), 2.5, 2.9, 12, 'metal', ek)
        a.korkuluk([(-3.6, 11.6, 3.6), (3.6, 11.6, 3.6), (3.6, 11.6, -3.6), (-3.6, 11.6, -3.6), (-3.6, 11.6, 3.6)], 1.1, SARI, 2.4, 0.1)
        u.pahli_kutu(-7.4, 13.2, 0, 3.4, 3.8, 6.2, 0.3, 'panel', ek, 'duz')
        u.kutu(-2.4, 17.7, 0, 5.0, 1.4, 4.0, 'panel', BEYAZ, ust='duz', ust_renk=ek)
        b.kafes((0, 1.5, 0), (L * 0.55, 0.9, 0), 1.5, 1.0, 6, ek, 0.3, 0.15)
    return a, u, b


def seyyar_bunker(renk=SARI):
    """Kamyon ustu bosaltma hunisi. Altindan z yonunde kamyon gecer."""
    m = Ag()
    for sx in (1, -1):
        for sz in (1, -1):
            m.cubuk((sx * 3.7, 0, sz * 3.0), (sx * 3.2, 9.6, sz * 2.9), 0.5, renk=renk, bolge='metal')
        m.cubuk((sx * 3.6, 1.0, -3.0), (sx * 3.6, 1.0, 3.0), 0.4, renk=renk)
        m.kutu(sx * 3.7, 0, 3.0, 0.9, 1.0, 0.9, 'tehlike')
        m.kutu(sx * 3.7, 0, -3.0, 0.9, 1.0, 0.9, 'tehlike')
        m.cubuk((sx * 3.4, 5.4, -2.9), (sx * 3.3, 9.0, 2.9), 0.22, renk=renk, uc=False)
    A, B = [(-3.4, 9.6, 3.2), (3.4, 9.6, 3.2), (3.4, 9.6, -3.2), (-3.4, 9.6, -3.2)], [(-0.9, 5.2, 0.9), (0.9, 5.2, 0.9), (0.9, 5.2, -0.9), (-0.9, 5.2, -0.9)]
    for i in range(4):
        j = (i + 1) % 4
        m.dortgen(B[i], B[j], A[j], A[i], 'metal', renk, 2, 1)
        m.dortgen(B[j], B[i], A[i], A[j], 'metal', rgb('8d7a45'), 2, 1)
        a, b = A[i], A[j]
        m.dortgen(a, b, (b[0] * 1.02, 11.0, b[2] * 1.02), (a[0] * 1.02, 11.0, a[2] * 1.02), 'panel', renk)
        m.dortgen(b, a, (a[0] * 1.02, 11.0, a[2] * 1.02), (b[0] * 1.02, 11.0, b[2] * 1.02), 'panel', rgb('8d7a45'))
    m.silindir((0, 5.2, 0), (0, 4.4, 0), 0.75, 0.6, 10, renk=KOYU, ust=False)
    return m


def gemi_yukleyici():
    """Ihracat rihtiminin gemi yukleyicisi. Bant (x 0) ayaklarin arasindan gecer, kuyruk galerisi mali banttan
    yukari alir. Doner: govde, kol (menteseden +x'e 13.4 m), boru (kolun ucundan asagi, 1 m boy; oyunda uzar)."""
    g = Ag()
    r, k, ak = SARI, 1.0, rgb('2f74b8')
    for z in (-6.4, 6.4):
        for x in (-7.5, 8.5):
            g.cubuk((x, 1.4, z), (x * 0.86, 12.0, z * 0.7), k, k, r, 'metal')
            for d in (-1.5, 1.5):
                g.kutu(x, 0.25, z + d, 0.8, 0.9, 1.9, 'duz', KOYU)
            g.kutu(x, 1.15, z, 1.05, 0.7, 5.4, 'tehlike')
        g.cubuk((-7.2, 6.4, z * 0.86), (8.0, 6.4, z * 0.86), k * 0.7, renk=r, bolge='metal')
        g.cubuk((-7.2, 6.6, z * 0.86), (0.4, 11.8, z * 0.72), 0.34, renk=r)
        g.cubuk((8.0, 6.6, z * 0.86), (0.4, 11.8, z * 0.72), 0.34, renk=r)
    for x in (-6.6, 7.4):
        g.cubuk((x, 11.6, -4.8), (x, 11.6, 4.8), k * 0.9, renk=r, bolge='metal')
        g.cubuk((x * 1.06, 5.2, -5.4), (x * 1.06, 5.2, 5.4), 0.4, renk=r) if x < 0 else None
    g.kutu(0.4, 12.0, 0, 17.4, 0.55, 9.6, 'izgara', GRI)
    for z in (-4.7, 4.7):
        g.korkuluk([(-8.2, 12.55, z), (9.0, 12.55, z)], 1.1, rgb('d8dde0'), 2.9, 0.1)
    g.korkuluk([(-8.2, 12.55, -4.7), (-8.2, 12.55, 4.7)], 1.1, rgb('d8dde0'), 3.1, 0.1)
    # banttan yukari tasiyan kuyruk galerisi
    A, B = np.array([0.0, 3.2, 20.0]), np.array([0.6, 13.6, 2.4])
    for s in (-1.15, 1.15):
        o = np.array([s, 0, 0])
        g.cubuk(A + o, B + o, 0.32, 0.7, r, 'metal')
        g.cubuk(A + o + [0, 1.5, 0], B + o + [0, 1.5, 0], 0.18, renk=r, uc=False)
        for i in range(8):
            p, q = A + (B - A) * i / 8, A + (B - A) * (i + 1) / 8
            g.cubuk(p + o, q + o + [0, 1.5, 0], 0.14, renk=r, uc=False)
    g.cubuk(A + [0, 0.35, 0], B + [0, 0.35, 0], 1.9, 0.16, rgb('2b2c30'), 'duz')
    for f in (0.22, 0.52):
        p = A + (B - A) * f
        for s in (-1.7, 1.7):
            g.cubuk((s, 0.9, p[2]), (p[0] + s * 0.7, p[1] - 0.3, p[2]), 0.36, renk=r)
            g.kutu(s, 0.2, p[2], 0.6, 0.8, 1.4, 'duz', KOYU)
    # makine dairesi, dokum kulesi, karsi agirlik, kumanda kabini
    g.pahli_kutu(1.2, 12.55, 0, 5.4, 4.2, 6.0, 0.35, 'panel', BEYAZ, 'duz', rgb('d5d2c8'))
    g.kutu(1.2, 14.5, 0, 5.55, 0.7, 6.15, 'duz', ak)
    g.kutu(-5.6, 12.55, 0, 3.4, 2.8, 6.4, 'beton', rgb('8f949a'))
    g.kutu(-5.6, 13.6, 0, 3.55, 0.7, 6.55, 'tehlike', doseme=(3.5, 0.7))
    g.kutu(8.2, 11.0, 3.4, 2.6, 2.6, 2.4, 'kabin_cam', BEYAZ, alt=True)
    g.kutu(8.2, 13.6, 3.4, 2.8, 0.25, 2.6, 'duz', ak)
    for z in (-2.2, 2.2):
        g.cubuk((5.8, 12.5, z), (4.2, 23.6, z * 0.35), 0.6, renk=r, bolge='metal')
        g.cubuk((-5.0, 14.8, z), (4.2, 23.4, z * 0.35), 0.34, renk=r)
    g.cubuk((4.2, 23.6, -1.1), (4.2, 23.6, 1.1), 0.75, renk=r)
    g.kutu(4.2, 24.0, 0, 0.5, 0.7, 0.5, 'duz', KIRMIZI)
    # merdiven
    g.cubuk((-7.9, 0.6, -3.6), (-7.0, 12.4, 2.6), 0.9, 0.16, rgb('d8dde0'), 'izgara')
    b = Ag()
    for z in (-1.3, 1.3):
        b.cubuk((-0.4, 0, z), (13.4, 0, z), 0.5, 1.0, r, 'metal')
        b.cubuk((0.6, 2.2, z), (12.8, 2.2, z), 0.26, renk=r, uc=False)
        for i in range(6):
            b.cubuk((0.6 + i * 2.05, 0.3, z), (1.62 + i * 2.05, 2.2, z), 0.2, renk=r, uc=False)
            b.cubuk((1.62 + i * 2.05, 2.2, z), (2.65 + i * 2.05, 0.3, z), 0.2, renk=r, uc=False)
    b.kutu(6.4, 0.25, 0, 13.0, 0.3, 2.0, 'duz', rgb('2b2c30'))
    b.kutu(6.4, 1.0, 0, 12.0, 0.12, 2.75, 'sac', ak)
    b.pahli_kutu(13.4, -0.6, 0, 2.4, 2.8, 3.0, 0.25, 'panel', BEYAZ, 'duz', ak)
    t = Ag()
    t.silindir((0, 0, 0), (0, -1, 0), 0.72, 0.72, 12, renk=rgb('8f949a'), alt=True)
    return g, b, t


def kule_vinc_govde(renk=SARI, h=40.0):
    m = Ag()
    m.kutu(0, 0, 0, 5, 1.0, 5, 'beton', BETON)
    m.kafes((0, 1, 0), (0, h, 0), 1.9, 1.9, 16, renk, 0.32, 0.18)
    return m


def kule_vinc_ust(renk=SARI):
    """Donen kol; y=0 kule tepesi."""
    m = Ag()
    m.kutu(0, 0, 0, 2.4, 1.6, 2.4, 'metal', renk)
    m.kutu(1.6, -0.6, 1.4, 1.5, 2.0, 1.5, 'kabin_cam', BEYAZ, alt=True)
    m.kafes((0, 2.2, 0), (30, 2.2, 0), 1.5, 1.4, 13, renk, 0.26, 0.15)
    m.kafes((0, 2.2, 0), (-12, 2.2, 0), 1.5, 1.2, 5, renk, 0.26, 0.15)
    m.cubuk((0, 1.5, 0), (0, 9.5, 0), 0.7, renk=renk)
    m.cubuk((0, 9.3, 0), (22, 2.9, 0), 0.14, renk=KOYU, uc=False)
    m.cubuk((0, 9.3, 0), (-11, 2.9, 0), 0.14, renk=KOYU, uc=False)
    m.kutu(-10.5, -0.6, 0, 2.6, 2.6, 1.6, 'beton', GRI)
    m.cubuk((17, 1.4, 0), (17, -13, 0), 0.1, renk=SIYAH, uc=False)
    m.kutu(17, -14.2, 0, 0.9, 1.2, 0.9, 'duz', SARI)
    m.kutu(17, -17.2, 0, 3.4, 1.4, 1.4, 'beton', BETON, alt=True)
    for s in (1, -1):
        m.cubuk((17, -14.2, 0), (17 + s * 1.4, -15.8, 0), 0.08, renk=SIYAH, uc=False)
    return m


def tabela(en=9.0, boy=4.2):
    """Arsa tabelasi; on yuz +z."""
    m = Ag()
    for s in (1, -1):
        m.cubuk((s * en * 0.36, 0, 0), (s * en * 0.36, 2.0 + boy, 0), 0.32, renk=rgb('8b9298'))
        m.cubuk((s * en * 0.36, 2.4, -0.1), (s * en * 0.36, 0, -2.0), 0.2, renk=rgb('8b9298'), uc=False)
    m.kutu(0, 2.0, 0.2, en, boy, 0.25, 'duz', rgb('1d5a8c'), ust_renk=BEYAZ, alt=True)
    m.kutu(0, 2.0, 0.34, en, 0.35, 0.08, 'tehlike', doseme=(1.6, 0.35), alt=True)
    return m


def cali(rng):
    m = Ag()
    for i in range(int(rng.integers(1, 4))):
        r = 0.6 + rng.random() * 0.9
        a, d = rng.random() * 6.28, (0 if i == 0 else 1.2)
        t = 0.8 + rng.random() * 0.35
        _top(m, math.cos(a) * d, r * 0.55, math.sin(a) * d, r, tuple(min(1, q * t) for q in rgb('8a9150')), rng)
    return m


def toprak_yigini(rng, r=4.0, h=2.2, renk=rgb('a88a58')):
    m = Ag()
    n = 9
    al = [(math.cos(2 * math.pi * i / n) * r * (0.85 + rng.random() * 0.3), 0, math.sin(2 * math.pi * i / n) * r * (0.85 + rng.random() * 0.3)) for i in range(n)]
    us = [(p[0] * 0.38, h * (0.75 + rng.random() * 0.3), p[2] * 0.38) for p in al]
    for i in range(n):
        j = (i + 1) % n
        m.dortgen(al[j], al[i], us[i], us[j], 'kum', tuple(q * (0.92 + rng.random() * 0.16) for q in renk))
        m.ucgen_ekle((0, h, 0), us[j], us[i], renk, 'kum')
    return m


def iskele_kafesi(sx, sy, sz):
    """Insaat iskelesi (kutu cevresi)."""
    m = Ag()
    r, t = rgb('c7a03a'), rgb('9c7a4e')
    kat = max(1, round(sy / 4.2))
    for z in (-sz / 2, sz / 2):
        n = max(1, round(sx / 4.5))
        for i in range(n + 1):
            x = -sx / 2 + sx * i / n
            m.cubuk((x, 0, z), (x, sy, z), 0.16, renk=r, uc=False)
        for k in range(1, kat + 1):
            y = sy * k / kat
            m.cubuk((-sx / 2, y, z), (sx / 2, y, z), 0.14, renk=r, uc=False)
            m.kutu(0, y - 0.1, z + (0.7 if z > 0 else -0.7), sx, 0.12, 1.3, 'ahsap', t, alt=True)
            m.cubuk((-sx / 2, y - sy / kat, z), (-sx / 2 + sx / n, y, z), 0.1, renk=r, uc=False)
    for x in (-sx / 2, sx / 2):
        n = max(1, round(sz / 4.5))
        for i in range(1, n):
            z = -sz / 2 + sz * i / n
            m.cubuk((x, 0, z), (x, sy, z), 0.16, renk=r, uc=False)
        for k in range(1, kat + 1):
            y = sy * k / kat
            m.cubuk((x, y, -sz / 2), (x, y, sz / 2), 0.14, renk=r, uc=False)
    return m


# -- araclar --------------------------------------------------------------------------
def tekerler(m, x, zler, r=0.52, g=0.42):
    for z in zler:
        for s in (1, -1):
            m.silindir((s * (x - g), r, z), (s * x, r, z), r, r, 8, 'lastik', ust_bolge='lastik', alt=True)
            m.silindir((s * x, r, z), (s * (x + 0.04), r, z), r * 0.5, r * 0.45, 6, renk=rgb('c4c6c8'))


def cekici(renk):
    """Kamyon cekicisi; orijin arka aks (5. teker) ustunde, on +z."""
    m = Ag()
    m.kutu(0, 0.55, 1.4, 1.0, 0.45, 6.0, 'duz', KOYU)
    m.pahli_kutu(0, 0.75, 3.6, 2.5, 1.35, 2.3, 0.18, 'duz', renk)
    m.kutu(0, 2.0, 3.55, 2.36, 0.95, 2.06, 'kabin_cam', renk, ust_renk=renk)
    m.pahli_kutu(0, 2.92, 3.4, 2.5, 0.35, 2.1, 0.14, 'duz', renk)
    m.dortgen((-1.1, 2.95, 2.4), (1.1, 2.95, 2.4), (1.0, 3.6, 2.9), (-1.0, 3.6, 2.9), 'duz', renk)
    m.kutu(0, 0.45, 4.78, 2.5, 0.55, 0.22, 'duz', rgb('dcdcd8'))
    for s in (1, -1):
        m.kutu(s * 0.9, 0.95, 4.76, 0.42, 0.26, 0.12, 'far', (1, 0.96, 0.8))
        m.silindir((s * 1.15, 0.6, 1.0), (s * 1.15, 0.6, 2.2), 0.35, 0.35, 8, renk=rgb('c4c6c8'), alt=True)
    tekerler(m, 1.25, (3.6, 0.45, -0.75))
    return m


def dorse_tahil(renk):
    """Tahil dorsesi; orijin pim noktasi (on), arkaya -z uzanir. Ust acik."""
    m = Ag()
    L, w, y0, y1 = 9.6, 1.28, 1.15, 3.35
    z1, z0 = 0.9, 0.9 - L
    m.kutu(0, 0.85, (z0 + z1) / 2, 1.1, 0.35, L, 'duz', KOYU)
    for s in (1, -1):
        a, b = [(s * w, y0, z1), (s * w, y0, z0), (s * w, y1, z0), (s * w, y1, z1)], None
        if s < 0:
            a = [a[1], a[0], a[3], a[2]]
        m.dortgen(*a, 'vagon', renk, 3, 1)
        ic = tuple(q * 0.6 for q in renk)
        k = s * (w - 0.1)
        a = [(k, y0, z0), (k, y0, z1), (k, y1, z1), (k, y1, z0)]
        if s < 0:
            a = [a[1], a[0], a[3], a[2]]
        m.dortgen(*a, 'duz', ic, 3, 1)
        m.cubuk((s * (w - 0.03), y1, z0), (s * (w - 0.03), y1, z1), 0.2, 0.14, tuple(min(1, q * 1.15) for q in renk))
    m.dortgen((-w, y0, z1), (w, y0, z1), (w, y1, z1), (-w, y1, z1), 'vagon', renk)
    m.dortgen((w, y0, z1 - .1), (-w, y0, z1 - .1), (-w, y1, z1 - .1), (w, y1, z1 - .1), 'duz', tuple(q * 0.6 for q in renk))
    m.dortgen((w, y0, z0), (-w, y0, z0), (-w, y1, z0), (w, y1, z0), 'vagon', renk)
    m.dortgen((-w, y0, z0 + .1), (w, y0, z0 + .1), (w, y1, z0 + .1), (-w, y1, z0 + .1), 'duz', tuple(q * 0.6 for q in renk))
    m.dortgen((-w, y0 + .05, z1), (w, y0 + .05, z1), (w, y0 + .05, z0), (-w, y0 + .05, z0), 'duz', tuple(q * 0.5 for q in renk), 1, 3)
    for s in (1, -1):
        m.kutu(s * 0.95, 1.2, z0 - 0.02, 0.4, 0.22, 0.06, 'far', (1, 0.2, 0.15))
    tekerler(m, 1.25, (z0 + 1.0, z0 + 2.2, z0 + 3.4))
    return m


def cekici_kademe(k, i):
    """Filo kademesi: 1 yenilenmis, 2 tek renk sirket filosu."""
    renk = ((rgb('2f74b8'), BEYAZ, rgb('e0a83a'))[i % 3], BEYAZ)[k - 1]
    ek = rgb('dcdcd8') if k == 1 else rgb('e8622a')
    m = cekici(renk)
    # ruzgarlik, yan etek, krom boru
    m.dortgen((-1.15, 3.25, 3.5), (1.15, 3.25, 3.5), (1.1, 4.15, 2.5), (-1.1, 4.15, 2.5), 'duz', ek)
    m.kutu(0, 3.27, 2.45, 2.3, 0.86, 0.16, 'duz', ek)
    for s in (1, -1):
        m.kutu(s * 1.2, 0.45, 1.6, 0.12, 0.7, 2.6, 'duz', ek)
        m.silindir((s * 0.95, 1.2, 2.1), (s * 0.95, 3.9, 2.1), 0.14, 0.14, 6, renk=rgb('e2e4e6'))
        m.kutu(s * 0.6, 4.1, 2.75, 0.3, 0.16, 0.16, 'far', (1, 0.8, 0.3))
    if k == 2:
        m.kutu(0, 1.45, 3.6, 2.54, 0.3, 2.34, 'duz', ek)
    return m


def dorse_kademe(k):
    renk = rgb('d6dcdf') if k == 1 else BEYAZ
    ek = rgb('2f74b8') if k == 1 else rgb('e8622a')
    m = dorse_tahil(renk)
    for s in (1, -1):
        m.kutu(s * 1.3, 2.1 if k == 1 else 1.9, -3.9, 0.05, 0.4 if k == 1 else 0.85, 9.5, 'duz', ek)
        if k == 2:
            m.kutu(s * 1.25, 0.5, -2.2, 0.08, 0.62, 5.0, 'duz', ek)
    return m


def dorse_konteyner(renk_k):
    m = Ag()
    m.kutu(0, 0.95, -4.9, 2.3, 0.35, 12.2, 'duz', KOYU)
    tekerler(m, 1.25, (-10.0, -8.8, -7.6))
    konteyner(m, 0, 1.32, -4.9, 'z', renk_k, tip=1)
    return m


def otomobil(renk):
    m = Ag()
    m.pahli_kutu(0, 0.3, 0, 1.8, 0.62, 4.3, 0.14, 'duz', renk)
    m.pahli_kutu(0, 0.9, -0.25, 1.6, 0.6, 2.3, 0.28, 'kabin_cam', (0.8, 0.85, 0.9), 'duz', renk)
    for s in (1, -1):
        m.kutu(s * 0.6, 0.5, 2.12, 0.35, 0.18, 0.08, 'far', (1, 0.96, 0.8))
        m.kutu(s * 0.6, 0.55, -2.12, 0.35, 0.16, 0.08, 'far', (1, 0.2, 0.15))
    tekerler(m, 0.92, (1.35, -1.35), 0.34, 0.25)
    return m


def forklift():
    m = Ag()
    m.pahli_kutu(0, 0.35, -0.4, 1.3, 1.0, 2.3, 0.15, 'duz', SARI)
    for s in (1, -1):
        for z in (0.5, -1.0):
            m.cubuk((s * 0.55, 1.3, z), (s * 0.5, 2.4, z), 0.1, renk=KOYU)
        m.cubuk((s * 0.4, 0.2, 0.95), (s * 0.4, 3.2, 0.95), 0.14, renk=KOYU)
        m.kutu(s * 0.35, 0.25, 1.6, 0.16, 0.08, 1.3, 'duz', KOYU)
    m.kutu(0, 2.4, -0.25, 1.3, 0.1, 1.9, 'duz', KOYU)
    m.kutu(0, 0.35, 1.7, 1.2, 1.1, 1.1, 'ahsap', rgb('c89a62'))
    tekerler(m, 0.72, (0.6, -1.1), 0.35, 0.28)
    return m


def istifci():
    """Reach stacker."""
    m = Ag()
    m.pahli_kutu(0, 0.9, -0.6, 3.2, 1.5, 7.2, 0.25, 'duz', TURUNCU)
    m.kutu(0, 2.4, 0.6, 1.7, 1.7, 1.8, 'kabin_cam', BEYAZ, ust_renk=KOYU)
    m.cubuk((0.9, 2.6, -3.6), (0.9, 7.0, 5.0), 0.8, renk=TURUNCU)
    m.kutu(0, 5.8, 5.4, 9.5, 0.6, 1.4, 'duz', SARI)
    tekerler(m, 1.9, (2.0, -3.2), 0.85, 0.7)
    return m


def lokomotif(k=0):
    """Manevra lokomotifi, kademe 0 eski, 1 yenilenmis, 2 modern. Boy 16.4; on +z, orijin ortada."""
    renk = (rgb('3f6b52'), rgb('2f74b8'), rgb('f3f1ea'))[k]
    ek = (rgb('d8a23a'), SARI, rgb('e8622a'))[k]
    m = Ag()
    m.kutu(0, 0.9, 0, 2.7, 0.5, 16.0, 'duz', KOYU)
    if k < 2:
        m.pahli_kutu(0, 1.4, -1.9, 2.2, 2.3 + 0.25 * k, 11.4, 0.2, 'izgara', renk, 'duz', renk)
        m.kutu(0, 1.4, 5.4, 2.9, 3.0, 2.9, 'cam_serit', ek, doseme=(2.8, 3.0), ust_renk=renk)
        m.kutu(0, 4.4, 5.4, 3.0, 0.25, 3.1, 'duz', renk)
        m.kutu(0, 1.4, 7.35, 2.5, 1.5, 0.9, 'tehlike')
        m.kutu(0, 3.7 + 0.25 * k, -2, 1.2, 0.6, 2.5, 'izgara', KOYU)
        m.silindir((0, 3.7, -5), (0, 4.7, -5), 0.3, 0.3, 8, renk=SIYAH)
        for s in (1, -1):
            m.kutu(s * 0.8, 2.3, 7.82, 0.4, 0.3, 0.08, 'far', (1, 0.96, 0.8))
            m.korkuluk([(s * 1.3, 1.4, -7.6), (s * 1.3, 1.4, 3.6)], 1.0, ek, 2.8, 0.08)
            if k:
                m.kutu(s * 1.12, 2.2, -1.9, 0.06, 0.6, 11.0, 'duz', ek)
    else:
        m.pahli_kutu(0, 1.4, 0, 2.8, 2.7, 15.2, 0.35, 'duz', renk, 'duz', rgb('c9ced2'))
        for s in (1, -1):
            m.kutu(s * 1.41, 1.8, 0, 0.05, 0.75, 14.4, 'duz', ek)
            m.kutu(s * 1.41, 2.9, -1.0, 0.05, 0.7, 7.0, 'izgara', KOYU)
            m.kutu(s * 0.85, 1.75, 7.62, 0.45, 0.28, 0.08, 'far', (1, 0.96, 0.8))
        for z in (7.62, -7.62):
            m.kutu(0, 2.75, z, 2.3, 1.05, 0.08, 'kabin_cam', (0.7, 0.8, 0.9))
        m.kutu(0, 4.1, -1, 1.7, 0.45, 6.5, 'izgara', KOYU)
        m.kutu(0, 4.1, 4.6, 1.5, 0.4, 1.6, 'panel', BEYAZ)
    tekerler(m, 0.95, (-6, -4.4, -2.8, 2.8, 4.4, 6), 0.5, 0.2)
    return m


def _boji(m):
    m.kutu(0, 0.86, 0, 2.6, 0.42, 13.6, 'duz', KOYU)
    m.kutu(0, 0.95, 0, 0.5, 0.25, 14.6, 'duz', KOYU)
    tekerler(m, 0.95, (-5, -3.6, 3.6, 5), 0.48, 0.2)


def vagon(renk):
    """Yan hatta duran ustu acik vagon."""
    m = Ag()
    _boji(m)
    m.kutu(0, 1.3, 0, 2.7, 2.2, 12.6, 'vagon', renk, doseme=(4.2, 2.2), ust='tane', ust_renk=rgb('6d5a44'))
    return m


def vagon_duz():
    """Konteyner vagonu; kutu y=1.38 uzerine oturur."""
    m = Ag()
    _boji(m)
    for s in (1, -1):
        m.kutu(s * 1.15, 1.18, 0, 0.3, 0.2, 13.0, 'duz', rgb('b8503c'))
    for z in (-5.9, -2, 2, 5.9):
        m.kutu(0, 1.18, z, 2.6, 0.2, 0.4, 'duz', rgb('b8503c'))
    return m


def vagon_sarnic(renk=rgb('dfe2e0')):
    m = Ag()
    _boji(m)
    m.silindir((0, 2.55, -6.1), (0, 2.55, 6.1), 1.42, 1.42, 16, 'tank', renk, ust=False, nv=2)
    for s in (1, -1):
        m.silindir((0, 2.55, s * 6.1), (0, 2.55, s * 6.55), 1.42, 0.7, 16, renk=renk)
        m.kutu(0, 1.25, s * 4.3, 2.3, 0.6, 0.6, 'duz', KOYU)
        m.cubuk((s * 0.62, 4.02, -2.6), (s * 0.62, 4.02, 2.6), 0.08, renk=SARI, uc=False)
        m.kutu(s * 1.40, 2.2, 0, 0.08, 0.7, 5.0, 'duz', rgb('2f74b8'))
    m.silindir((0, 3.85, 0), (0, 4.35, 0), 0.62, 0.62, 10, renk=rgb('b9bec0'), ust_renk=rgb('9aa0a4'))
    m.kutu(0, 3.94, 0, 1.2, 0.06, 5.4, 'izgara', GRI)
    return m


def dorse_tanker(k=0):
    """Sivi tasiyan dorse; pim noktasi orijinde, arkaya -z uzanir."""
    renk = (rgb('c9cfd2'), rgb('dfe6ea'), BEYAZ)[k]
    ek = (rgb('8d6a4a'), rgb('2f74b8'), rgb('e8622a'))[k]
    m = Ag()
    m.kutu(0, 0.85, -3.9, 1.0, 0.35, 9.4, 'duz', KOYU)
    m.silindir((0, 2.28, -8.5), (0, 2.28, 0.6), 1.2, 1.2, 16, 'tank', renk, ust=False, nv=1)
    for z, u, r in ((0.6, 0.95, 0.8), (-8.5, -8.85, 0.8)):
        m.silindir((0, 2.28, z), (0, 2.28, u), 1.2, r, 16, renk=renk)
    for z in (-7.4, -5.0, -2.6, -0.3):
        m.silindir((0, 2.28, z - 0.08), (0, 2.28, z + 0.08), 1.25, 1.25, 16, renk=ek, ust=False)
    for z in (-6.4, -3.9, -1.4):
        m.silindir((0, 3.42, z), (0, 3.68, z), 0.34, 0.34, 8, renk=rgb('9aa0a4'))
    m.kutu(0.75, 3.36, -3.9, 0.5, 0.06, 8.0, 'izgara', GRI)
    for s in (1, -1):
        m.kutu(s * 1.18, 0.75, -5.6, 0.1, 0.55, 5.6, 'duz', ek)
        m.kutu(s * 0.95, 1.2, -8.75, 0.4, 0.22, 0.2, 'far', (1, 0.2, 0.15))
    m.cubuk((1.1, 0.9, -8.6), (0.7, 3.4, -8.7), 0.1, renk=GRI, uc=False)
    tekerler(m, 1.25, (-7.7, -6.5, -5.3))
    return m


def sivi_tank(r=8.3, h=10.5):
    """Terminal tanki. +x+z kosesinde seviye camli yarik (dolgu oyunda cizilir)."""
    m = tank(r, h, rgb('f2eee4'))
    c = math.sqrt(0.5)
    g = Ag()
    for s in (1, -1):
        g.kutu(s * 1.05, 1.0, r + 0.05, 0.28, h - 1.6, 0.6, 'duz', KOYU)
    for y in (0.75, h - 0.9):
        g.kutu(0, y, r + 0.05, 2.4, 0.32, 0.6, 'duz', KOYU)
    g.dortgen((-0.95, 1.0, r + 0.12), (0.95, 1.0, r + 0.12), (0.95, h - 0.7, r + 0.12), (-0.95, h - 0.7, r + 0.12), 'duz', rgb('3c4b56'), 1, 3)
    m.ekle(g, (0, 0, 0), 45)
    m.silindir((0, 0, 0), (0, 0.35, 0), r + 0.9, r + 0.9, 28, 'beton', BETON, ust_bolge='beton', ust_renk=BETON)
    return m


def pompa_evi(k=0):
    """Pompa istasyonu, kademe 0..2: motorlu pompalar ve cati."""
    ek = (rgb('8d6a4a'), rgb('2f74b8'), rgb('e8622a'))[k]
    m = Ag()
    m.kutu(0, 0, 0, 14, 0.35, 11, 'beton', BETON)
    n = 2 + k
    for i in range(n):
        x = (i - (n - 1) / 2) * (11.0 / n)
        m.kutu(x, 0.35, 0.6, 1.8, 0.4, 5.6, 'duz', KOYU)
        m.silindir((x, 1.5, 0.9), (x, 1.5, 3.3), 0.75, 0.75, 12, renk=ek, alt=True)
        m.silindir((x, 1.5, 3.3), (x, 1.5, 3.7), 0.5, 0.4, 10, renk=KOYU)
        m.silindir((x, 1.5, -0.4), (x, 1.5, 0.5), 1.05, 1.05, 12, renk=rgb('5279a6'), alt=True)
        m.silindir((x, 1.5, -4.8), (x, 1.5, -0.4), 0.36, 0.36, 8, renk=CELIK)
        m.silindir((x, 1.6, 0.05), (x, 3.0, 0.05), 0.34, 0.34, 8, renk=CELIK)
        m.silindir((x, 3.0, 0.05), (x, 3.0, -4.8), 0.34, 0.34, 8, renk=CELIK)
        m.silindir((x - 0.08, 2.2, -3.2), (x + 0.08, 2.2, -3.2), 0.6, 0.6, 10, renk=KIRMIZI, alt=True)
    for x in (-6.4, 6.4):
        for z in (-4.6, 4.9):
            m.cubuk((x, 0.35, z), (x, 5.2 if z < 0 else 4.5, z), 0.3, renk=GRI)
    m.dortgen((-7.1, 4.5, 5.6), (7.1, 4.5, 5.6), (7.1, 5.3, -5.3), (-7.1, 5.3, -5.3), 'sac', ek if k else rgb('b9b3a6'), 4, 3)
    m.dortgen((7.1, 4.45, 5.6), (-7.1, 4.45, 5.6), (-7.1, 5.25, -5.3), (7.1, 5.25, -5.3), 'duz', KOYU)
    return m


def kol_taban():
    """Yukleme kolunun ayagi; mafsal y=9."""
    m = Ag()
    m.kutu(0, 0, 0, 1.9, 0.5, 1.9, 'beton', BETON)
    m.silindir((0, 0.5, 0), (0, 8.4, 0), 0.42, 0.38, 10, renk=BEYAZ)
    m.silindir((0, 2.6, 0), (0, 3.4, 0), 0.6, 0.6, 10, renk=KIRMIZI)
    m.silindir((0, 9, -0.6), (0, 9, 0.6), 0.75, 0.75, 12, renk=SARI, alt=True)
    m.silindir((0, 1.2, 0), (2.8, 1.2, 0), 0.34, 0.34, 8, renk=CELIK)
    return m


def kol_parca(L, renk, agirlik=False):
    """Mafsalli kol parcasi; +x yonunde L."""
    m = Ag()
    m.silindir((0, 0, 0), (L, 0, 0), 0.32, 0.3, 8, renk=renk)
    m.cubuk((0.3, 0.55, 0), (L - 0.3, 0.4, 0), 0.18, renk=KOYU)
    m.silindir((L, 0, -0.45), (L, 0, 0.45), 0.5, 0.5, 10, renk=SARI, alt=True)
    if agirlik:
        m.cubuk((0, 0, 0), (-2.6, 0.5, 0), 0.34, renk=renk)
        m.kutu(-3.0, -0.4, 0, 1.3, 1.7, 1.5, 'duz', KOYU, alt=True)
    else:
        m.silindir((L, 0, 0), (L, -0.9, 0), 0.34, 0.45, 8, renk=KOYU, alt=True)
    return m


def tanker_dolum(k=0):
    """Tanker kamyonu dolum koprusu: yol z yonunde, x=0; kollar oyunda gorunur."""
    ek = (rgb('8d6a4a'), rgb('2f74b8'), rgb('e8622a'))[k]
    m = Ag()
    for x in (-4.2, 3.0):
        for z in (-5.5, 5.5):
            m.cubuk((x, 0, z), (x, 6.4, z), 0.36, renk=GRI, bolge='metal')
        m.kutu(x, 0, 0, 0.7, 0.6, 12.0, 'tehlike', doseme=(2, 0.6))
    m.kutu(-3.7, 4.0, 0, 1.6, 0.18, 11.0, 'izgara', GRI)
    m.korkuluk([(-2.95, 4.18, -5.4), (-2.95, 4.18, 5.4)], 1.0, SARI, 2.7, 0.09)
    m.kutu(-0.6, 6.4, 0, 9.2, 0.3, 13.2, 'sac', ek, doseme=(4, 4), ust='sac', ust_renk=ek, alt=True)
    m.kutu(-0.6, 6.0, 6.55, 9.3, 0.75, 0.15, 'duz', BEYAZ)
    for z in (-1.2, 0, 1.2):
        m.silindir((-4.9, 0.6, z), (-4.9, 5.2, z), 0.2, 0.2, 6, renk=CELIK)
        m.silindir((-4.9, 5.2, z), (-3.0, 5.2, z), 0.2, 0.2, 6, renk=CELIK)
    m.kutu(-4.6, 1.0, 3.2, 0.9, 1.7, 1.3, 'panel', BEYAZ)
    return m


def dolum_hortumu():
    """Tanker ve vagon ustune inen dolum borusu; orijin ust mafsal, asagi iner."""
    m = Ag()
    m.silindir((0, 0, 0), (0, -1.6, 0), 0.2, 0.2, 8, renk=BEYAZ, alt=True)
    m.silindir((0, -1.6, 0), (0, -1.9, 0), 0.34, 0.26, 8, renk=SARI, alt=True)
    return m


def ray_rafi():
    """Bir vagonluk sivi dolum koprusu (14.6 m, x yonunde); ray z=0, platform -z tarafinda."""
    m = Ag()
    for x in (-5, 5):
        m.cubuk((x, 0, -3.6), (x, 6.4, -3.6), 0.34, renk=GRI, bolge='metal')
        m.cubuk((x, 6.2, -3.9), (x, 6.2, 0.9), 0.28, renk=GRI)
    m.kutu(0, 4.4, -2.6, 14.6, 0.18, 1.7, 'izgara', GRI)
    m.korkuluk([(-7.3, 4.58, -1.8), (7.3, 4.58, -1.8)], 1.0, SARI, 3.6, 0.09)
    for i, r in enumerate((rgb('d9b13c'), rgb('8a4a22'), rgb('3fae9c'))):
        m.silindir((-7.3, 5.6 + 0.0 * i, -3.0 - i * 0.55), (7.3, 5.6, -3.0 - i * 0.55), 0.2, 0.2, 6, renk=r)
    m.silindir((0, 5.6, -3.3), (0, 6.5, -3.3), 0.2, 0.2, 6, renk=CELIK)
    m.silindir((0, 6.5, -3.3), (0, 6.5, 0.1), 0.2, 0.2, 6, renk=CELIK)
    m.kutu(0, 6.75, -1.4, 14.6, 0.14, 5.4, 'sac', rgb('c2beb2'), doseme=(5, 5), alt=True)
    return m


def ray_vinci(k=0, z0=99.0, z1=121.2, on=91.0, arka=123.5, yuk=16.5):
    """Tren istasyonunun portal vinci. Kirisler z yonunde; model z ekseni dunya z'sidir, orijin x=0, z=0."""
    renk = (rgb('5f7f8c'), rgb('2f74b8'), rgb('f3f1ea'))[k]
    ek = (rgb('b08a4a'), SARI, rgb('e8622a'))[k]
    m = Ag()
    for z in (z0, z1):
        for s in (1, -1):
            m.cubuk((s * 8.2, 1.3, z), (s * 7.6, yuk, z), 0.85 + 0.1 * k, renk=renk, bolge='metal')
            m.kutu(s * 8.2, 0.3, z, 3.2, 1.1, 1.0, 'duz', KOYU)
            m.cubuk((s * 7.8, yuk - 3.6, z), (s * 4.4, yuk - 0.5, z), 0.4, renk=renk)
        m.cubuk((-8.2, 1.8, z), (8.2, 1.8, z), 0.75, renk=renk)
        m.cubuk((-8.0, yuk - 0.4, z), (8.0, yuk - 0.4, z), 0.95, 1.1, renk, 'metal')
    for s in (1, -1):
        m.cubuk((s * 3.0, yuk + 0.7, on), (s * 3.0, yuk + 0.7, arka), 0.8, 1.7, renk, 'metal')
        m.korkuluk([(s * 3.7, yuk + 1.5, on), (s * 3.7, yuk + 1.5, arka)], 1.0, ek, 4.0, 0.09)
    for z in (on, arka):
        m.cubuk((-3.0, yuk + 0.7, z), (3.0, yuk + 0.7, z), 0.7, 1.4, ek, 'metal')
    m.kutu(8.1, 2.4, z1, 1.6, 2.4, 2.0, 'panel', BEYAZ)
    if k:
        for z in (z0 + 4, z1 - 5):
            for s in (1, -1):
                m.kutu(s * 3.0, yuk - 0.5, z, 0.9, 0.4, 1.2, 'far', (1, 0.97, 0.85), alt=True)
    if k == 2:
        for z in (z0, z1):
            for s in (1, -1):
                m.kutu(s * 7.98, 6.0, z, 1.35, 1.6, 1.25, 'duz', ek)
    return m


def ray_arabasi():
    """Ray vincinin arabasi; y=0 kiris ustu."""
    m = Ag()
    m.kutu(0, 0.0, 0, 7.4, 0.8, 4.2, 'metal', GRI, alt=True)
    m.kutu(0, 0.8, 0, 3.4, 1.3, 3.0, 'panel', BEYAZ)
    m.kutu(2.0, -3.6, 1.9, 1.7, 2.2, 1.8, 'kabin_cam', BEYAZ, alt=True, ust_renk=BEYAZ)
    m.cubuk((2.0, -1.4, 1.9), (2.0, 0.1, 1.9), 0.4, renk=GRI)
    return m


# -- yapilar -----------------------------------------------------------------------------
def silo_sutunu(r=5.4, yuk=30.0, ara=10.9):
    """Yan yana kurulan bir silo dilimi: arka arkaya 2 beton silo + galeri parcasi. Yerel x=0 dilim ortasi, on yuz +z."""
    m = Ag()
    m.kutu(0, 0, 0, ara, 3.4, 2 * ara + 1.0, 'beton', BETON, doseme=(6, 3.4))
    x = 0.0
    for s in (1, -1):
        m.silindir((x, 3.4, s * ara / 2), (x, yuk, s * ara / 2), r, r, 20, 'silo', rgb('ded6c4'), ust=False, nv=4)
        m.silindir((x, yuk, s * ara / 2), (x, yuk + 0.7, s * ara / 2), r + 0.15, r + 0.15, 20, 'duz', rgb('c9c1af'), ust=True, ust_bolge='bitum', ust_renk=rgb('b5ae9f'))
        m.silindir((x + 2.4, yuk + 0.7, s * (ara / 2 + 2.2)), (x + 2.4, yuk + 1.7, s * (ara / 2 + 2.2)), 0.6, 0.6, 6, renk=GRI)
    # seviye camli yarik (ic dolgu oyunda cizilir)
    zf = ara / 2 + r
    m.kutu(x - 1.05, 6.0, zf - 0.05, 0.3, 21.4, 0.7, 'duz', KOYU)
    m.kutu(x + 1.05, 6.0, zf - 0.05, 0.3, 21.4, 0.7, 'duz', KOYU)
    m.kutu(x, 27.3, zf - 0.05, 2.4, 0.4, 0.7, 'duz', KOYU)
    m.kutu(x, 5.6, zf - 0.05, 2.4, 0.4, 0.7, 'duz', KOYU)
    m.dortgen((x - 0.9, 6, zf + 0.06), (x + 0.9, 6, zf + 0.06), (x + 0.9, 27.3, zf + 0.06), (x - 0.9, 27.3, zf + 0.06), 'duz', rgb('4a5a66'), 1, 4)
    m.silindir((x, 3.6, zf + 1.6), (x, 5.8, zf - 0.6), 0.45, 0.6, 8, renk=CELIK)
    m.korkuluk([(-ara / 2, yuk + 0.7, ara), (ara / 2, yuk + 0.7, ara)], 1.1, rgb('d6d2c6'), 4, 0.1)
    m.kutu(0, yuk + 0.7, 0, ara, 4.0, 5.2, 'cam_serit', rgb('dcd5c5'), doseme=(5.4, 4.0), ust='sac', ust_renk=rgb('b9b4a8'))
    import ayrinti
    ayrinti.silo_dilimi(m, r, yuk, ara, zf)
    return m


def silo_kulesi(yuk=30.0):
    """Tahil asansoru kulesi (silolarin dogu ucu)."""
    m = Ag()
    m.kutu(0, 0, 0, 9.4, yuk + 14, 11.0, 'silo', rgb('e6dfd0'), doseme=(9.4, 11), ust='bitum', ust_renk=rgb('a8a297'))
    for k in range(6):
        for (dx, dz, sx, sz) in ((0, 5.52, 3.4, 0.1), (4.72, 2.6, 0.1, 3.4)):
            m.kutu(dx, 4 + k * 6.6, dz, sx, 2.6, sz, 'pencere_tek', rgb('e6dfd0'))
    m.kutu(0, yuk + 14, 0, 10.2, 0.8, 11.8, 'duz', rgb('cfc7b6'), ust='bitum', ust_renk=rgb('a8a297'))
    m.kutu(-1, yuk + 14.8, 0, 4.4, 3.0, 5.0, 'panel', rgb('cfc7b6'), ust_renk=GRI)
    m.kafes((2.6, yuk + 14.8, 2), (2.6, yuk + 23, 2), 0.9, 0.9, 5, KIRMIZI, 0.14, 0.09)
    import ayrinti
    ayrinti.silo_kulesi(m, yuk)
    return m


def tank(r=8.0, h=9.0, renk=rgb('f0ece0')):
    m = Ag()
    m.silindir((0, 0, 0), (0, h, 0), r, r, 28, 'tank', renk, ust=False, nv=2)
    m.silindir((0, h, 0), (0, h + r * 0.14, 0), r + 0.15, r * 0.12, 28, 'bitum', rgb('d9d4c6'), ust=True)
    m.silindir((0, h - 0.1, 0), (0, h + 0.35, 0), r + 0.2, r + 0.2, 28, renk=rgb('cfcabb'), ust=False)
    n = 13
    for i in range(n):
        a0, a1 = math.radians(200 + i * 9), math.radians(200 + (i + 1) * 9)
        y0, y1 = i * h / n, (i + 1) * h / n
        for q in (r + 0.5,):
            m.cubuk((q * math.cos(a0), y0 + 0.5, -q * math.sin(a0)), (q * math.cos(a1), y1 + 0.5, -q * math.sin(a1)), 0.8, 0.14, rgb('c2c5c6'), uc=False)
    for i in range(24):
        a0, a1 = 2 * math.pi * i / 24, 2 * math.pi * (i + 1) / 24
        m.cubuk((r * math.cos(a0), h + 1.25, r * math.sin(a0)), (r * math.cos(a1), h + 1.25, r * math.sin(a1)), 0.1, renk=SARI, uc=False)
        m.cubuk((r * math.cos(a0), h + 0.3, r * math.sin(a0)), (r * math.cos(a0), h + 1.25, r * math.sin(a0)), 0.1, renk=SARI, uc=False)
    m.silindir((0, 0.8, r - 0.5), (0, 0.8, r + 4), 0.35, 0.35, 8, renk=CELIK)
    return m


def depo(sx=44.0, sz=20.0, h=6.5, cati=rgb('cbc6ba'), duvar=rgb('d8cfbd'), bolge='sac', bol=1):
    """Besik catili ambar. Mahya x boyunca; bol: yan yana cati sayisi."""
    m = Ag()
    d = sz / bol
    m.kutu(0, 0, 0, sx, h, sz, 'panel', duvar, doseme=(5.5, h), atla='z+ y+')
    n = max(2, round(sx / 7.4))
    for i in range(n):
        x0, x1 = -sx / 2 + sx * i / n, -sx / 2 + sx * (i + 1) / n
        m.dortgen((x0, 0, sz / 2), (x1, 0, sz / 2), (x1, h, sz / 2), (x0, h, sz / 2), 'depo_kapi' if i % 3 != 1 else 'panel', duvar)
    for k in range(bol):
        z = -sz / 2 + d * (k + 0.5)
        m.besik_cati(0, h, z, sx, d, d * 0.17, 0.7, cati, bolge, duvar, 'panel')
        m.kutu(0, h + d * 0.17 - 0.35, z, sx * 0.86, 0.75, 1.3, 'duz', tuple(q * 0.82 for q in cati), ust_renk=cati)
    return m


def ofis(sx, kat, sz, renk=rgb('ece6d8'), bolge='ofis', kat_h=3.4, m=None, x=0, z=0, cati=rgb('b8b1a4'), birim=5.2):
    m = m or Ag()
    h = kat * kat_h
    m.kutu(x, 0, z, sx, h, sz, bolge, renk, doseme=(birim, kat_h), ust='bitum', ust_renk=cati)
    # korkuluk duvari
    for s in (1, -1):
        m.kutu(x + s * (sx / 2 - 0.15), h, z, 0.5, 0.8, sz + 0.2, 'duz', renk)
        m.kutu(x, h, z + s * (sz / 2 - 0.15), sx + 0.2, 0.8, 0.5, 'duz', renk)
    rng = np.random.default_rng(int(sx * 10 + sz + kat))
    for _ in range(max(1, int(sx * sz / 90))):
        a, b = (rng.random() - 0.5) * (sx - 5), (rng.random() - 0.5) * (sz - 5)
        m.kutu(x + a, h, z + b, 2.0 + rng.random(), 1.1, 1.6, 'izgara', rgb('c9c9c4'), ust_renk=rgb('d8d8d2'))
    return m


def konut_blok(sx, kat, sz, tip, rng):
    m = Ag()
    h = kat * 3.1
    renkler = [(rgb('f3e6cf'), 'konut'), (rgb('fff0e4'), 'konut2'), (rgb('e3ddd2'), 'konut'), (rgb('ffffff'), 'ofis'), (rgb('f6d9b8'), 'konut'),
               (rgb('d8e2e4'), 'konut2'), (rgb('f0cfae'), 'konut2'), (rgb('e9e6da'), 'konut'), (rgb('dfd0c0'), 'konut')]
    r, b = renkler[tip % 9]
    m.kutu(0, 0, 0, sx, h, sz, b, r, doseme=(4.6, 3.1), ust='bitum', ust_renk=rgb('b9ada0'))
    if tip % 3 == 0:
        m.besik_cati(0, h, 0, sx, sz, sz * 0.24, 0.6, [rgb('c8694a'), rgb('b95b40'), rgb('d07a56')][tip % 7 % 3], 'kiremit', r, 'duz', eksen='x' if sx >= sz else 'z')
    else:
        for s in (1, -1):
            m.kutu(s * (sx / 2 - 0.15), h, 0, 0.45, 0.8, sz, 'duz', r)
            m.kutu(0, h, s * (sz / 2 - 0.15), sx, 0.8, 0.45, 'duz', r)
        m.kutu(sx * 0.2, h, sz * 0.12, 3.0, 2.2, 3.2, 'duz', r, ust_renk=rgb('a8a095'))
        m.silindir((-sx * 0.25, h, -sz * 0.2), (-sx * 0.25, h + 1.4, -sz * 0.2), 0.8, 0.8, 8, renk=rgb('d7dadb'))
    if tip % 5 in (1, 4):
        for k in range(1, kat):
            m.kutu(0, k * 3.1 - 0.1, sz / 2 + 0.6, sx * 0.5, 0.2, 1.3, 'duz', BEYAZ)
            m.kutu(0, k * 3.1 + 0.1, sz / 2 + 1.2, sx * 0.5, 0.85, 0.08, 'izgara', BEYAZ)
    return m


def mustakil_ev(sx, kat, sz, tip, rng):
    """Bahceli kucuk ev: kirma ya da besik kiremit cati, giris sacagi, baca; bazisinin yaninda alcak ek."""
    m = Ag()
    renkler = [rgb(h) for h in ('f4e9d6', 'ffffff', 'f0d3b0', 'e9ddc9', 'dfe6e2', 'f2c9a4', 'e8e2d6')]
    cati = [rgb(h) for h in ('c8694a', 'b95b40', 'd07a56', 'a9563f')][tip % 4]
    r, h = renkler[tip % 7], kat * 3.0
    if tip % 3 == 0 and sx > 9:             # ek yapi
        e = sx * 0.36
        m.kutu(sx / 2 - e / 2, 0, -sz * 0.08, e, 2.9, sz * 0.72, 'konut2', r, doseme=(3.8, 2.9), atla='y+')
        _kirma_cati(m, sx / 2 - e / 2, 2.9, -sz * 0.08, e, sz * 0.72, 1.3, cati)
        ax, w = -e / 2, sx - e
    else:
        ax, w = 0.0, sx
    m.kutu(ax, -1.5, 0, w, h + 1.5, sz, 'konut' if tip % 2 else 'konut2', r, doseme=(3.8, 3.0), atla='y+')
    if tip % 5 < 3:
        _kirma_cati(m, ax, h, 0, w, sz, min(w, sz) * 0.27, cati)
    else:
        m.besik_cati(ax, h, 0, w, sz, min(w, sz) * 0.30, 0.6, cati, 'kiremit', r, 'duz', eksen='x' if w >= sz else 'z')
    m.kutu(ax + w * 0.22, h + 0.3, -sz * 0.2, 0.8, min(w, sz) * 0.32, 0.8, 'tugla', rgb('b9a79a'))
    m.kutu(ax - w * 0.1, 2.5, sz / 2 + 0.7, 2.6, 0.18, 1.5, 'duz', cati)
    return m


def _kirma_cati(m, x, y, z, sx, sz, h, renk, s=0.55):
    """Dort yana egimli cati."""
    a, b = sx / 2 + s, sz / 2 + s
    k = max(a - b, 0.0), max(b - a, 0.0)
    A, B, C, D = (x - a, y, z + b), (x + a, y, z + b), (x + a, y, z - b), (x - a, y, z - b)
    if a >= b:
        P, Q = (x - k[0], y + h, z), (x + k[0], y + h, z)
        m.dortgen(A, B, Q, P, 'kiremit', renk, max(1, round(sx / 6)), 1)
        m.dortgen(C, D, P, Q, 'kiremit', renk, max(1, round(sx / 6)), 1)
        m.ucgen_ekle(B, C, Q, tuple(q * 0.62 for q in renk))
        m.ucgen_ekle(D, A, P, tuple(q * 0.62 for q in renk))
    else:
        P, Q = (x, y + h, z + k[1]), (x, y + h, z - k[1])
        m.dortgen(B, C, Q, P, 'kiremit', renk, max(1, round(sz / 6)), 1)
        m.dortgen(D, A, P, Q, 'kiremit', renk, max(1, round(sz / 6)), 1)
        m.ucgen_ekle(A, B, P, tuple(q * 0.62 for q in renk))
        m.ucgen_ekle(C, D, Q, tuple(q * 0.62 for q in renk))


def koseli_blok(sx, kat, sz, tip, rng):
    """L planli apartman: uzun kol ve daha alcak kisa kol, altta dukkan kati."""
    m = Ag()
    d = sz * 0.6
    m.ekle(konut_blok(sx, kat, d, tip, rng), (0, 0, sz / 2 - d / 2))
    w = sx * 0.42
    m.ekle(konut_blok(w, max(2, kat - 2), sz - d, tip * 3 + 1, rng), ((sx - w) / 2 * (1 if tip % 2 else -1), 0, -sz / 2 + (sz - d) / 2))
    m.kutu(0, 0, sz / 2 + 0.08, sx * 0.94, 2.9, 0.16, 'pencere_tek', rgb('e9e2d4'), doseme=(3.2, 2.9))
    m.kutu(0, 2.9, sz / 2 + 0.7, sx * 0.94, 0.16, 1.5, 'duz', [rgb('c0503c'), rgb('3f6f8f'), rgb('d9a441'), rgb('5f8a5a')][tip % 4])
    return m


def saat_kulesi():
    m = Ag()
    t = rgb('d9c9a8')
    m.pahli_kutu(0, 0, 0, 7.5, 0.9, 7.5, 0.2, 'beton', rgb('c9bca4'))
    m.pahli_kutu(0, 0.9, 0, 5.2, 3.6, 5.2, 0.2, 'tugla', t)
    m.kutu(0, 4.5, 0, 3.9, 9.5, 3.9, 'tugla', t, doseme=(3.0, 3.0))
    m.kutu(0, 14.0, 0, 4.9, 0.5, 4.9, 'duz', rgb('efe6d2'))
    m.kutu(0, 14.5, 0, 4.2, 4.2, 4.2, 'duz', rgb('efe6d2'))
    for a in range(4):
        c, s = math.cos(a * math.pi / 2), math.sin(a * math.pi / 2)
        m.silindir((s * 2.1, 16.6, c * 2.1), (s * 2.25, 16.6, c * 2.25), 1.5, 1.5, 14, renk=rgb('f7f4ea'))
        m.cubuk((s * 2.3, 16.6, c * 2.3), (s * 2.3, 17.8, c * 2.3), 0.16, renk=rgb('2b2f33'))
        m.cubuk((s * 2.3, 16.6, c * 2.3), (s * 2.3 + c * 0.8, 16.9, c * 2.3 - s * 0.8), 0.16, renk=rgb('2b2f33'))
    m.kutu(0, 18.7, 0, 5.0, 0.4, 5.0, 'duz', rgb('efe6d2'))
    _kirma_cati(m, 0, 19.1, 0, 4.2, 4.2, 4.6, rgb('4f7f78'), 0.3)
    m.cubuk((0, 23.6, 0), (0, 25.6, 0), 0.16, renk=rgb('d9b65a'))
    return m


def kale_diregi():
    m = Ag()
    for s in (-1, 1):
        m.cubuk((s * 2.6, 0, 0), (s * 2.6, 2.3, 0), 0.16, renk=BEYAZ)
    m.cubuk((-2.6, 2.3, 0), (2.6, 2.3, 0), 0.16, renk=BEYAZ)
    return m


def idare_binasi():
    """L planli idare + trafik kontrol kulesi (referanstaki gibi)."""
    m = Ag()
    r = rgb('ebe5d8')
    ofis(34, 3, 11, r, 'cam_serit', 3.6, m, 0, 0)
    ofis(11, 3, 26, r, 'cam_serit', 3.6, m, -11.5, 18)
    tx, tz = 14.0, 11.0
    m.silindir((tx, 0, tz), (tx, 21, tz), 3.1, 2.6, 14, 'silo', rgb('efe9dc'), nv=3)
    m.silindir((tx, 21, tz), (tx, 22.2, tz), 2.8, 5.0, 14, renk=rgb('dcd5c6'), ust=False)
    m.silindir((tx, 22.2, tz), (tx, 25.4, tz), 4.6, 5.2, 14, 'kabin_cam', rgb('eef2f4'), ust=False)
    m.silindir((tx, 25.4, tz), (tx, 26.2, tz), 5.7, 5.4, 14, renk=BEYAZ, ust_renk=rgb('c9c3b6'))
    m.silindir((tx, 26.2, tz), (tx, 27.4, tz), 1.5, 1.2, 8, renk=GRI)
    m.cubuk((tx, 27.4, tz), (tx, 34, tz), 0.25, renk=KIRMIZI)
    m.kutu(tx, 28.6, tz, 3.4, 0.5, 0.35, 'duz', BEYAZ)
    return m


def giris_kapisi(serit=4):
    m = Ag()
    W = serit * 5.4 + 3
    m.kutu(0, 5.6, 0, W + 3, 1.3, 9.5, 'duz', rgb('ece6d8'), ust='sac', ust_renk=rgb('d9d3c5'), alt=True)
    m.kutu(0, 5.9, 4.8, W + 3.1, 0.6, 0.1, 'duz', rgb('3f7fae'))
    for i in range(serit + 1):
        x = (i - serit / 2) * 5.4
        m.cubuk((x, 0, 3), (x, 5.6, 3), 0.4, renk=GRI)
        m.cubuk((x, 0, -3), (x, 5.6, -3), 0.4, renk=GRI)
        m.kutu(x, 0, 0, 1.3, 0.25, 9, 'tehlike')
        if 0 < i < serit:
            m.kutu(x, 0.25, 0, 1.3, 2.5, 2.4, 'pencere_tek', rgb('ece6d8'), ust_renk=KOYU)
        if i < serit:
            m.cubuk((x + 0.7, 1.1, 4.2), (x + 4.7, 1.1, 4.2), 0.16, renk=(1, 1, 1), bolge='cizgili')
    return m


def kantar():
    """Kamyon kantari. Uzun eksen z, boy 14 m. Kulube -x yaninda."""
    m = Ag()
    m.kutu(0, 0, 0, 3.7, 0.22, 14.0, 'metal', rgb('8c9298'), ust='izgara', ust_renk=rgb('a9b0b5'))
    for s in (1, -1):
        m.kutu(s * 2.05, 0, 0, 0.35, 0.55, 14.0, 'tehlike', doseme=(2.0, 0.55))
        m.dortgen((-1.85, 0, s * 7 + (1.8 if s > 0 else 0)), (1.85, 0, s * 7 + (1.8 if s > 0 else 0)), (1.85, 0.22, s * 7 - (0 if s > 0 else 0)), (-1.85, 0.22, s * 7), 'beton', GRI) if s > 0 else \
            m.dortgen((1.85, 0, -8.8), (-1.85, 0, -8.8), (-1.85, 0.22, -7), (1.85, 0.22, -7), 'beton', GRI)
    return m


def kantar_kulubesi():
    m = Ag()
    m.kutu(0, 0, 0, 3.4, 0.3, 5.0, 'beton', BETON)
    m.kutu(0, 0.3, 0, 2.9, 2.8, 4.4, 'pencere_tek', rgb('ece6d8'), doseme=(2.9, 2.8), ust_renk=GRI)
    m.kutu(0, 3.1, 0, 3.8, 0.3, 5.4, 'duz', rgb('3f7fae'), ust='duz')
    m.cubuk((0, 0, 3.6), (0, 4.6, 3.6), 0.2, renk=KOYU)
    m.kutu(0, 4.2, 3.6, 2.6, 1.2, 0.35, 'duz', SIYAH)
    return m


def yukleme_sundurmasi(uz=44.0):
    """Silo onu kamyon yukleme sundurmasi. Uzun eksen x; altindan kamyon gecer."""
    m = Ag()
    for x in np.linspace(-uz / 2, uz / 2, max(2, round(uz / 12) + 1)):
        m.cubuk((x, 0, 3.3), (x, 7.6, 3.3), 0.5, renk=MAVI_K, bolge='metal')
        m.cubuk((x, 7.4, 3.3), (x, 7.4, -3.6), 0.45, renk=MAVI_K)
        m.kutu(x, 0, 3.3, 0.9, 1.0, 0.9, 'tehlike')
    for z in (3.3, -3.4):
        m.cubuk((-uz / 2, 7.5, z), (uz / 2, 7.5, z), 0.45, renk=MAVI_K)
    return m


def yukleme_agzi():
    """Kamyon dolum teleskop agzi; y=0 zemin."""
    m = Ag()
    m.silindir((0, 7.4, 0), (0, 5.4, 0), 1.0, 0.75, 10, renk=rgb('d9a93a'), ust=False)
    m.silindir((0, 5.4, 0), (0, 4.3, 0), 0.6, 0.6, 10, renk=KOYU, ust=False)
    m.kutu(0, 7.3, 0, 2.6, 1.4, 2.6, 'metal', rgb('d9a93a'))
    return m


def deniz_feneri(kirmizi_serit=False):
    m = Ag()
    m.silindir((0, 0, 0), (0, 2.4, 0), 6.0, 5.4, 14, 'beton', BETON, ust_bolge='beton', ust_renk=BETON)
    n = 6
    for i in range(n):
        r0, r1 = 3.0 - 1.1 * i / n, 3.0 - 1.1 * (i + 1) / n
        y0, y1 = 2.4 + i * 3.4, 2.4 + (i + 1) * 3.4
        c = KIRMIZI if kirmizi_serit and i % 2 == 0 else rgb('f4f1e8')
        m.silindir((0, y0, 0), (0, y1, 0), r0, r1, 14, 'silo', c, ust=False)
    y = 2.4 + n * 3.4
    m.silindir((0, y, 0), (0, y + 0.7, 0), 2.9, 2.9, 14, renk=rgb('d8d3c6'))
    m.silindir((0, y + 0.7, 0), (0, y + 3.0, 0), 1.35, 1.35, 10, 'far', (1.0, 0.86, 0.55), ust=False)
    m.silindir((0, y + 3.0, 0), (0, y + 4.8, 0), 1.9, 0.15, 10, renk=KIRMIZI if kirmizi_serit else rgb('5a6b74'))
    for i in range(10):
        a, b = 2 * math.pi * i / 10, 2 * math.pi * (i + 1) / 10
        m.cubuk((2.7 * math.cos(a), y + 1.7, 2.7 * math.sin(a)), (2.7 * math.cos(b), y + 1.7, 2.7 * math.sin(b)), 0.1, renk=KOYU, uc=False)
        m.cubuk((2.7 * math.cos(a), y + 0.7, 2.7 * math.sin(a)), (2.7 * math.cos(a), y + 1.7, 2.7 * math.sin(a)), 0.1, renk=KOYU, uc=False)
    m.kutu(3.6, 2.4, 2.0, 3.6, 2.6, 3.0, 'pencere_tek', rgb('f4f1e8'), ust_renk=rgb('b7694b'))
    return m


def kaya(rng, r):
    """Tek kaya: bozulmus sekizyuzlu benzeri."""
    m = Ag()
    n = 6
    h = r * (0.7 + rng.random() * 0.5)
    ta = [(math.cos(2 * math.pi * i / n + rng.random() * 0.5) * r * (0.8 + rng.random() * 0.4), -h * 0.4,
           math.sin(2 * math.pi * i / n + rng.random() * 0.4) * r * (0.8 + rng.random() * 0.4)) for i in range(n)]
    ust = [(p[0] * (0.45 + rng.random() * 0.25), h * (0.75 + rng.random() * 0.35), p[2] * (0.45 + rng.random() * 0.25)) for p in ta]
    t = 0.8 + rng.random() * 0.35
    c = tuple(min(1, q * t) for q in rgb('a89f8f'))
    for i in range(n):
        j = (i + 1) % n
        m.dortgen(ta[j], ta[i], ust[i], ust[j], 'kaya', c)
    o = np.mean(ust, axis=0) + v3(0, 0.1 * r, 0)
    for i in range(n):
        j = (i + 1) % n
        m.ucgen_ekle(o, ust[j], ust[i], tuple(min(1, q * 1.1) for q in c), 'kaya')
    return m


def agac(rng, tip=0):
    m = Ag()
    if tip == 2:            # servi / cam
        h = 7 + rng.random() * 4
        m.cubuk((0, 0, 0), (0, h * 0.25, 0), 0.4, renk=rgb('6b4d36'), uc=False)
        for i in range(3):
            y = h * (0.15 + 0.26 * i)
            r = 2.2 * (1 - i * 0.24)
            g = 0.86 + 0.14 * i
            m.silindir((0, y, 0), (0, y + h * 0.42, 0), r, 0.05, 7, 'yaprak', tuple(q * g for q in rgb('5b7f4a')), ust=False)
        return m
    h = 3.0 + rng.random() * 1.6
    m.cubuk((0, 0, 0), (0, h, 0), 0.42, renk=rgb('77573d'), uc=False)
    c = [rgb('93ad5c'), rgb('7f9f55')][tip % 2]
    for i in range(3):
        r = 1.7 + rng.random() * 1.0
        a = rng.random() * 6.28
        d = 0 if i == 0 else 1.3
        cx, cy, cz = math.cos(a) * d, h + 0.7 + (1.3 if i == 0 else rng.random() * 0.8), math.sin(a) * d
        t = 0.86 + rng.random() * 0.26
        _top(m, cx, cy, cz, r, tuple(min(1, q * t) for q in c), rng)
    return m


def _top(m, x, y, z, r, renk, rng, n=6, k=3):
    """Yaprak topu: ortak koseli, yumusak normalli; renk alttan uste acilir."""
    o = v3(x, y, z)
    u0, v0, u1, v1 = BOLGE['yaprak']
    P, N, U, C, F = [], [], [], [], []
    for j in range(k + 1):
        f = math.pi * j / k
        g = 0.62 + 0.46 * (j / k)
        for i in range(n + 1):
            if i == n:
                p = P[-n]
            else:
                a, e = 2 * math.pi * (i + 0.5 * (j % 2)) / n, (0.9 + 0.2 * rng.random()) if 0 < j < k else 1.0
                p = o + v3(r * math.sin(f) * math.cos(a) * e, -r * 0.85 * math.cos(f), r * math.sin(f) * math.sin(a) * e)
            P.append(p)
            N.append(norm(p - o))
            U.append((u0 + (u1 - u0) * i / n, v1 + (v0 - v1) * j / k))
            C.append([min(1.0, q * g) for q in renk] + [1.0])
    w = n + 1
    for j in range(k):
        for i in range(n):
            a, b, c, d = j * w + i + 1, j * w + i, (j + 1) * w + i, (j + 1) * w + i + 1
            if j > 0:
                F.append((a, b, c))
            if j < k - 1:
                F.append((a, c, d))
    m._ekle(P, N, U, C, F)


def lamba(yuk=9.0, cift=False):
    m = Ag()
    m.cubuk((0, 0, 0), (0, yuk, 0), 0.24, renk=rgb('9aa0a4'), uc=False)
    for s in ((1, -1) if cift else (1,)):
        m.cubuk((0, yuk - 0.1, 0), (s * 1.9, yuk + 0.25, 0), 0.15, renk=rgb('9aa0a4'), uc=False)
        m.kutu(s * 2.0, yuk + 0.12, 0, 1.1, 0.16, 0.5, 'duz', rgb('9aa0a4'))
        m.dortgen((s * 2 - .5, yuk + .1, -.22), (s * 2 + .5, yuk + .1, -.22), (s * 2 + .5, yuk + .1, .22), (s * 2 - .5, yuk + .1, .22), 'far', (1, 0.88, 0.62))
    return m


def projektor(yuk=24.0):
    m = Ag()
    m.kutu(0, 0, 0, 1.6, 0.8, 1.6, 'beton', BETON)
    m.silindir((0, 0.8, 0), (0, yuk, 0), 0.4, 0.22, 8, renk=rgb('a5abb0'))
    m.silindir((0, yuk - 0.4, 0), (0, yuk, 0), 1.3, 1.3, 8, renk=rgb('8a9095'), alt=True)
    for i in range(6):
        a = i * math.pi / 3
        m.kutu(1.4 * math.cos(a), yuk - 1.0, 1.4 * math.sin(a), 0.6, 0.6, 0.6, 'far', (1, 0.92, 0.72))
    return m


def usturmaca(m, x, z, yon='x'):
    if yon == 'x':
        m.kutu(x + 0.35, -2.2, z, 0.7, 1.9, 1.7, 'lastik')
    else:
        m.kutu(x, -2.2, z - 0.35, 1.7, 1.9, 0.7, 'lastik')


def baba(m, x, z):
    m.silindir((x, 0, z), (x, 0.55, z), 0.32, 0.28, 8, renk=KOYU)
    m.silindir((x, 0.55, z), (x, 0.8, z), 0.5, 0.42, 8, renk=SARI)


def isci(yelek=rgb('f2701d'), baret=rgb('f5c518')):
    """Isci govdesi ve tek bacak (oyunda iki kez kullanilir)."""
    g, b = Ag(), Ag()
    g.pahli_kutu(0, 0.86, 0, 0.52, 0.66, 0.32, 0.07, 'duz', yelek)
    g.kutu(0, 1.05, 0, 0.54, 0.09, 0.34, 'duz', rgb('f4f3c0'))
    for s in (1, -1):
        g.cubuk((s * 0.33, 1.45, 0), (s * 0.37, 0.88, 0.08), 0.15, renk=yelek)
        g.kutu(s * 0.37, 0.76, 0.09, 0.13, 0.14, 0.13, 'duz', rgb('d9a784'))
    g.kutu(0, 1.54, 0, 0.27, 0.26, 0.27, 'duz', rgb('d9a784'))
    g.silindir((0, 1.74, 0), (0, 1.95, 0), 0.22, 0.12, 8, renk=baret)
    g.kutu(0, 1.73, 0.08, 0.36, 0.04, 0.46, 'duz', baret)
    b.kutu(0, -0.86, 0, 0.2, 0.86, 0.22, 'duz', rgb('33415a'))
    b.kutu(0, -0.86, 0.06, 0.22, 0.14, 0.34, 'duz', rgb('2a2522'))
    return g, b


def yelkenli():
    m = Ag()
    tekne(m, 9.5, 2.9, 1.0, BEYAZ, rgb('2f5d86'), guverte_renk=rgb('c49a66'), bas=0.55, taban=-0.7, parampet=0)
    m.cubuk((0, 1, 0.8), (0, 12, 0.8), 0.13, renk=rgb('d8d8d8'))
    for s in (0.02, -0.02):
        a, b, c = (s, 2.0, 0.6), (s, 11.6, 0.7), (s, 2.0, -3.6)
        m.ucgen_ekle(a, b, c, rgb('fbf8ef')) if s < 0 else m.ucgen_ekle(a, c, b, rgb('fbf8ef'))
        a, b, c = (s, 1.4, 4.2), (s, 10.4, 1.0), (s, 1.8, 1.1)
        m.ucgen_ekle(a, b, c, rgb('f6f1e4')) if s < 0 else m.ucgen_ekle(a, c, b, rgb('f6f1e4'))
    return m


# ================================================================== KONTEYNER TERMINALI (oyun parcalari)
def sts_kademe(k):
    """Rihtim konteyner vinci. +x deniz, orijin rihtim kenari hizasi; araba ve yayici ayri. 0 eski, 1 yenilenmis, 2 dev."""
    renk = (rgb('5f7f8c'), rgb('2f74b8'), rgb('e8622a'))[k]
    ikinci = (rgb('b08a4a'), SARI, BEYAZ)[k]
    m = rihtim_vinci(-4, -22, 16.0, 31.0, (28.0, 30.0, 34.0)[k], (-30.0, -32.0, -36.0)[k], (46.0, 50.0, 56.0)[k], renk,
                     ev=(rgb('b9ad98'), BEYAZ, BEYAZ)[k], olc=(0.95, 1.1, 1.28)[k], ikinci=ikinci)
    if k >= 1:
        for s in (1, -1):
            for x in (-4, -22):
                m.kutu(x, 4.2, s * 7.8, 1.9, 1.5, 1.9, 'duz', ikinci)
            for x in (-12, 6, 20):
                m.kutu(x, 29.2, s * 3.9, 1.3, 0.5, 0.9, 'far', (1, 0.97, 0.85), alt=True)
    if k == 2:
        for s in (1, -1):
            m.kafes((-32, 33.6, s * 2.6), (30, 33.6, s * 2.6), 1.1, 1.5, 15, renk, 0.26, 0.15)
            m.cubuk((-22, 9.0, s * 7.6), (-4, 9.0, s * 7.6), 0.95, 1.2, ikinci, 'metal')
        m.cubuk((-5.5, 55.6, 0), (-5.5, 61.0, 0), 0.24, renk=KIRMIZI)
        m.kutu(-4, 27.6, 0, 1.9, 1.7, 12.4, 'duz', ikinci, alt=True)
    return m


def yayici(renk=SARI):
    """Konteyner yayicisi: y=0 kutunun ustu, uzun kenar x."""
    m = Ag()
    m.kutu(0, 0.22, 0, 11.6, 0.42, 1.0, 'duz', renk, alt=True)
    for s in (1, -1):
        m.kutu(s * 5.85, 0.16, 0, 0.5, 0.5, 2.6, 'duz', renk, alt=True)
        for z in (1, -1):
            m.kutu(s * 5.85, -0.12, z * 1.18, 0.42, 0.3, 0.3, 'duz', KOYU, alt=True)
    m.kutu(0, 0.62, 0, 3.4, 0.7, 1.9, 'metal', KOYU)
    return m


def tek_kutu(soguk=False, marka=-1):
    """Coklu cizimde renklendirilen beyaz konteyner; orijin alt yuzun ortasi, uzun kenar x."""
    m = Ag()
    konteyner(m, 0, 0, 0, 'x', rgb(atlas.MARKA[marka][0]) if marka >= 0 else (1, 1, 1), soguk=soguk, tip=marka + 3 if marka >= 0 else 0)
    if soguk:
        # sogutma unitesi ve mavi kusak
        m.kutu(6.12, 0.25, 0, 0.14, 2.3, 2.3, 'izgara', rgb('9fb0ba'))
        m.silindir((6.18, 1.85, 0), (6.26, 1.85, 0), 0.62, 0.62, 10, renk=KOYU)
        for s in (1, -1):
            m.kutu(0, 0.55, s * 1.36, 11.8, 0.42, 0.05, 'duz', rgb('3f9fd0'))
    return m


def sasi_konteyner(renk=KOYU):
    """Bos konteyner sasisi; ceki pimi orijinde."""
    m = Ag()
    m.kutu(0, 0.95, -4.9, 1.0, 0.33, 12.2, 'duz', renk)
    for z in (0.7, -3.0, -6.8, -10.6):
        m.kutu(0, 1.02, z, 2.4, 0.26, 0.34, 'duz', renk)
    tekerler(m, 1.25, (-10.0, -8.8, -7.6))
    return m


def terminal_cekici(k):
    """Saha cekicisi: tek kisilik yuksek kabin. on +z, orijin 5. teker."""
    renk = (rgb('c8b23c'), SARI, BEYAZ)[k]
    ek = (KOYU, rgb('2f74b8'), rgb('e8622a'))[k]
    m = Ag()
    m.kutu(0, 0.55, 1.0, 1.1, 0.5, 5.0, 'duz', KOYU)
    m.pahli_kutu(0, 0.7, 3.1, 2.4, 1.0, 2.0, 0.15, 'duz', renk)
    m.kutu(-0.45, 1.7, 2.8, 1.4, 1.6, 1.7, 'kabin_cam', renk, ust_renk=ek)
    m.kutu(-0.45, 3.3, 2.8, 1.55, 0.18, 1.85, 'duz', ek)
    m.kutu(0.72, 1.7, 3.0, 0.8, 0.5, 1.7, 'izgara', ek)
    m.silindir((0.95, 1.7, 1.9), (0.95, 3.5, 1.9), 0.12, 0.12, 6, renk=rgb('c4c6c8'))
    m.kutu(-0.45, 3.5, 2.8, 0.3, 0.26, 0.3, 'far', (1, 0.7, 0.2))
    m.kutu(0, 0.45, 4.12, 2.4, 0.45, 0.16, 'duz', ek)
    for s in (1, -1):
        m.kutu(s * 0.9, 0.95, 4.12, 0.36, 0.24, 0.1, 'far', (1, 0.96, 0.8))
    tekerler(m, 1.2, (3.0, 0.4, -0.6), 0.55)
    return m


IST_PIVOT = (3.5, -2.9)      # bom mafsali: yukseklik, geri


def istif_govde(k):
    """Reach stacker govdesi; bom ayri. on +z."""
    renk = (rgb('b8792e'), TURUNCU, rgb('d8332a'))[k]
    ek = (KOYU, KOYU, BEYAZ)[k]
    m = Ag()
    m.pahli_kutu(0, 0.95, -0.5, 2.2, 1.0, 6.6, 0.2, 'duz', renk)
    m.pahli_kutu(0, 0.8, -4.0, 3.3, 1.9, 1.9, 0.3, 'duz', renk)
    m.kutu(0, 2.68, -4.0, 2.9, 0.14, 1.5, 'izgara', KOYU)
    for s in (1, -1):
        m.kutu(s * 1.25, 1.55, -0.6, 0.7, 0.9, 3.4, 'duz', renk)
        m.kutu(s * 0.95, 1.9, IST_PIVOT[1], 0.35, 1.9, 1.0, 'duz', ek)
        m.kutu(s * 1.5, 1.5, 2.0, 0.9, 0.16, 1.9, 'duz', ek)
        m.kutu(s * 0.8, 1.35, 2.85, 0.4, 0.3, 0.14, 'far', (1, 0.96, 0.8))
    m.kutu(-1.15, 2.45, -0.5, 1.25, 1.7, 1.7, 'kabin_cam', BEYAZ, ust_renk=ek)
    m.kutu(-1.15, 4.15, -0.5, 1.35, 0.14, 1.8, 'duz', ek)
    m.kutu(-1.15, 4.3, -0.5, 0.3, 0.26, 0.3, 'far', (1, 0.7, 0.2))
    m.kutu(0, 1.7, -4.98, 3.0, 0.5, 0.06, 'tehlike')
    tekerler(m, 2.0, (2.0,), 0.92, 0.95)
    tekerler(m, 1.65, (-3.4,), 0.78, 0.55)
    return m


def istif_bom(k, ic):
    """Bom kademeleri: +z boyunca uzanir, mafsal orijinde. ic: teleskop."""
    renk = (rgb('b8792e'), TURUNCU, rgb('d8332a'))[k]
    m = Ag()
    if ic:
        m.kutu(0, -0.33, -5.5, 0.62, 0.66, 11.0, 'metal', rgb('d8dde0'), alt=True)
        m.kutu(0, -0.5, -0.35, 0.95, 1.0, 0.7, 'duz', KOYU, alt=True)
    else:
        m.kutu(0, -0.48, 4.3, 0.95, 0.96, 9.4, 'metal', renk, alt=True)
        m.kutu(0, -0.56, 8.7, 1.1, 1.12, 0.5, 'duz', KOYU, alt=True)
    return m


def fis_raf():
    """Sogutmali konteyner fis rafi: iki bolmenin arasindaki servis iskelesi (z boyunca)."""
    m = Ag()
    for z in (-4.6, 0, 4.6):
        for y0, y1 in ((0, 9.4),):
            m.cubuk((0, y0, z), (0, y1, z), 0.26, renk=rgb('e2e6e8'))
    for y in (2.9, 5.7, 8.5):
        m.kutu(0, y, 0, 1.0, 0.12, 9.6, 'izgara', rgb('b9c3c9'), alt=True)
        m.korkuluk([(0.46, y + 0.1, -4.7), (0.46, y + 0.1, 4.7)], 0.9, rgb('3f9fd0'), 3.0, 0.08)
        for z in (-3.0, -0.2, 2.6):
            m.kutu(-0.2, y - 1.6, z, 0.3, 0.6, 0.5, 'duz', rgb('3f9fd0'), alt=True)
    m.kutu(0, 0, -5.2, 1.0, 1.9, 0.9, 'panel', rgb('dfe4e6'))
    return m


def kapi_kopru(en=4.4, yuk=6.2):
    """Kamera okumali kapi kemeri; yol z boyunca gecer."""
    m = Ag()
    for s in (1, -1):
        m.kutu(s * en, 0, 0, 0.7, yuk, 0.7, 'metal', rgb('dfe4e6'))
        m.kutu(s * en, 0, 0, 1.2, 0.8, 1.2, 'tehlike')
    m.kutu(0, yuk, 0, en * 2 + 1.4, 1.1, 1.0, 'duz', rgb('2f74b8'), alt=True)
    for x in (-1.6, 1.6):
        m.kutu(x, yuk - 0.4, 0.4, 0.5, 0.4, 0.6, 'duz', KOYU, alt=True)
    m.kutu(en + 2.2, 0, 0.4, 2.2, 2.7, 2.8, 'kabin_cam', BEYAZ, ust_renk=rgb('2f74b8'))
    return m


def feeder(renk, alt, baca, tohum, marka=0):
    """Besleme konteyner gemisi. Ust kat bos: indirilecek kutular oyunda cizilir (harita.json konteyner.gemi_z)."""
    rng = np.random.default_rng(tohum)
    m = Ag()
    L, B, D = 122.0, 20.6, 5.0
    tekne(m, L, B, D, renk, alt, guverte_renk=rgb('6d8b74'), bas=0.2, parampet=1.3)
    ust_yapi(m, -L / 2 + 13, B, D, kat=5, uz=9.5, baca=baca, tabaka=2.9)
    bas_donanim(m, L, B, D)
    for i, z in enumerate((-32, -19, -6, 7, 20, 33)):
        dar = 5 if i == 5 else 7
        m.kutu(0, D, z, 7 * 2.88 if dar == 7 else 5 * 2.88, 0.6, 12.5, 'metal', PAS)
        for r in range(dar):
            t = 0.88 + rng.random() * 0.2
            k = KONT_RENK[rng.integers(14)]
            atla = ('x+ ' if r < dar - 1 else '') + ('x- ' if r else '')
            # kutularin cogu geminin kendi hattinindir
            z0 = rng.random()
            tip = 3 + marka if z0 < 0.6 else 3 + int(rng.integers(8)) if z0 < 0.8 else 0
            if tip > 2:
                k = tuple(int(atlas.MARKA[tip - 3][0][i:i + 2], 16) / 255 for i in (0, 2, 4))
            konteyner(m, (r - (dar - 1) / 2) * 2.88, D + 0.6, z, 'z', tuple(min(1, q * t) for q in k), atla=atla, tip=tip)
        for s in (1, -1):
            if dar == 7:
                m.kutu(s * (B / 2 - 0.12), D, z + 6.55, 0.3, 6.6, 0.4, 'duz', MAVI_K)
        m.kutu(0, D, z + 6.5, 7 * 2.88 if dar == 7 else 15, 3.6, 0.28, 'izgara', rgb('b9c3c9'), alt=True)
    m.silindir((0, -1.7, L / 2 - 8), (0, -1.7, L / 2 - 0.8), 1.8, 0.9, 10, renk=alt)
    return m


# ------------------------------------------------------------------ indirilen limanlarin yapilari
def palmiye(rng):
    m = Ag()
    h = 6.5 + rng.random() * 4
    a = rng.random() * 6.28
    e = 0.6 + rng.random() * 1.3
    p = [v3(math.cos(a) * e * t * t, h * t, math.sin(a) * e * t * t) for t in (0, 0.5, 1)]
    for i in range(2):
        m.silindir(p[i], p[i + 1], 0.34 - 0.08 * i, 0.26 - 0.08 * i, 5, 'ahsap', rgb('a98a63'), ust=False)
    t = p[2]
    for i in range(7):
        b = a + 6.283 * i / 7 + rng.random() * 0.4
        d, y = v3(math.cos(b), 0, math.sin(b)), v3(-math.sin(b), 0, math.cos(b)) * 0.75
        u = 3.0 + rng.random() * 0.9
        c = tuple(q * (0.85 + 0.25 * rng.random()) for q in rgb('6fa14a'))
        k0, k1, k2 = t, t + d * u * 0.55 + v3(0, 0.75, 0), t + d * u + v3(0, -0.9, 0)
        for s0, s1, g0, g1 in ((k0, k1, 0.35, 1.0), (k1, k2, 1.0, 0.15)):
            q = (s0 - y * g0, s0 + y * g0, s1 + y * g1, s1 - y * g1)
            m.dortgen(*q, 'yaprak', c)
            m.dortgen(*q[::-1], 'yaprak', tuple(w * 0.72 for w in c))
    return m


def karli_cam(rng, kar=True):
    m = Ag()
    h = 7 + rng.random() * 5
    m.cubuk((0, 0, 0), (0, h * 0.25, 0), 0.4, renk=rgb('5b4636'), uc=False)
    for i in range(3):
        y, r = h * (0.14 + 0.26 * i), 2.3 * (1 - i * 0.24)
        beyaz = kar and i == 2
        m.silindir((0, y, 0), (0, y + h * 0.42, 0), r, 0.05, 6, 'duz' if beyaz else 'yaprak', rgb('dbe4e9') if beyaz else tuple(q * (0.82 + 0.13 * i) for q in rgb('4b6e55')), ust=False)
    return m


def gokdelen(sx, kat, sz, tip, rng):
    """Cam ve beton kule: asagida genis kaide, yukarida daralan govde."""
    m = Ag()
    r, b = [(rgb('f4f1ea'), 'cam_serit'), (rgb('cfe3ea'), 'cam_serit'), (rgb('ffffff'), 'ofis'), (rgb('f7dcc0'), 'konut'), (rgb('dfeceb'), 'ofis')][tip % 5]
    m.kutu(0, 0, 0, sx + 3, 6.4, sz + 3, 'pencere_tek', rgb('e9e2d4'), doseme=(3.2, 3.2), ust='bitum', ust_renk=rgb('c9c2b4'))
    h = 6.4
    k1 = int(kat * (0.62 if tip % 2 else 1.0))
    m.kutu(0, h, 0, sx, k1 * 3.3, sz, b, r, doseme=(4.8, 3.3), ust='bitum', ust_renk=rgb('c4beb2'))
    h += k1 * 3.3
    ust = (sx, sz)
    if tip % 2:
        ust = (sx * 0.68, sz * 0.72)
        m.kutu(0, h, 0, ust[0], (kat - k1) * 3.3, ust[1], b, r, doseme=(4.8, 3.3), ust='bitum', ust_renk=rgb('c4beb2'))
        h += (kat - k1) * 3.3
    m.kutu(0, h, 0, ust[0] * 0.5, 2.6, ust[1] * 0.5, 'izgara', rgb('d5d5d0'), ust_renk=rgb('dededa'))
    if tip % 3 == 0:
        m.cubuk((0, h + 2.6, 0), (0, h + 12, 0), 0.35, renk=BEYAZ)
        m.kutu(0, h + 11.6, 0, 0.8, 0.8, 0.8, 'duz', KIRMIZI)
    elif tip % 3 == 1:
        m.kutu(ust[0] * 0.28, h, ust[1] * 0.3, ust[0] * 0.34, 0.4, ust[1] * 0.26, 'duz', rgb('46b8c8'))
    return m


AHSAP = [rgb(h) for h in ('b8392f', 'd99a2b', 'f1eee4', '37607f', 'a63a2c', '5c7f5a', 'e3c06a', 'c8623a')]


def ahsap_ev(sx, kat, sz, tip, rng, kar=True):
    """Dik catili boyali ahsap ev; catilarin yarisi karlidir."""
    m = Ag()
    r = AHSAP[tip % len(AHSAP)]
    h = kat * 3.0
    m.kutu(0, 0, 0, sx, h, sz, 'konut', r, doseme=(3.6, 3.0), atla='y+')
    karli = kar and tip % 3 != 0
    m.besik_cati(0, h, 0, sx, sz, min(sx, sz) * 0.55, 0.5, rgb('dbe4e9') if karli else rgb('565b61'), 'duz' if karli else 'kiremit', r, 'duz', eksen='x' if sx >= sz else 'z')
    m.kutu(sx * 0.22, h + min(sx, sz) * 0.2, sz * 0.1, 0.9, min(sx, sz) * 0.5, 0.9, 'tugla', rgb('b9a79a'))
    return m


def yamac_evi(tip, rng):
    """Tropik yamac evi: duz damli renkli kutular."""
    m = Ag()
    c = [rgb(h) for h in ('f2b48a', 'f6e3b8', '8fd0c6', 'f7f3ea', 'e58b73', 'a9c7e8', 'f3cf6a')]
    w, d, k = 7 + rng.random() * 4, 7 + rng.random() * 3, 1 + int(rng.integers(3))
    m.kutu(0, -5, 0, w, 5 + k * 3.0, d, 'konut', c[tip % 7], doseme=(3.6, 3.0), ust='bitum', ust_renk=rgb('d9cdbd'))
    m.kutu(w * 0.2, k * 3.0, 0, w * 0.45, 2.6, d * 0.6, 'konut2', c[(tip + 3) % 7], doseme=(3.6, 3.0), ust_renk=rgb('c8694a'))
    return m


# -- derin su rihtimi ---------------------------------------------------------------
DEV_L, DEV_B, DEV_D = 165.0, 27.0, 9.5
DEV_AMBAR = (48.75, 35.25, 21.75, 8.25, -5.25, -18.75)      # harita.json derin.ambar_z +- 6.75
DEV_YG, DEV_YU = 7.6, 4.7


def dev_gemi(renk, guverte, baca, serit):
    """Alti acik ambarli dev dokme gemisi; vinci yoktur, yuku rihtim vincleri bosaltir."""
    m = Ag()
    D = DEV_D
    dl = [(z - DEV_YU, z + DEV_YU, DEV_YG) for z in DEV_AMBAR]
    tekne(m, DEV_L, DEV_B, D, renk, rgb('8f3a2c'), delikler=dl, guverte_renk=guverte, bas=0.17, burun=0.04)
    r = tuple(k * 0.9 for k in guverte)
    ic = rgb('7a5446')
    for z in DEV_AMBAR:
        w, u, h = DEV_YG, DEV_YU, 1.7
        for s in (1, -1):
            m.kutu(s * (w + 0.25), D, z, 0.5, h, 2 * u + 1.0, 'metal', r)
            m.kutu(0, D, z + s * (u + 0.25), 2 * w, h, 0.5, 'metal', r)
            for q in np.linspace(-u + 0.8, u - 0.8, 4):
                m.kutu(s * (w + 0.75), D, z + q, 0.5, h - 0.2, 0.3, 'duz', r)
            # yana kayan kapaklarin raylari
            for q in (-u * 0.7, u * 0.7):
                m.kutu(s * (w + 3.0), D, z + q, 5.0, h - 0.15, 0.35, 'duz', r)
        yb, yt = 2.9, D + h
        m.dortgen((-w, yb, z - u), (w, yb, z - u), (w, yt, z - u), (-w, yt, z - u), 'vagon', ic, 4, 2)
        m.dortgen((w, yb, z + u), (-w, yb, z + u), (-w, yt, z + u), (w, yt, z + u), 'vagon', ic, 4, 2)
        m.dortgen((-w, yb, z + u), (-w, yb, z - u), (-w, yt, z - u), (-w, yt, z + u), 'vagon', ic, 3, 2)
        m.dortgen((w, yb, z - u), (w, yb, z + u), (w, yt, z + u), (w, yt, z - u), 'vagon', ic, 3, 2)
        m.dortgen((-w, yb, z + u), (w, yb, z + u), (w, yb, z - u), (-w, yb, z - u), 'guverte', ic, 3, 2)
    # yedinci ambar kapali
    m.kutu(0, D, -32.25, 2 * DEV_YG + 1, 1.7, 2 * DEV_YU + 1, 'metal', r)
    m.pahli_kutu(0, D + 1.7, -32.25, 2 * DEV_YG + 1.4, 0.8, 2 * DEV_YU + 1.2, 0.2, 'metal', guverte, 'ambar_kapak')
    ust_yapi(m, -58.0, DEV_B * 0.86, D, kat=5, uz=13.0, baca=baca, tabaka=3.0, kopru=1.16)
    bas_donanim(m, DEV_L, DEV_B * 0.8, D)
    for s in (1, -1):
        m.korkuluk([(s * 13.0, D, -46), (s * 13.0, D, 50)], 1.1, rgb('d9d4c6'), 5.0, 0.1)
        for z in (-46, 1.5, 42):
            m.kutu(s * 11.2, D, z, 1.4, 1.1, 1.6, 'metal', GRI)
    # bordada marka seridi
    for s in (1, -1):
        m.kutu(s * (DEV_B / 2 - 0.02), D * 0.62, 0, 0.16, 1.1, 78, 'duz', serit)
    m.silindir((0, -1.4, DEV_L / 2 - 9), (0, -1.4, DEV_L / 2 - 1.5), 2.4, 1.0, 8, renk=rgb('8f3a2c'))
    return m


def dev_kapak(renk):
    """Yana kayan yarim kapak: +x yanina acilir; orijin ambar ortasi, mezarna ustu."""
    m = Ag()
    w, u = DEV_YG, DEV_YU
    m.pahli_kutu(w / 2 + 0.2, 0, 0, w + 0.35, 0.8, 2 * u + 1.0, 0.18, 'metal', renk, 'ambar_kapak')
    return m


def dev_vinc(k):
    """Derin su rihtiminin kopru vinci; yerel +x deniz, ray araligi 20."""
    renk = (rgb('c8482e'), rgb('e0a020'), rgb('f1efe8'))[k]
    ikinci = (rgb('f1efe8'), rgb('23415f'), rgb('1f7fb8'))[k]
    olc = (1.0, 1.12, 1.26)[k]
    m = rihtim_vinci(-4, -24, 11.0, 31.0, 31.0, (-34.0, -36.0, -38.0)[k], (48.0, 51.0, 56.0)[k], renk, bunker=False, ev=ikinci, olc=olc, ikinci=SARI if k != 1 else ikinci)
    # bosaltma hunisi ve altindaki banda inen agiz
    cx = -14.5
    for (sx, sz) in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        def kose(w, y, t):
            return (cx + sx * w + sz * t * w, y, sz * w - sx * t * w)
        for a0, a1, y0, y1 in ((1.2, 5.0, 5.4, 13.0), (5.0, 5.3, 13.0, 15.6)):
            m.dortgen(kose(a0, y0, -1), kose(a0, y0, 1), kose(a1, y1, 1), kose(a1, y1, -1), 'metal', ikinci)
            m.dortgen(kose(a0 - 0.12, y0, 1), kose(a0 - 0.12, y0, -1), kose(a1 - 0.12, y1, -1), kose(a1 - 0.12, y1, 1), 'metal', rgb('8a7a55'))
        m.cubuk(kose(5.3, 15.6, -1), kose(5.3, 15.6, 1), 0.45, renk=SARI)
    for s in (1, -1):
        m.cubuk((-4, 12.8, s * 5.2), (-24, 12.8, s * 5.2), 0.8, renk=renk)
    m.silindir((cx, 4.0, 0), (cx, 5.6, 0), 1.1, 1.1, 8, renk=GRI)
    for s in (1, -1):
        for x in ((-12, 6, 20) if k else (6,)):
            m.kutu(x, 29.0, s * 3.7, 1.4, 0.5, 1.0, 'far', (1, 0.97, 0.85), alt=True)
        if k == 2:
            m.kafes((-34, 33.8, s * 2.6), (28, 33.8, s * 2.6), 1.1, 1.6, 14, renk, 0.26, 0.15)
    return m


def dev_istif():
    """Yigma makinesi: raylar uzerinde yurur, kolu +x yonunde yiginlarin ustune uzanir."""
    m = Ag()
    r, y = rgb('2f74b8'), SARI
    for s in (1, -1):
        for z in (-3.4, 3.4):
            m.kutu(s * 2.9, 0.3, z, 1.2, 1.1, 2.4, 'duz', KOYU)
        m.kutu(s * 2.9, 1.3, 0, 1.2, 1.0, 9.0, 'metal', r)
        for z in (-3.6, 3.6):
            m.cubuk((s * 2.9, 2.2, z), (s * 1.6, 9.0, z * 0.5), 0.7, renk=r, bolge='metal')
    m.kutu(0, 9.0, 0, 4.6, 1.2, 5.2, 'metal', r)
    m.kutu(-2.6, 10.2, 0, 7.0, 2.2, 3.6, 'panel', BEYAZ, ust_renk=r)
    m.kutu(1.2, 10.2, 3.0, 2.2, 2.3, 2.0, 'kabin_cam', BEYAZ)
    m.kutu(-7.5, 10.4, 0, 3.4, 2.6, 4.4, 'duz', GRI)
    m.kafes((-6, 10.9, 0), (31.5, 13.6, 0), 2.2, 1.7, 13, r, 0.26, 0.15)
    m.dortgen((31.5, 14.6, 0.8), (31.5, 14.6, -0.8), (-1.0, 12.3, -0.8), (-1.0, 12.3, 0.8), 'duz', rgb('2a2a2c'))
    m.cubuk((0, 10.2, 0), (0, 19.0, 0), 0.7, renk=y, bolge='metal')
    for h in (29.0, 15.0, -6.5):
        m.cubuk((0, 18.8, 0), (h, 13.8 if h > 0 else 12.6, 0), 0.2, renk=y, uc=False)
    m.kutu(31.7, 12.4, 0, 1.4, 1.9, 1.8, 'metal', y, alt=True)
    return m


def otobus(renk):
    """Yolcu servisi; orijin ortada, on +z."""
    m = Ag()
    m.pahli_kutu(0, 0.35, 0, 2.5, 1.15, 10.6, 0.16, 'duz', renk)
    m.pahli_kutu(0, 1.5, 0, 2.46, 1.35, 10.4, 0.2, 'kabin_cam', (0.8, 0.85, 0.9), 'duz', BEYAZ)
    m.kutu(0, 2.85, -1.0, 1.5, 0.28, 4.0, 'izgara', rgb('d8d8d2'))
    for s in (1, -1):
        m.kutu(s * 0.85, 0.6, 5.28, 0.45, 0.24, 0.08, 'far', (1, 0.96, 0.8))
        m.kutu(s * 0.85, 0.7, -5.28, 0.4, 0.24, 0.08, 'far', (1, 0.2, 0.15))
    tekerler(m, 1.22, (3.4, -3.2), 0.48, 0.3)
    return m


YOLCU_L, YOLCU_B = 128.0, 18.0


def yolcu_gemisi():
    """Beyaz kruvaziyer: katli balkonlar, filikalar, havuz ve baca. On +z."""
    m = Ag()
    L, B, D = YOLCU_L, YOLCU_B, 6.4
    ak, lac, cam = rgb('f6f4ee'), rgb('1f4e79'), rgb('dfe8ea')
    tekne(m, L, B, D, ak, lac, guverte_renk=rgb('c9a06c'), bas=0.26, kic_dar=0.86, burun=0.07)
    for s in (1, -1):
        m.kutu(s * (B / 2 - 0.03), D * 0.72, -18, 0.16, 0.8, 64, 'duz', rgb('e8622a'))
        for z in np.arange(-46, 13, 3.4):
            m.kutu(s * (B / 2 - 0.02), D * 0.42, z, 0.14, 0.8, 0.9, 'kabin_cam', cam)
    # katlar yukari dogru geri cekilir
    y = D
    for k, (z0, z1, w) in enumerate(((-54, 34, 16.6), (-54, 33, 16.6), (-52, 31, 16.2), (-50, 28, 15.6), (-46, 24, 14.6), (-30, 20, 12.0))):
        m.kutu(0, y, (z0 + z1) / 2, w - 1.0, 2.7, z1 - z0 - 1, 'cam_serit', cam, doseme=(3.0, 2.7))
        m.kutu(0, y + 2.45, (z0 + z1) / 2, w + 0.5, 0.32, z1 - z0 + 0.8, 'duz', ak, alt=True)
        if 0 < k < 5:
            for s in (1, -1):
                for z in np.arange(z0 + 2, z1 - 1, 4.2):
                    m.kutu(s * (w / 2 - 0.1), y, z, 0.7, 2.45, 0.14, 'duz', ak)
                m.kutu(s * (w / 2 + 0.16), y, (z0 + z1) / 2, 0.08, 0.95, z1 - z0 - 1, 'kabin_cam', rgb('bcd6e2'))
        y += 2.75
    # kaptan koprusu
    m.kutu(0, y - 5.5, 27, 19.6, 2.5, 3.2, 'kabin_cam', cam, ust='duz', ust_renk=ak)
    # havuz guvertesi
    yh = D + 5 * 2.75
    m.kutu(0, yh, -38, 6.4, 0.5, 11, 'duz', ak)
    m.kutu(0, yh + 0.42, -38, 5.2, 0.12, 9.6, 'duz', rgb('39a9cf'))
    for s in (1, -1):
        for z in np.arange(-44, -32, 1.9):
            m.kutu(s * 5.2, yh, z, 1.8, 0.35, 0.8, 'duz', rgb('e8b04a') if int(z) % 2 else mavi_acik())
    # filikalar
    for s in (1, -1):
        for z in np.arange(-40, 22, 10.5):
            m.pahli_kutu(s * (B / 2 + 0.1), D + 0.4, z, 1.7, 1.5, 6.4, 0.4, 'duz', rgb('e8622a'), 'duz', ak)
    # baca ve direk
    m.pahli_kutu(0, y, -14, 5.2, 6.2, 8.2, 0.7, 'duz', lac)
    m.kutu(0, y + 3.4, -14, 5.35, 1.2, 8.35, 'duz', rgb('e8622a'))
    for q in (-1.2, 1.2):
        m.silindir((q, y + 6, -15), (q, y + 7.6, -15.8), 0.55, 0.5, 8, renk=KOYU)
    m.cubuk((0, y, 12), (0, y + 7, 11), 0.5, renk=ak)
    m.kutu(0, y + 5, 11.3, 4.2, 0.3, 0.5, 'duz', ak)
    m.silindir((-3.4, y, 4), (-3.4, y + 1.6, 4), 0.9, 1.3, 10, renk=ak)
    m.silindir((3.4, y, 4), (3.4, y + 1.6, 4), 0.9, 1.3, 10, renk=ak)
    # bas guvertesi
    m.korkuluk([(6.6, D, 36), (3.4, D, 52), (0, D, 58), (-3.4, D, 52), (-6.6, D, 36)], 1.1, ak, 4.0, 0.1)
    m.kutu(0, D, 44, 2.4, 0.9, 2.0, 'metal', GRI)
    return m


def mavi_acik():
    return rgb('8cc4dc')
