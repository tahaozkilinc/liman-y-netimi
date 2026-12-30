"""Oyunun amblemi: uygulama simgesi, acilis logosu ve acilis animasyonunun katmanlari. Hepsi buradaki cizimden uretilir.

Kullanim: python3 araclar/logo.py [CIKTI_KLASORU]     (klasor verilmezse assets/ikonlar)
"""
import json
import os
import subprocess
import sys
import tempfile

from PIL import Image

KOK = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
IK = os.path.join(KOK, 'assets/ikonlar')
FONT = os.path.join(KOK, 'assets/fontlar')

TANIM = '''<defs>
<linearGradient id="z" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#0a1b2e"/><stop offset=".62" stop-color="#14466a"/><stop offset="1" stop-color="#1d6288"/></linearGradient>
<radialGradient id="i" cx="512" cy="560" r="520" gradientUnits="userSpaceOnUse"><stop offset="0" stop-color="#ffcf87" stop-opacity=".62"/><stop offset=".45" stop-color="#f2a65a" stop-opacity=".2"/><stop offset="1" stop-color="#f2a65a" stop-opacity="0"/></radialGradient>
<linearGradient id="sol" x1="0" y1="0" x2="1" y2=".35"><stop offset="0" stop-color="#dfe7ee"/><stop offset="1" stop-color="#ffffff"/></linearGradient>
<linearGradient id="sag" x1="0" y1="0" x2="1" y2=".4"><stop offset="0" stop-color="#8ea6ba"/><stop offset="1" stop-color="#5d7a93"/></linearGradient>
<linearGradient id="celik" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffc45c"/><stop offset="1" stop-color="#ef9a2c"/></linearGradient>
<linearGradient id="su" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#0d3553"/><stop offset="1" stop-color="#071a2c"/></linearGradient>
<clipPath id="g"><path d="M512 508 C420 514 316 526 214 546 C240 664 316 790 420 900 L512 930 L604 900 C708 790 784 664 810 546 C708 526 604 514 512 508 Z"/></clipPath>
</defs>'''


def zemin():
    return '<rect width="1024" height="1024" fill="url(#z)"/><rect width="1024" height="1024" fill="url(#i)"/>'


def vinc():
    """Onden gorunen rihtim vinci: iki ayak, kopru kirisi, tepe catisi ve gergi halatlari."""
    c = 'fill="url(#celik)"'
    kafes = ''.join(f'<path d="M{x} 214 l33 -36 l33 36" />' for x in range(116, 860, 66))
    return (f'<rect x="126" y="214" width="42" height="640" {c}/><rect x="856" y="214" width="42" height="640" {c}/>'
            f'<rect x="64" y="212" width="896" height="34" rx="3" {c}/><rect x="112" y="166" width="800" height="12" rx="3" {c}/>'
            f'<g stroke="#f5ad42" stroke-width="8" fill="none" stroke-linejoin="round">{kafes}</g>'
            f'<path d="M168 246 L232 246 L168 330 Z M856 246 L792 246 L856 330 Z" {c}/>'
            '<rect x="428" y="240" width="168" height="24" rx="4" fill="#dfe7ee"/>')


def _kutu(x, y, w, h, r):
    """Kapakli yuzu gorunen konteyner."""
    s = f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="3" fill="{r}"/>'
    s += f'<rect x="{x + w / 2 - 1.5}" y="{y + 7}" width="3" height="{h - 14}" fill="#071a2c" opacity=".35"/>'
    for u in (.3, .7):
        s += f'<rect x="{x + w * u - 1.5}" y="{y + 7}" width="3" height="{h - 14}" fill="#071a2c" opacity=".18"/>'
    return s


def asili():
    """Vincin tuttugu konteyner."""
    return ('<g stroke="#dfe7ee" stroke-width="6"><path d="M452 243 V318"/><path d="M572 243 V318"/></g><rect x="432" y="314" width="160" height="16" rx="3" fill="#dfe7ee"/>'
            + _kutu(436, 332, 152, 74, '#f5ad42'))


def yuk():
    """Guvertedeki konteynerler."""
    koyu, orta, acik, sari = '#2c5b7d', '#4d84a8', '#c9d6e0', '#f5ad42'
    l = ((478, (orta, koyu, acik, koyu, orta, sari, koyu)), (416, (koyu, sari, orta, None, acik, koyu, orta)))
    return ''.join(_kutu(512 + (i - 3.5) * 78 + 2, y, 74, 58, r) for y, q in l for i, r in enumerate(q) if r)


