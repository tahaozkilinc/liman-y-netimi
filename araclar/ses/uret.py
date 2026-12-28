"""Oyunun butun seslerini sifirdan uretir (hazir kayit kullanilmaz). numpy, scipy.
Kullanim: python3 araclar/ses/uret.py  ->  assets/ses/*.wav"""
import os
import subprocess
import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, sosfilt, sosfiltfilt

HZ = 32000
CIKTI = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "ses")
R = np.random.default_rng(7)


def zaman(sn):
    return np.arange(int(sn * HZ)) / HZ


def suz(x, alt=None, ust=None, n=2):
    if alt and ust:
        s = butter(n, [alt, ust], "band", fs=HZ, output="sos")
    elif alt:
        s = butter(n, alt, "high", fs=HZ, output="sos")
    else:
        s = butter(n, ust, "low", fs=HZ, output="sos")
    return sosfilt(s, x)


def gurultu(sn):
    return R.standard_normal(int(sn * HZ))


def yavas(sn, hz):
    """Yavas degisen 0..1 rastgele zarf."""
    n = int(sn * HZ)
    k = max(int(sn * hz) + 4, 6)
    p = R.random(k)
    p = np.convolve(np.r_[p[-1], p, p[0]], [0.25, 0.5, 0.25], "valid")
    x = np.linspace(0, k - 1, n)
    i = np.clip(x.astype(int), 0, k - 2)
    f = 0.5 - 0.5 * np.cos(np.pi * (x - i))
    return p[i] * (1 - f) + p[i + 1] * f


def dongu(x, sn=1.5):
    """Sonunu basina bindirip dikissiz donguye cevirir."""
    n = int(sn * HZ)
    a = np.sqrt(np.linspace(0, 1, n))
    y = x[:-n].copy()
    y[:n] = x[:n] * a + x[-n:] * np.sqrt(1 - np.linspace(0, 1, n))
    return y


def zarf(n, giris, cikis):
    e = np.ones(n)
    g, c = int(giris * HZ), int(cikis * HZ)
    e[:g] = 0.5 - 0.5 * np.cos(np.pi * np.arange(g) / g)
    e[-c:] *= 0.5 + 0.5 * np.cos(np.pi * np.arange(c) / c)
    return e


def yanki(x, sn=1.2, oran=0.25, ust=2500):
    ir = R.standard_normal(int(sn * HZ)) * np.exp(-zaman(sn) * 5.0 / sn)
    ir = suz(ir, ust=ust)
    ir /= np.sqrt((ir ** 2).sum())
    n = len(x) + len(ir)
    y = np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(ir, n), n)
    z = np.r_[x, np.zeros(len(ir))]
    return z + y * oran


def yaz(ad, x, tepe):
    x = x - x.mean()
    x = x / np.abs(x).max() * tepe
    if not ad.startswith("d_"):
        x[-200:] *= np.linspace(1, 0, 200)
        x[:40] *= np.linspace(0, 1, 40)
    wavfile.write(os.path.join(CIKTI, ad + ".wav"), HZ, (x * 32767).astype(np.int16))
    print("%-12s %5.2f sn  tepe %.2f  rms %.3f" % (ad, len(x) / HZ, tepe, np.sqrt((x ** 2).mean())))


# ---- donguler
def deniz():
    sn = 17.5
    dalga = yavas(sn, 0.28) ** 1.6
    x = suz(gurultu(sn), ust=420) * (0.35 + 0.65 * dalga) * 2.2
    x += suz(gurultu(sn), 500, 3200) * dalga * 0.55
    return dongu(x)


def yagmur():
    sn = 9.5
    x = suz(gurultu(sn), 900, 9000) * (0.85 + 0.15 * yavas(sn, 0.8))
    x += suz(gurultu(sn), ust=300) * 0.6
    for _ in range(900):
        i = R.integers(0, len(x) - 700)
        t = np.arange(600) / HZ
        x[i:i + 600] += np.sin(2 * np.pi * R.uniform(1400, 4200) * t) * np.exp(-t * 320) * R.uniform(0.1, 0.9)
    return dongu(x)


