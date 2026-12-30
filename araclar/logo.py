"""Oyunun simgesi: araclar/model/simge.py ciktisindan uygulama simgesi, telefonun acilis resmi ve Android simgeleri.

Kullanim: python3 araclar/logo.py SIMGE_1024.png
"""
import os
import sys

from PIL import Image, ImageDraw, ImageEnhance

IK = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../assets/ikonlar')


def main():
    a = Image.open(sys.argv[1]).convert('RGB').resize((1024, 1024), Image.LANCZOS)
    a = ImageEnhance.Contrast(ImageEnhance.Color(a).enhance(1.18)).enhance(1.05)
    a.save(os.path.join(IK, 'uygulama.png'), optimize=True)          # App Store: seffaflik yok
    # acilis ekrani: koyu zeminde yuvarlak koseli simge
    m = Image.new('L', (2048, 2048), 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, 2047, 2047), 460, fill=255)
    for ad, b in (('acilis_2x', 480), ('acilis_3x', 720)):
        q = a.resize((b, b), Image.LANCZOS)
        q.putalpha(m.resize((b, b), Image.LANCZOS))
        q.save(os.path.join(IK, ad + '.png'), optimize=True)
    # Android: butun resim zemindedir, on katman bostur
    a.resize((432, 432), Image.LANCZOS).save(os.path.join(IK, 'uygulama_zemin.png'), optimize=True)
    Image.new('RGBA', (432, 432), (0, 0, 0, 0)).save(os.path.join(IK, 'uygulama_on.png'), optimize=True)


if __name__ == '__main__':
    main()
