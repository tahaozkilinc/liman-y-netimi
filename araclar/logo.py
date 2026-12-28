"""Uygulama simgeleri ve acilis logosu. Kaynak resim logo3b.py ile (Blender) uretilir.

Kullanim: python3 araclar/logo.py SIMGE.png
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


def svg(ic, kutu_, w, h):
    return f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" viewBox="{kutu_}" width="{w}" height="{h}">{ic}</svg>'


def acilis(w, h, simge):
    """Acilis ekrani: seffaf zeminde simge ve oyunun adi."""
    ic = ('<clipPath id="k"><rect x="112" y="60" width="800" height="800" rx="180"/></clipPath>'
          f'<image clip-path="url(#k)" x="112" y="60" width="800" height="800" href="file://{simge}"/>'
          '<text x="512" y="1066" font-family="Oyun" font-weight="700" font-size="150" letter-spacing="4" fill="#fff" text-anchor="middle">LİMAN USTASI</text>'
          '<rect x="412" y="1116" width="200" height="12" rx="6" fill="#2f8fe6"/>')
    return svg(ic, '0 0 1024 1240', w, h)


def main():
    font = [f for f in os.listdir(FONT) if f.lower().endswith('.ttf') and 'bold' in f.lower()][0]
    simge = os.path.abspath(sys.argv[1])
    a = Image.open(simge).convert('RGB')
    a.resize((1024, 1024), Image.LANCZOS).save(os.path.join(IK, 'uygulama.png'), optimize=True)   # App Store: seffaflik yok
    # Android: butun resim zemindedir, on katman bostur
    k = a.resize((432, 432), Image.LANCZOS)
    k.save(os.path.join(IK, 'uygulama_zemin.png'), optimize=True)
    Image.new('RGBA', (432, 432), (0, 0, 0, 0)).save(os.path.join(IK, 'uygulama_on.png'), optimize=True)
    isler = [('acilis_2x.png', acilis(480, 581, simge), 480, 581, True),
             ('acilis_3x.png', acilis(720, 872, simge), 720, 872, True)]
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


if __name__ == '__main__':
    main()
