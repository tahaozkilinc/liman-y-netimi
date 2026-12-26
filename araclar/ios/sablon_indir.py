"""Godot disa aktarma paketinden (1,3 GB) yalniz ios.zip dosyasini indirir ve saglamasini denetler.
Kullanim: python3 araclar/ios/sablon_indir.py SURUM SHA256 HEDEF_KLASOR"""
import concurrent.futures as cf
import hashlib
import io
import os
import sys
import urllib.request
import zipfile
import zlib

surum, sha, hedef = sys.argv[1:4]
ADRES = f'https://github.com/godotengine/godot/releases/download/{surum}-stable/Godot_v{surum}-stable_export_templates.tpz'
PARCA = 16 << 20


def istek(a, b, adres):
    for kalan in (2, 1, 0):
        try:
            r = urllib.request.urlopen(urllib.request.Request(adres, headers={'Range': f'bytes={a}-{b}'}), timeout=90)
            return r, r.read()
        except OSError:
            if not kalan:
                raise


r, _ = istek(0, 0, ADRES)
BOY, GERCEK = int(r.headers['Content-Range'].split('/')[1]), r.url


class Uzak(io.RawIOBase):
    yer = 0

    def seekable(self):
        return True

    def readable(self):
        return True

    def tell(self):
        return self.yer

    def seek(self, o, w=0):
        self.yer = (0, self.yer, BOY)[w] + o
        return self.yer

    def readinto(self, b):
        n = min(len(b), BOY - self.yer)
        if n <= 0:
            return 0
        d = istek(self.yer, self.yer + n - 1, GERCEK)[1]
        b[:len(d)] = d
        self.yer += len(d)
        return len(d)


z = zipfile.ZipFile(io.BufferedReader(Uzak(), 1 << 16))
os.makedirs(hedef, exist_ok=True)
open(os.path.join(hedef, 'version.txt'), 'wb').write(z.read('templates/version.txt'))
i = z.getinfo('templates/ios.zip')
b = istek(i.header_offset, i.header_offset + 29, GERCEK)[1]
o = i.header_offset + 30 + int.from_bytes(b[26:28], 'little') + int.from_bytes(b[28:30], 'little')
son = o + i.compress_size
with cf.ThreadPoolExecutor(6) as e:
    d = b''.join(e.map(lambda k: istek(k, min(k + PARCA, son) - 1, GERCEK)[1], range(o, son, PARCA)))
d = zlib.decompress(d, -15) if i.compress_type else d
ozet = hashlib.sha256(d).hexdigest()
if ozet != sha:
    sys.exit(f'HATA: ios.zip saglamasi tutmuyor: {ozet}')
open(os.path.join(hedef, 'ios.zip'), 'wb').write(d)
print('ios.zip hazir', len(d))
