"""Android derleme klasorunu (android/build) Godot sablonundan kurar ve bildirim kodunu ekler.
Klasor depoya girmez. Kullanim: python3 araclar/android/hazirla.py"""
import shutil
import sys
import zipfile
from pathlib import Path

SURUM = '4.7.2.stable'
burasi = Path(__file__).parent
kok = burasi.parent.parent / 'android'
sablon = Path.home() / f'.local/share/godot/export_templates/{SURUM}/android_source.zip'
hedef = kok / 'build'
if hedef.exists():
    shutil.rmtree(hedef)
hedef.mkdir(parents=True)
with zipfile.ZipFile(sablon) as z:
    z.extractall(hedef)
(hedef / 'gradlew').chmod(0o755)
(hedef / '.gdignore').touch()
(kok / '.build_version').write_text(SURUM)

java = hedef / 'src/main/java/com/limanustasi'
java.mkdir(parents=True)
shutil.copy(burasi / 'Bildirim.java', java)
simge = hedef / 'res/drawable'
simge.mkdir(parents=True, exist_ok=True)
shutil.copy(burasi / 'bildirim_simge.xml', simge)
# simge kodda adiyla aranir; kucultme acilirsa silinmesin
(hedef / 'res/raw').mkdir(exist_ok=True)
(hedef / 'res/raw/liman_keep.xml').write_text('<?xml version="1.0" encoding="utf-8"?>\n<resources xmlns:tools="http://schemas.android.com/tools" tools:keep="@drawable/bildirim_simge" />\n')

m = hedef / 'src/main/AndroidManifest.xml'
s = m.read_text()
son = '    </application>'
if s.count(son) != 1:
    sys.exit('HATA: AndroidManifest.xml beklenen yapida degil')
m.write_text(s.replace(son, '        <receiver android:name="com.limanustasi.Bildirim" android:exported="false" />\n' + son))
c = hedef / 'config.gradle'
c.write_text(c.read_text().replace("'36.1.0'", "'36.0.0'"))
# yayin oncesi lint denetimi yalniz Godot'nun sablonuna bakar ve fazladan yuzlerce paket indirir
b = hedef / 'build.gradle'
b.write_text(b.read_text() + '\nandroid { lint { checkReleaseBuilds false } }\n')
print('android/build hazir')
