"""Oyunun butun seslerini sifirdan uretir (hazir kayit kullanilmaz). numpy, scipy.
Kullanim: python3 araclar/ses/uret.py  ->  assets/ses/*.wav"""
import os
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


if __name__ == "__main__":
    main()