def liman():
    """Uzak makine ugultusu ve bant sesi."""
    sn = 13.5
    t = zaman(sn)
    x = np.zeros_like(t)
    for f, g in [(48, 1.0), (72, 0.5), (96.4, 0.55), (145, 0.22), (193, 0.12)]:
        x += g * np.sin(2 * np.pi * f * t + 0.6 * np.sin(2 * np.pi * 0.21 * t) + R.random() * 6)
    x = x * 0.32 + suz(gurultu(sn), ust=180) * 1.5
    x += suz(gurultu(sn), 300, 1100) * (0.12 + 0.1 * yavas(sn, 1.0))
    return dongu(x)


# ---- tek seferlikler
def marti():
    y = np.zeros(int(2.6 * HZ))
    b = 0.05
    for k in range(5):
        s = R.uniform(0.22, 0.34)
        t = zaman(s)
        u = t / s
        f = 1150 + 750 * np.sin(np.pi * np.clip(u * 1.25, 0, 1)) - 260 * u
        a = 2 * np.pi * np.cumsum(f) / HZ
        c = (np.sin(a) + 0.55 * np.sin(2 * a) + 0.3 * np.sin(3 * a)) * (1 + 0.25 * np.sin(2 * np.pi * 62 * t))
        i = int(b * HZ)
        y[i:i + len(t)] += c * zarf(len(t), 0.03, 0.12) * (0.95 - 0.12 * k)
        b += s + R.uniform(0.06, 0.2)
    return yanki(suz(y, 700, 6000), 1.4, 0.5)


def korna(f0, sn, seviye=1.0):
    t = zaman(sn)
    x = np.zeros_like(t)
    for f, g in [(f0, 1.0), (f0 * 1.26, 0.7), (f0 * 1.004, 0.6)]:
        a = 2 * np.pi * f * t + 0.02 * np.sin(2 * np.pi * 5 * t)
        for h in range(1, 14):
            x += g * np.sin(h * a) / h ** 1.15 * np.exp(-h * 0.05)
    x = np.tanh(x * 0.6) + suz(gurultu(sn), 200, 1400) * 0.05
    return yanki(suz(x * zarf(len(t), 0.12, 0.35), ust=1700), 2.4, 0.55, 1300)


def tren():
    parca = [np.r_[sum(np.sin(2 * np.pi * f * zaman(s) * h) / h for f in (311, 370, 415, 494) for h in range(1, 6))
                   * zarf(int(s * HZ), 0.04, 0.12), np.zeros(int(0.16 * HZ))] for s in (0.55, 0.9)]
    return yanki(suz(np.tanh(np.concatenate(parca) * 0.4), 250, 2600), 1.8, 0.5)


def zil(notalar, ara, sonum=5.0):
    n = int((ara * len(notalar) + 0.9) * HZ)
    y = np.zeros(n)
    for k, f in enumerate(notalar):
        t = np.arange(n - int(k * ara * HZ)) / HZ
        c = np.sin(2 * np.pi * f * t) + 0.35 * np.sin(2 * np.pi * f * 2.01 * t) * np.exp(-t * 6) + 0.18 * np.sin(2 * np.pi * f * 3.9 * t) * np.exp(-t * 14)
        y[-len(t):] += c * np.exp(-t * sonum) * np.minimum(t * 400, 1)
    return y


def para():
    return yanki(np.r_[zil([1318.5, 1760.0], 0.07, 9.0)], 0.5, 0.15, 5000)


def dokun():
    t = zaman(0.07)
    return np.sin(2 * np.pi * (880 - 2600 * t) * t) * np.exp(-t * 75) + suz(gurultu(0.07), 1500, 6000) * np.exp(-t * 260) * 0.3


def kepce():
    """Celik kapanma ve dokulen tahil."""
    t = zaman(1.5)
    x = suz(gurultu(1.5), 700, 5200) * np.clip(t * 5, 0, 1) * np.exp(-t * 2.6) * 0.9
    for f, g, s in [(212, 1.0, 9), (347, 0.6, 12), (561, 0.45, 16), (1130, 0.22, 24)]:
        x += g * np.sin(2 * np.pi * f * t) * np.exp(-t * s) * 1.3
    return yanki(x, 0.8, 0.2)


