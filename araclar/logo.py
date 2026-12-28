"""Uygulama simgesi ve acilis logosu. Cizim SVG olarak burada uretilir, Chromium ile PNG yapilir.

Kullanim: NODE_PATH=$(npm root -g) python3 araclar/logo.py
"""
import json
import os
import subprocess
import tempfile

KOK = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
IK = os.path.join(KOK, 'assets/ikonlar')
FONT = os.path.join(KOK, 'assets/fontlar')


def kutu(x, y, w, h, renk, koyu, acik):
    """Onden gorunen konteyner: kapaklar, kilit cubuklari, ust isik."""
    s = f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="7" fill="{koyu}"/>'
    s += f'<rect x="{x+6}" y="{y+6}" width="{w-12}" height="{h-12}" rx="4" fill="{renk}"/>'
    s += f'<rect x="{x+6}" y="{y+6}" width="{w-12}" height="9" rx="4" fill="{acik}"/>'
    s += f'<rect x="{x+w/2-2.5}" y="{y+6}" width="5" height="{h-12}" fill="{koyu}"/>'
    for f in (0.2, 0.36, 0.64, 0.8):
        s += f'<rect x="{x+w*f-3}" y="{y+18}" width="6" height="{h-32}" rx="3" fill="{koyu}" opacity=".55"/>'
    return s


SARI = ('#ffc02e', '#b97908', '#ffe08a')
TURUNCU = ('#f4692a', '#a83a10', '#ffa676')
MAVI = ('#2f8fe6', '#155796', '#86c5ff')
BEYAZ = ('#f3f1ea', '#a9aeb4', '#ffffff')
YESIL = ('#24b08a', '#0f6b53', '#7fe6c9')


def amblem():
    s = ''
    # yukler
    w, h = 132, 96
    for sira, renkler in enumerate(([MAVI, SARI, TURUNCU, YESIL], [TURUNCU, BEYAZ, MAVI, SARI])):
        for i, r in enumerate(renkler):
            s += kutu(512 - 2 * w + i * w, 512 - sira * h, w, h, *r)
    # vincin indirdigi kutu
    s += '<g stroke="#e9f3fb" stroke-width="9" stroke-linecap="round"><path d="M512 -60V150"/><path d="M512 176L402 254M512 176L622 254" fill="none"/></g>'
    s += '<rect x="466" y="136" width="92" height="50" rx="14" fill="#ffc02e"/><rect x="466" y="166" width="92" height="20" rx="10" fill="#c98508"/>'
    s += '<rect x="386" y="246" width="252" height="22" rx="8" fill="#1b2a3a"/>'
    s += kutu(396, 266, 232, 112, *SARI)
    # govde: karsidan pruva
    s += '<path d="M176 596 Q512 690 848 596 L800 770 Q748 900 640 960 L384 960 Q276 900 224 770Z" fill="url(#govde)"/>'
    s += '<path d="M512 645 Q690 640 848 596 L800 770 Q748 900 640 960 L512 960Z" fill="#000" opacity=".20"/>'
    s += '<path d="M176 596 Q512 690 848 596 L838 634 Q512 730 186 634Z" fill="#f6f8fa"/>'
    s += '<path d="M512 662V960" stroke="#fff" stroke-opacity=".28" stroke-width="8"/>'
    # capalar
    for x in (330, 694):
        s += (f'<g transform="translate({x} 742)" stroke="#f6f8fa" stroke-width="15" fill="none" stroke-linecap="round" stroke-linejoin="round">'
              '<circle cy="-46" r="13"/><path d="M0 -31V46M-24 -14H24M-42 12Q-36 46 0 48Q36 46 42 12"/></g>')
    return f'<g transform="translate(512 640) scale(1.17) translate(-512 -640)">{s}</g>'


