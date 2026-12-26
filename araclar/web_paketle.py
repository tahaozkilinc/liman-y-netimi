"""Godot web ciktisini yayin klasorune hazirlar.
Kullanim: python3 araclar/web_paketle.py KAYNAK(index.* dosyalari) HEDEF KAPAK_RESMI
wasm dosyasi gzip ile kucultulur, sayfa web/index.html dosyasindan gelir."""
import gzip
import json
import os
import shutil
import sys

from PIL import Image

kaynak, hedef, kapak = sys.argv[1:4]
os.makedirs(hedef, exist_ok=True)
with open(os.path.join(kaynak, 'index.wasm'), 'rb') as f:
    veri = gzip.compress(f.read(), 9, mtime=0)
open(os.path.join(hedef, 'liman.wasm.gz'), 'wb').write(veri)
shutil.copy(os.path.join(kaynak, 'index.pck'), os.path.join(hedef, 'liman.pck'))
shutil.copy(os.path.join(kaynak, 'index.js'), os.path.join(hedef, 'liman.js'))
Image.open(kapak).convert('RGB').resize((720, 1520), Image.LANCZOS).save(os.path.join(hedef, 'kapak.jpg'), quality=82)
boy = {a: os.path.getsize(os.path.join(hedef, a)) for a in ('liman.wasm.gz', 'liman.pck')}
kok = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
s = open(os.path.join(kok, 'web/index.html'), encoding='utf-8').read()
open(os.path.join(hedef, 'index.html'), 'w', encoding='utf-8').write(s.replace('/*BOY*/{}', json.dumps(boy)))
print(boy)