def kutu():
    """Konteyner yere oturur."""
    t = zaman(0.9)
    x = suz(gurultu(0.9), ust=900) * np.exp(-t * 18) * 2.5
    for f, g, s in [(84, 1.4, 9), (163, 1.0, 10), (271, 0.7, 13), (433, 0.5, 16), (706, 0.3, 22)]:
        x += g * np.sin(2 * np.pi * f * t + g) * np.exp(-t * s)
    return yanki(x, 1.0, 0.3)


def insaat():
    y = np.zeros(int(1.0 * HZ))
    for k in range(3):
        i = int(k * 0.24 * HZ)
        t = np.arange(len(y) - i) / HZ
        for f, g in [(1870, 0.5), (2790, 0.35), (620, 0.6), (4120, 0.15)]:
            y[i:] += g * np.sin(2 * np.pi * f * (1 + 0.01 * k) * t) * np.exp(-t * 26)
        y[i:] += suz(R.standard_normal(len(t)), 800, 5000) * np.exp(-t * 140) * 0.7
    return yanki(y, 0.9, 0.3)


def ruzgar():
    """Direkler arasinda uguldayan firtina."""
    sn = 11.5
    e = yavas(sn, 0.5)
    x = suz(gurultu(sn), 180, 700) * (0.35 + 0.65 * e) + suz(gurultu(sn), ust=160) * 1.2 * e
    for f in (410, 562):
        x += suz(gurultu(sn), f - 14, f + 14) * yavas(sn, 0.9) ** 2 * 2.5
    return dongu(x)


def gece():
    """Uzak cirpircirlar."""
    sn = 7.5
    t = zaman(sn)
    x = suz(gurultu(sn), ust=300) * 0.2
    for f, h, g in [(4150, 2.3, 1.0), (4420, 1.9, 0.6), (3890, 2.7, 0.5)]:
        ac = np.clip(np.sin(2 * np.pi * h * t + R.random() * 6) * 3 - 1.2, 0, 1)
        x += g * 0.5 * np.sin(2 * np.pi * f * t) * ac * (0.5 + 0.5 * np.sin(2 * np.pi * 32 * t))
    return dongu(x)


def gok():
    t = zaman(4.2)
    e = np.exp(-t * 1.1) * (0.4 + 0.6 * yavas(4.2, 3.5)) * np.minimum(t * 14, 1)
    x = suz(gurultu(4.2), ust=170) * 3.2 * e + suz(gurultu(4.2), 200, 900) * np.exp(-t * 3.2) * 0.5 * np.minimum(t * 20, 1)
    return yanki(x, 2.0, 0.5, 500)


def patlama():
    t = zaman(0.9)
    x = suz(gurultu(0.9), ust=420) * np.exp(-t * 9) * 3
    for _ in range(26):
        i = R.integers(int(0.12 * HZ), int(0.75 * HZ))
        n = 260
        x[i:i + n] += suz(R.standard_normal(n), 1800, 7000) * np.exp(-np.arange(n) / 60) * R.uniform(0.1, 0.6)
    return yanki(x, 1.2, 0.35, 2000)


