"""Liman Ustasi - dusuk poligonlu model kiti.

Tum modeller tek bir doku atlasini ve kose renklerini kullanir. Boylece oyunda
tek malzeme yeter ve cizim cagrisi sayisi dusuk kalir.
Kose rengi: RGB = boya rengi (sRGB), A = ortam golgesi (isin izleme ile pisirilir).
"""
import json
import math
import struct

import numpy as np

from atlas import BOLGE

ATLAS_PX = 2048.0


def rgb(h):
    h = h.lstrip('#')
    return tuple(int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))


def v3(*a):
    return np.array(a, dtype=float)


def norm(a):
    a = np.asarray(a, float)
    n = np.linalg.norm(a)
    return a / n if n > 1e-12 else a


class Ag:
    """Ucgen agi biriktirici."""

    def __init__(self):
        self.p, self.n, self.u, self.c, self.f = [], [], [], [], []
        self.sayi = 0

    # -- temel -----------------------------------------------------------
    def _ekle(self, p, n, u, c, f):
        p = np.asarray(p, float)
        self.p.append(p)
        self.n.append(np.asarray(n, float))
        self.u.append(np.asarray(u, float))
        self.c.append(np.asarray(c, float))
        self.f.append(np.asarray(f, int) + self.sayi)
        self.sayi += len(p)

    def dizi(self):
        if not self.p:
            z = np.zeros((0, 3))
            return z, z, np.zeros((0, 2)), np.zeros((0, 4)), np.zeros((0, 3), int)
        return (np.concatenate(self.p), np.concatenate(self.n), np.concatenate(self.u),
                np.concatenate(self.c), np.concatenate(self.f))

    def ucgen(self):
        return sum(len(f) for f in self.f)

    def ekle(self, o, pos=(0, 0, 0), yaw=0.0, olcek=1.0, boya=None):
        """Baska bir agi donusturerek ekler. boya: (r,g,b) carpani."""
        p, n, u, c, f = o.dizi()
        if len(p) == 0:
            return self
        a = math.radians(yaw)
        ca, sa = math.cos(a), math.sin(a)
        R = np.array([[ca, 0, sa], [0, 1, 0], [-sa, 0, ca]])
        s = np.asarray(olcek, float) * np.ones(3)
        p2 = (p * s) @ R.T + np.asarray(pos, float)
        n2 = (n / s) @ R.T
        n2 /= np.maximum(np.linalg.norm(n2, axis=1, keepdims=True), 1e-9)
        c2 = c.copy()
        if boya is not None:
            c2[:, :3] *= np.asarray(boya)
        self._ekle(p2, n2, u, c2, f)
        return self

    # -- yuzeyler ----------------------------------------------------------
    def dortgen(self, a, b, c, d, bolge='duz', renk=(1, 1, 1), nu=1, nv=1, normaller=None):
        """a-b taban (u yonu), a-d yukari (v yonu). Disaridan bakinca saat yonunun tersi."""
        a, b, c, d = (np.asarray(q, float) for q in (a, b, c, d))
        nu, nv = max(1, int(nu)), max(1, int(nv))
        u0, v0, u1, v1 = BOLGE[bolge]
        nn = norm(np.cross(b - a, d - a))
        if np.linalg.norm(nn) < 1e-9:
            nn = norm(np.cross(c - b, d - b))
        ps, ns, us, fs = [], [], [], []
        for j in range(nv):
            for i in range(nu):
                s0, s1, t0, t1 = i / nu, (i + 1) / nu, j / nv, (j + 1) / nv
                k = len(ps)
                for s, t, uu, vv in ((s0, t0, u0, v1), (s1, t0, u1, v1), (s1, t1, u1, v0), (s0, t1, u0, v0)):
                    ps.append((a * (1 - s) + b * s) * (1 - t) + (d * (1 - s) + c * s) * t)
                    us.append((uu, vv))
                    if normaller is None:
                        ns.append(nn)
                    else:
                        na, nb, nc, nd = normaller
                        ns.append(norm((np.asarray(na) * (1 - s) + np.asarray(nb) * s) * (1 - t)
                                       + (np.asarray(nd) * (1 - s) + np.asarray(nc) * s) * t))
                fs += [(k, k + 1, k + 2), (k, k + 2, k + 3)]
        col = np.tile(np.array([*renk, 1.0]), (len(ps), 1))
        self._ekle(ps, ns, us, col, fs)

    def ucgen_ekle(self, a, b, c, renk=(1, 1, 1), bolge='duz', normaller=None):
        a, b, c = (np.asarray(q, float) for q in (a, b, c))
        n = norm(np.cross(b - a, c - a))
        u0, v0, u1, v1 = BOLGE[bolge]
        self._ekle([a, b, c], normaller or [n] * 3, [(u0, v1), (u1, v1), (u0, v0)],
                   np.tile(np.array([*renk, 1.0]), (3, 1)), [(0, 1, 2)])

    def kutu(self, x, y, z, sx, sy, sz, bolge='duz', renk=(1, 1, 1), ust=None, ust_renk=None,
             doseme=None, alt=False, yaw=0.0, atla='', on=None):
        """Merkez x,z; taban y. doseme=(u_metre, v_metre) verilirse yuz karolanir.
        atla: 'x+','x-','z+','z-','y+' yuzlerini cizme (birlestirilmis dizge)."""
        g = Ag() if yaw else self
        cx, cz = (0.0, 0.0) if yaw else (x, z)
        cy = 0.0 if yaw else y
        x0, x1 = cx - sx / 2, cx + sx / 2
        z0, z1 = cz - sz / 2, cz + sz / 2
        y0, y1 = cy, cy + sy

        def say(L, H):
            if doseme:
                return max(1, round(L / doseme[0])), max(1, round(H / doseme[1]))
            return max(1, math.ceil(L / 14.0)), max(1, math.ceil(H / 14.0))
        ub, ur = ust or 'duz', ust_renk or renk
        if 'z+' not in atla:
            g.dortgen((x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1), on or bolge, renk, *say(sx, sy))
        if 'z-' not in atla:
            g.dortgen((x1, y0, z0), (x0, y0, z0), (x0, y1, z0), (x1, y1, z0), bolge, renk, *say(sx, sy))
        if 'x+' not in atla:
            g.dortgen((x1, y0, z1), (x1, y0, z0), (x1, y1, z0), (x1, y1, z1), bolge, renk, *say(sz, sy))
        if 'x-' not in atla:
            g.dortgen((x0, y0, z0), (x0, y0, z1), (x0, y1, z1), (x0, y1, z0), bolge, renk, *say(sz, sy))
        if 'y+' not in atla:
            nu, nv = max(1, math.ceil(sx / 10)), max(1, math.ceil(sz / 10))
            g.dortgen((x0, y1, z1), (x1, y1, z1), (x1, y1, z0), (x0, y1, z0), ub, ur, nu, nv)
        if alt:
            g.dortgen((x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1), 'duz', renk)
        if yaw:
            self.ekle(g, (x, y, z), yaw)

    def pahli_kutu(self, x, y, z, sx, sy, sz, p=0.3, bolge='duz', renk=(1, 1, 1), ust=None, ust_renk=None):
        """Ust kenarlari ve dik koseleri pahli kutu (isigi kenarlarda yakalar)."""
        x0, x1, z0, z1 = x - sx / 2, x + sx / 2, z - sz / 2, z + sz / 2
        y1 = y + sy
        acik = tuple(min(1.0, k * 1.12) for k in renk)
        ur = ust_renk or renk
        alt8 = [(x0 + p, z1), (x1 - p, z1), (x1, z1 - p), (x1, z0 + p), (x1 - p, z0), (x0 + p, z0), (x0, z0 + p), (x0, z1 - p)]
        ic8 = [(x0 + p, z1 - p), (x1 - p, z1 - p), (x1 - p, z1 - p), (x1 - p, z0 + p), (x1 - p, z0 + p), (x0 + p, z0 + p), (x0 + p, z0 + p), (x0 + p, z1 - p)]
        for i in range(8):
            j = (i + 1) % 8
            a, b = alt8[i], alt8[j]
            r = renk if i % 2 == 0 else acik
            self.dortgen((a[0], y, a[1]), (b[0], y, b[1]), (b[0], y1 - p, b[1]), (a[0], y1 - p, a[1]), bolge, r)
            c, d = ic8[j], ic8[i]
            self.dortgen((a[0], y1 - p, a[1]), (b[0], y1 - p, b[1]), (c[0], y1, c[1]), (d[0], y1, d[1]), 'duz', acik)
        self.dortgen((x0 + p, y1, z1 - p), (x1 - p, y1, z1 - p), (x1 - p, y1, z0 + p), (x0 + p, y1, z0 + p), ust or bolge, ur)

    def silindir(self, a, b, r0, r1=None, n=12, bolge='duz', renk=(1, 1, 1), ust=True, alt=False,
                 nv=1, tekrar=1, ust_renk=None, ust_bolge='duz'):
        """a'dan b'ye silindir/koni. tekrar: cevre boyunca doku tekrari."""
        a, b = np.asarray(a, float), np.asarray(b, float)
        r1 = r0 if r1 is None else r1
        w = norm(b - a)
        t = v3(1, 0, 0) if abs(w[0]) < 0.9 else v3(0, 0, 1)
        e1 = norm(np.cross(t, w))
        e2 = np.cross(w, e1)
        L = np.linalg.norm(b - a)
        eg = (r0 - r1) / max(L, 1e-6)
        ur = ust_renk or renk
        for i in range(n):
            t0, t1 = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
            d0 = e1 * math.cos(t0) + e2 * math.sin(t0)
            d1 = e1 * math.cos(t1) + e2 * math.sin(t1)
            n0, n1 = norm(d0 + w * eg), norm(d1 + w * eg)
            self.dortgen(a + d0 * r0, a + d1 * r0, b + d1 * r1, b + d0 * r1, bolge, renk, 1, nv,
                         normaller=(n0, n1, n1, n0))
            if ust and r1 > 1e-3:
                self.ucgen_ekle(b, b + d0 * r1, b + d1 * r1, ur, ust_bolge)
            if alt and r0 > 1e-3:
                self.ucgen_ekle(a, a + d1 * r0, a + d0 * r0, ur)

    def cubuk(self, a, b, w=0.4, h=None, renk=(1, 1, 1), bolge='duz', uc=True, nv=None):
        """Iki nokta arasinda dikdortgen kesitli cubuk."""
        a, b = np.asarray(a, float), np.asarray(b, float)
        h = w if h is None else h
        d = norm(b - a)
        up = v3(0, 1, 0) if abs(d[1]) < 0.95 else v3(1, 0, 0)
        s = norm(np.cross(d, up)) * w / 2
        t = norm(np.cross(s, d)) * h / 2
        k = [a - s - t, a + s - t, a + s + t, a - s + t]
        e = [q + (b - a) for q in k]
        nv = nv or max(1, int(np.linalg.norm(b - a) / 12))
        for i in range(4):
            j = (i + 1) % 4
            self.dortgen(k[j], k[i], e[i], e[j], bolge, renk, 1, nv)
        if uc:
            self.dortgen(k[0], k[1], k[2], k[3], bolge, renk)
            self.dortgen(e[1], e[0], e[3], e[2], bolge, renk)

    def kafes(self, a, b, w, h, n, renk=(1, 1, 1), kal=0.3, ince=0.16):
        """Kafes kiris: 4 ana kiris + capraz baglar."""
        a, b = np.asarray(a, float), np.asarray(b, float)
        d = norm(b - a)
        up = v3(0, 1, 0) if abs(d[1]) < 0.95 else v3(0, 0, 1)
        s = norm(np.cross(d, up)) * w / 2
        t = norm(np.cross(s, d)) * h / 2
        kk = [-s - t, s - t, s + t, -s + t]
        for q in kk:
            self.cubuk(a + q, b + q, kal, renk=renk, uc=False)
        for i in range(n):
            p0, p1 = a + (b - a) * i / n, a + (b - a) * (i + 1) / n
            for q in range(4):
                r = (q + 1) % 4
                x, y = (q, r) if i % 2 == 0 else (r, q)
                self.cubuk(p0 + kk[x], p1 + kk[y], ince, renk=renk, uc=False, nv=1)

    def cokgen(self, noktalar, y, renk=(1, 1, 1), bolge='duz'):
        """Disbukey cokgen (x,z listesi) yukari bakan yuz."""
        c = np.mean(np.asarray(noktalar, float), axis=0)
        n = len(noktalar)
        for i in range(n):
            p, q = noktalar[i], noktalar[(i + 1) % n]
            A, B, C = (c[0], y, c[1]), (p[0], y, p[1]), (q[0], y, q[1])
            if np.cross(np.subtract(B, A), np.subtract(C, A))[1] < 0:
                B, C = C, B
            self.ucgen_ekle(A, B, C, renk, bolge)

    def besik_cati(self, x, y, z, sx, sz, h, sacak=0.5, renk=(1, 1, 1), bolge='sac', duvar=(1, 1, 1),
                   duvar_bolge='duz', doseme=6.0, eksen='x'):
        """Besik cati. eksen: mahya yonu."""
        g = Ag()
        L, W = (sx, sz) if eksen == 'x' else (sz, sx)
        lx, wz = L / 2 + sacak, W / 2 + sacak
        dy = h * sacak / (W / 2)
        nu = max(1, round(2 * lx / doseme))
        g.dortgen((-lx, -dy, wz), (lx, -dy, wz), (lx, h, 0), (-lx, h, 0), bolge, renk, nu, 2)
        g.dortgen((lx, -dy, -wz), (-lx, -dy, -wz), (-lx, h, 0), (lx, h, 0), bolge, renk, nu, 2)
        for s in (1, -1):
            A, B, C = (s * L / 2, 0, s * W / 2), (s * L / 2, 0, -s * W / 2), (s * L / 2, h, 0)
            g.ucgen_ekle(A, B, C, duvar, duvar_bolge)
            # sacak alinligi
            k = tuple(q * 0.8 for q in renk)
            g.dortgen((s * lx, -dy - 0.35, s * wz), (s * lx, -0.35 + h, 0), (s * lx, h, 0), (s * lx, -dy, s * wz), 'duz', k)
            g.dortgen((s * lx, -0.35 + h, 0), (s * lx, -dy - 0.35, -s * wz), (s * lx, -dy, -s * wz), (s * lx, h, 0), 'duz', k)
        self.ekle(g, (x, y, z), 0 if eksen == 'x' else 90)

    def korkuluk(self, noktalar, h=1.1, renk=(0.85, 0.85, 0.8), ara=3.0, kal=0.09):
        for a, b in zip(noktalar[:-1], noktalar[1:]):
            a, b = np.asarray(a, float), np.asarray(b, float)
            for k in (h, h * 0.5):
                self.cubuk(a + v3(0, k, 0), b + v3(0, k, 0), kal, renk=renk, uc=False, nv=1)
            n = max(1, int(np.linalg.norm(b - a) / ara))
            for i in range(n + 1):
                q = a + (b - a) * i / n
                self.cubuk(q, q + v3(0, h, 0), kal, renk=renk, uc=False, nv=1)

    def gurultu(self, miktar, rng):
        """Kose renklerine ucgen grubu bazinda kucuk ton farki."""
        for c in self.c:
            c[:, :3] = np.clip(c[:, :3] * (1 + (rng.random() - 0.5) * miktar), 0, 1)
        return self