TANIM = '''<defs>
<linearGradient id="gok" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#0b2f5c"/><stop offset=".45" stop-color="#1479c4"/><stop offset=".78" stop-color="#59c8ee"/></linearGradient>
<radialGradient id="isik" cx=".5" cy=".5" r=".5"><stop offset="0" stop-color="#ffffff" stop-opacity=".95"/><stop offset=".45" stop-color="#d9f3ff" stop-opacity=".45"/><stop offset="1" stop-color="#d9f3ff" stop-opacity="0"/></radialGradient>
<linearGradient id="govde" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#e2402f"/><stop offset="1" stop-color="#9c1f1c"/></linearGradient>
<linearGradient id="su" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#0f6fa8"/><stop offset="1" stop-color="#062a4e"/></linearGradient>
</defs>'''

DALGA = '''<path d="M0 846 Q64 812 128 846 T256 846 T384 846 T512 846 T640 846 T768 846 T896 846 T1024 846 V1024 H0Z" fill="url(#su)"/>
<path d="M0 846 Q64 812 128 846 T256 846 T384 846 T512 846 T640 846 T768 846 T896 846 T1024 846" fill="none" stroke="#e8f8ff" stroke-width="15"/>
<path d="M-64 926 Q0 896 64 926 T192 926 T320 926 T448 926 T576 926 T704 926 T832 926 T960 926 T1088 926" fill="none" stroke="#6fd0f2" stroke-opacity=".6" stroke-width="11"/>'''

ZEMIN = '<rect width="1024" height="1024" fill="url(#gok)"/><circle cx="512" cy="500" r="500" fill="url(#isik)"/>'


def svg(ic, kutu_='0 0 1024 1024', w=1024, h=1024):
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{kutu_}" width="{w}" height="{h}">{TANIM}{ic}</svg>'


def acilis(w, h):
    """Acilis ekrani: seffaf zeminde amblem ve oyunun adi."""
    ic = ('<clipPath id="k"><rect x="60" y="60" width="904" height="904" rx="200"/></clipPath>'
          f'<g clip-path="url(#k)">{ZEMIN}{amblem()}{DALGA}</g>'
          '<text x="512" y="1150" font-family="Oyun" font-weight="700" font-size="150" letter-spacing="4" fill="#fff" text-anchor="middle">LİMAN USTASI</text>'
          '<rect x="412" y="1196" width="200" height="12" rx="6" fill="#2f8fe6"/>')
    return svg(ic, '0 0 1024 1240', w, h)


def main():
    font = [f for f in os.listdir(FONT) if f.lower().endswith('.ttf') and 'bold' in f.lower()][0]
    tam = ZEMIN + amblem() + DALGA
    on = f'<g transform="translate(512 512) scale(.6) translate(-512 -512)">{amblem()}</g>'
    isler = [('uygulama.png', svg(tam), 1024, 1024, False),
             ('uygulama_on.png', svg(on, w=432, h=432), 432, 432, True),
             ('uygulama_zemin.png', svg(ZEMIN, w=432, h=432), 432, 432, False),
             ('acilis_2x.png', acilis(480, 581), 480, 581, True),
             ('acilis_3x.png', acilis(720, 872), 720, 872, True)]
    bas = '<style>@font-face{font-family:Oyun;src:url("file://%s")}*{margin:0}svg{display:block}</style>' % os.path.abspath(os.path.join(FONT, font))
    with tempfile.TemporaryDirectory() as g:
        l = []
        for ad, s, w, h, seffaf in isler:
            y = os.path.join(g, ad + '.html')
            open(y, 'w').write('<!doctype html><meta charset=utf8>' + bas + s)
            l.append([y, os.path.abspath(os.path.join(IK, ad)), w, h, seffaf])
        js = '''const {chromium}=require('playwright');(async()=>{const b=await chromium.launch();
for(const [y,c,w,h,s] of %s){const p=await b.newPage({viewport:{width:w,height:h}});await p.goto('file://'+y);
await p.evaluate(()=>document.fonts.ready);await p.screenshot({path:c,omitBackground:s});}await b.close();})()''' % json.dumps(l)
        subprocess.run(['node', '-e', js], check=True)
    from PIL import Image
    for ad, _, _, _, seffaf in isler:
        if not seffaf:            # App Store simgesinde seffaflik kanali olamaz
            p = os.path.join(IK, ad)
            Image.open(p).convert('RGB').save(p, optimize=True)


if __name__ == '__main__':
    main()