# ---- muzik: 24 olcu, 76 vurus; halka uzerine yazilir, bu yuzden dikis yeri yoktur
def muzik():
    vurus = 60 / 76
    olcu = 4 * vurus
    akor = [(45, [57, 60, 64, 67]), (41, [57, 60, 65, 69]), (36, [55, 60, 64, 67]), (43, [55, 59, 62, 69]),
            (38, [57, 60, 65, 69]), (41, [57, 60, 65, 67]), (45, [57, 60, 64, 71]), (40, [55, 59, 64, 67])]
    n = int(24 * olcu * HZ)
    y = np.zeros(n)

    def koy(x, an, g):
        i = (int(an * HZ) + np.arange(len(x))) % n
        y[i] += x * g

    def hz(m):
        return 440 * 2 ** ((m - 69) / 12)

    def ped(m, sn):
        t = zaman(sn)
        x = sum(np.sin(2 * np.pi * hz(m) * d * h * t + R.random() * 6) / h ** 1.8 for d in (0.9975, 1.0025) for h in (1, 2, 3, 4))
        return x * zarf(len(t), 1.3, 1.6)

    def tel(m, sn=2.6):
        t = zaman(sn)
        a = 2 * np.pi * hz(m) * t
        return (np.sin(a + 1.3 * np.exp(-t * 5) * np.sin(2 * a)) + 0.25 * np.sin(4 * a) * np.exp(-t * 9)) * np.exp(-t * 2.2) * np.minimum(t * 250, 1)

    penta = [69, 72, 74, 76, 79, 81, 84]
    k = 3
    for o in range(24):
        kok, notalar = akor[o % 8]
        an = o * olcu
        for m in notalar:
            koy(ped(m, olcu + 1.4), an, 0.055)
        for v, u in [(0, 1.7), (2.5, 1.2)]:
            t = zaman(u)
            koy(np.sin(2 * np.pi * hz(kok) * t) * zarf(len(t), 0.03, 0.5), an + v * vurus, 0.20)
        # kirik akor: orta bolumde yok
        if not 8 <= o < 12:
            for j in range(8):
                koy(tel(notalar[[0, 2, 1, 3, 2, 1, 3, 2][j]]), an + j * vurus / 2, 0.055 if j % 2 else 0.075)
        # ezgi: seyrek, besli dizi
        if o >= 8 and o % 4 != 3:
            for v in ([0, 1.5, 3] if o % 2 == 0 else [0.5, 2]):
                k = int(np.clip(k + R.integers(-2, 3), 0, len(penta) - 1))
                koy(tel(penta[k], 3.4), an + v * vurus, 0.10)
        if o >= 4:
            for j in range(8):
                s = suz(gurultu(0.12), 5000) * np.exp(-zaman(0.12) * 60)
                koy(s, an + j * vurus / 2, 0.012 if j % 2 else 0.006)
    sn = 2.6
    ir = np.zeros(n)
    q = suz(R.standard_normal(int(sn * HZ)) * np.exp(-zaman(sn) * 2.4), 200, 3500)
    ir[:len(q)] = q / np.sqrt((q ** 2).sum())
    y = y + 0.45 * np.fft.irfft(np.fft.rfft(y) * np.fft.rfft(ir), n)
    y = y / np.abs(y).max() * 0.7
    gec = os.path.join(CIKTI, "_muzik.wav")
    wavfile.write(gec, HZ, (y * 32767).astype(np.int16))
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", gec, "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", "3",
                    os.path.join(CIKTI, "muzik.ogg")], check=True)
    os.remove(gec)
    print("muzik %.1f sn  rms %.3f" % (n / HZ, np.sqrt((y ** 2).mean())))


def main():
    os.makedirs(CIKTI, exist_ok=True)
    yaz("d_deniz", deniz(), 0.6)
    yaz("d_yagmur", yagmur(), 0.6)
    yaz("d_liman", liman(), 0.6)
    yaz("marti", marti(), 0.5)
    yaz("gemi", korna(82, 2.6), 0.8)
    yaz("gemi_iki", np.r_[korna(82, 0.8)[:int(1.15 * HZ)], korna(82, 1.5)], 0.8)
    yaz("romorkor", korna(196, 0.7), 0.6)
    yaz("tren", tren(), 0.6)
    yaz("para", para(), 0.5)
    yaz("dokun", dokun(), 0.4)
    yaz("kepce", kepce(), 0.6)
    yaz("kutu", kutu(), 0.7)
    yaz("insaat", insaat(), 0.6)
    yaz("iyi", yanki(zil([784, 1046.5], 0.11, 5.0), 0.7, 0.2, 5000), 0.5)
    yaz("uyari", yanki(zil([587.3, 466.2], 0.17, 5.5), 0.6, 0.2, 4000), 0.55)
    yaz("seviye", yanki(zil([523.3, 659.3, 784, 1046.5, 1318.5], 0.11, 3.2), 1.2, 0.3, 5000), 0.65)
    yaz("d_ruzgar", ruzgar(), 0.6)
    yaz("d_gece", gece(), 0.4)
    yaz("gok", gok(), 0.7)
    yaz("patlama", patlama(), 0.55)
    yaz("odul", yanki(zil([659.3, 830.6, 987.8, 1318.5], 0.08, 4.0), 1.0, 0.25, 6000), 0.6)
    muzik()


if __name__ == "__main__":
    main()