# -- ortam golgesi --------------------------------------------------------------
def _yarikure(n, rng):
    i = np.arange(n) + 0.5
    r = np.sqrt(i / n)
    t = math.pi * (1 + 5 ** 0.5) * i
    return np.stack([r * np.cos(t), r * np.sin(t), np.sqrt(1 - r * r)], 1)


class Golgeleyici:
    def __init__(self, aglar, zemin_y=None, zemin_boy=2000):
        import trimesh
        ps, fs, k = [], [], 0
        for p, f in aglar:
            ps.append(p)
            fs.append(f + k)
            k += len(p)
        if zemin_y is not None:
            s = zemin_boy
            ps.append(np.array([[-s, zemin_y, -s], [s, zemin_y, -s], [s, zemin_y, s], [-s, zemin_y, s]], float))
            fs.append(np.array([[0, 2, 1], [0, 3, 2]]) + k)
        m = trimesh.Trimesh(np.concatenate(ps), np.concatenate(fs), process=False)
        from trimesh.ray.ray_pyembree import RayMeshIntersector
        self.r = RayMeshIntersector(m, scale_to_box=False)

    def hesapla(self, p, n, isin=48, mesafe=18.0, kay=0.06, parca=400000):
        rng = np.random.default_rng(3)
        H = _yarikure(isin, rng)
        cik = np.zeros(len(p))
        adim = max(1, parca // isin)
        for s in range(0, len(p), adim):
            pp, nn = p[s:s + adim], n[s:s + adim]
            t = np.where(np.abs(nn[:, :1]) < 0.9, np.array([[1.0, 0, 0]]), np.array([[0, 0, 1.0]]))
            e1 = np.cross(t, nn)
            e1 /= np.maximum(np.linalg.norm(e1, axis=1, keepdims=True), 1e-9)
            e2 = np.cross(nn, e1)
            aci = rng.random(len(pp)) * 2 * math.pi
            ca, sa = np.cos(aci)[:, None], np.sin(aci)[:, None]
            hx = H[None, :, 0] * ca - H[None, :, 1] * sa
            hy = H[None, :, 0] * sa + H[None, :, 1] * ca
            D = hx[..., None] * e1[:, None] + hy[..., None] * e2[:, None] + H[None, :, 2, None] * nn[:, None]
            O = np.repeat((pp + nn * kay)[:, None], isin, 1) + D * 0.02
            O, D = O.reshape(-1, 3), D.reshape(-1, 3)
            idx = self.r.intersects_first(O, D)
            # mesafeye gore yumusat
            vur = idx >= 0
            acik = np.ones(len(O))
            if vur.any():
                tri = self.r.mesh.triangles[idx[vur]]
                nrm = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
                pay = np.einsum('ij,ij->i', tri[:, 0] - O[vur], nrm)
                bol = np.einsum('ij,ij->i', D[vur], nrm)
                uz = np.abs(pay / np.where(np.abs(bol) < 1e-9, 1e-9, bol))
                acik[vur] = np.clip(uz / mesafe, 0, 1) ** 0.8
            cik[s:s + adim] = acik.reshape(-1, isin).mean(1)
        return cik


def golge_pisir(ag_listesi, zemin_y=0.0, ek=(), isin=48, mesafe=18.0, taban=0.0):
    """ag_listesi icindeki her agin alfa kanalina ortam golgesi yazar.
    Kose, yuz merkezine dogru hafif cekilerek komsu yuzeye gomulme onlenir."""
    dz = [a.dizi() for a in ag_listesi]
    ekd = [a.dizi() for a in ek]
    g = Golgeleyici([(d[0], d[4]) for d in dz + ekd if len(d[0])], zemin_y)
    for a, d in zip(ag_listesi, dz):
        p, n, u, c, f = d
        if len(p) == 0:
            continue
        mer = np.zeros_like(p)
        say = np.zeros(len(p))
        cm = p[f].mean(1)
        for k in range(3):
            np.add.at(mer, f[:, k], cm)
            np.add.at(say, f[:, k], 1)
        mer /= np.maximum(say, 1)[:, None]
        d_ = mer - p
        L = np.linalg.norm(d_, axis=1, keepdims=True)
        q = p + d_ * np.minimum(0.35, 0.5 / np.maximum(L, 1e-6))
        # yumusak normalli kubbelerde merkez agin icinde kalir: iceri giden payi geri al
        ic = np.minimum(np.einsum('ij,ij->i', q - p, n), 0)[:, None]
        q = q + n * (-ic + np.where(ic < -1e-4, 0.12, 0.0))
        ao = g.hesapla(q, n, isin, mesafe)
        c = c.copy()
        c[:, 3] = np.clip(taban + (1 - taban) * ao, 0.02, 1)
        a.p, a.n, a.u, a.c, a.f, a.sayi = [p], [n], [u], [c], [f], len(p)
    return ag_listesi


# -- GLB yazici -------------------------------------------------------------------
def glb_yaz(yol, dugumler):
    """dugumler: [(ad, Ag, (x,y,z))]"""
    tampon = bytearray()
    gor, eri, aglar, dug = [], [], [], []

    def ekle(veri, hedef):
        while len(tampon) % 4:
            tampon.append(0)
        gor.append({'buffer': 0, 'byteOffset': len(tampon), 'byteLength': len(veri), 'target': hedef})
        tampon.extend(veri)
        return len(gor) - 1

    for ad, a, pos in dugumler:
        p, n, u, c, f = a.dizi()
        if len(p) == 0:
            dug.append({'name': ad, 'translation': [float(q) for q in pos]})
            continue
        p32 = p.astype('<f4')
        n32 = (n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)).astype('<f4')
        at = {}
        eri.append({'bufferView': ekle(p32.tobytes(), 34962), 'componentType': 5126, 'count': len(p), 'type': 'VEC3',
                    'min': p32.min(0).tolist(), 'max': p32.max(0).tolist()})
        at['POSITION'] = len(eri) - 1
        eri.append({'bufferView': ekle(n32.tobytes(), 34962), 'componentType': 5126, 'count': len(p), 'type': 'VEC3'})
        at['NORMAL'] = len(eri) - 1
        eri.append({'bufferView': ekle(u.astype('<f4').tobytes(), 34962), 'componentType': 5126, 'count': len(p), 'type': 'VEC2'})
        at['TEXCOORD_0'] = len(eri) - 1
        c8 = np.clip(np.round(c * 255), 0, 255).astype('u1')
        eri.append({'bufferView': ekle(c8.tobytes(), 34962), 'componentType': 5121, 'normalized': True, 'count': len(p), 'type': 'VEC4'})
        at['COLOR_0'] = len(eri) - 1
        eri.append({'bufferView': ekle(f.astype('<u4').tobytes(), 34963), 'componentType': 5125, 'count': f.size, 'type': 'SCALAR'})
        aglar.append({'name': ad, 'primitives': [{'attributes': at, 'indices': len(eri) - 1, 'material': 0}]})
        dug.append({'name': ad, 'mesh': len(aglar) - 1, 'translation': [float(q) for q in pos]})
    while len(tampon) % 4:
        tampon.append(0)
    g = {'asset': {'version': '2.0', 'generator': 'liman-ustasi-kit'}, 'scene': 0,
         'scenes': [{'nodes': list(range(len(dug)))}], 'nodes': dug, 'meshes': aglar,
         'materials': [{'name': 'liman', 'pbrMetallicRoughness': {'metallicFactor': 0, 'roughnessFactor': 1}}],
         'accessors': eri, 'bufferViews': gor, 'buffers': [{'byteLength': len(tampon)}]}
    js = json.dumps(g, separators=(',', ':')).encode()
    js += b' ' * (-len(js) % 4)
    with open(yol, 'wb') as fp:
        fp.write(struct.pack('<III', 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(tampon)))
        fp.write(struct.pack('<II', len(js), 0x4E4F534A) + js)
        fp.write(struct.pack('<II', len(tampon), 0x004E4942) + bytes(tampon))
