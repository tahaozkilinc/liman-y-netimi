"""Godot .import ayarlarini telefona gore duzenler. Ilk 'godot --import' sonrasi calistirilir."""
import glob
import re

for y in glob.glob('assets/modeller/*.glb.import') + glob.glob('limanlar/*/modeller/*.glb.import'):
    s = open(y).read()
    kes = re.search(r'(zemin|kiyi|tepeler)\.glb', y) is not None
    for k, v in {'meshes/ensure_tangents': 'false', 'meshes/generate_lods': 'false', 'meshes/create_shadow_meshes': 'true',
                 'meshes/light_baking': '0', 'animation/import': 'false',
                 'meshes/force_disable_compression': 'true' if kes else 'false'}.items():
        s = re.sub(r'(?m)^%s=.*$' % re.escape(k), '%s=%s' % (k, v), s)
    open(y, 'w').write(s)
for y, sik, mip in (('atlas', 2, 'true'), ('zemin_detay', 0, 'true'), ('su_doku', 0, 'true'), ('zemin_golge', 0, 'false'), ('kiyi', 0, 'false'), ('hale', 0, 'true')):
  for p in glob.glob('assets/dokular/%s.png.import' % y) + glob.glob('limanlar/*/dokular/%s.png.import' % y):
    s = open(p).read()
    s = re.sub(r'(?m)^compress/mode=.*$', 'compress/mode=%d' % sik, s)
    s = re.sub(r'(?m)^mipmaps/generate=.*$', 'mipmaps/generate=%s' % mip, s)
    s = re.sub(r'(?m)^detect_3d/compress_to=.*$', 'detect_3d/compress_to=0', s)
    open(p, 'w').write(s)
for p in glob.glob('assets/ikonlar/*.png.import') + glob.glob('assets/dokular/mini*.png.import') + glob.glob('limanlar/*/dokular/mini*.png.import'):
    s = open(p).read()
    s = re.sub(r'(?m)^mipmaps/generate=.*$', 'mipmaps/generate=true', s)
    s = re.sub(r'(?m)^detect_3d/compress_to=.*$', 'detect_3d/compress_to=0', s)
    open(p, 'w').write(s)
print('ice aktarma ayarlari guncellendi')