def pruva():
    """Onden, asagidan gorunen pruva: isikli iskele, golgeli sancak."""
    return ('<path d="M512 508 C420 514 316 526 214 546 C240 664 316 790 420 900 L512 930 Z" fill="url(#sol)"/>'
            '<path d="M512 508 C604 514 708 526 810 546 C784 664 708 790 604 900 L512 930 Z" fill="url(#sag)"/>'
            '<g clip-path="url(#g)"><path d="M190 581 C316 556 420 545 512 541 L512 556 C420 560 318 571 190 597 Z" fill="#0f3049"/><path d="M834 581 C708 556 604 545 512 541 L512 556 C604 560 706 571 834 597 Z" fill="#0b2438"/>'
            '<path d="M200 722 L512 792 L512 940 L200 940 Z" fill="#b8422a"/><path d="M824 722 L512 792 L512 940 L824 940 Z" fill="#7e2a1a"/></g>')


def su():
    return '<rect x="-200" y="842" width="1424" height="382" fill="url(#su)"/><rect x="-200" y="838" width="1424" height="5" fill="#9ccfe6" opacity=".75"/>'


def isik():
    """Pruva dalgasi ve sudaki yansimalar."""
    ic = '<path d="M366 850 C420 846 470 838 512 824 C554 838 604 846 658 850 C690 852 712 855 728 860 L296 860 C312 855 334 852 366 850 Z" fill="#e4f3f9"/>'
    for y, w, o in ((882, 300, .5), (908, 220, .36), (934, 250, .25), (960, 150, .17)):
        ic += f'<rect x="{512 - w / 2}" y="{y}" width="{w}" height="8" rx="4" fill="#cfe6f1" opacity="{o}"/>'
    for x in (147, 877):
        for y, w, o in ((872, 64, .55), (900, 44, .38), (928, 54, .22)):
            ic += f'<rect x="{x - w / 2}" y="{y}" width="{w}" height="8" rx="4" fill="#f5ad42" opacity="{o}"/>'
    return ic


def svg(ic, kutu_, w, h):
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{kutu_}" width="{w}" height="{h}">{TANIM}{ic}</svg>'


def main():
    cik = sys.argv[1] if len(sys.argv) > 1 else IK
    tam = zemin() + '<g transform="translate(512 560) scale(1.07) translate(-512 -545)">' + asili() + vinc() + yuk() + pruva() + su() + isik() + '</g>'
    # acilis ekrani: seffaf zeminde yalniz pruva; oyun acilinca animasyon bunun cevresini kurar
    isler = [('uygulama.png', svg(tam, '0 0 1024 1024', 1024, 1024), 1024, 1024, False),
             ('acilis_2x.png', svg(pruva(), '0 0 1024 1240', 480, 581), 480, 581, True),
             ('acilis_3x.png', svg(pruva(), '0 0 1024 1240', 720, 872), 720, 872, True)]
    isler += [('amblem_%s.png' % ad, svg(f(), '0 0 1024 1024', 768, 768), 768, 768, True) for ad, f in (('vinc', vinc), ('asili', asili), ('yuk', yuk), ('pruva', pruva), ('isik', isik))]
    with tempfile.TemporaryDirectory() as g:
        l = []
        for ad, s, w, h, seffaf in isler:
            y = os.path.join(g, ad + '.html')
            open(y, 'w').write('<!doctype html><meta charset=utf8><style>*{margin:0}svg{display:block}</style>' + s)
            l.append([y, os.path.abspath(os.path.join(cik, ad)), w, h, seffaf])
        js = '''const {chromium}=require('playwright');(async()=>{const b=await chromium.launch();
for(const [y,c,w,h,s] of %s){const p=await b.newPage({viewport:{width:w,height:h}});await p.goto('file://'+y);
await p.screenshot({path:c,omitBackground:s});}await b.close();})()''' % json.dumps(l)
        subprocess.run(['node', '-e', js], check=True)
    a = Image.open(os.path.join(cik, 'uygulama.png')).convert('RGB')
    a.save(os.path.join(cik, 'uygulama.png'), optimize=True)          # App Store: seffaflik yok
    # Android: butun resim zemindedir, on katman bostur
    a.resize((432, 432), Image.LANCZOS).save(os.path.join(cik, 'uygulama_zemin.png'), optimize=True)
    Image.new('RGBA', (432, 432), (0, 0, 0, 0)).save(os.path.join(cik, 'uygulama_on.png'), optimize=True)


if __name__ == '__main__':
    main()
