"""iOS disa aktarma ayarlari.
  once   TAKIM YAPIM   export_presets.cfg icine takim kodunu ve yapim numarasini yazar
  sonra  KLASOR        olusan Xcode projesinden kullanilmayan izin metinlerini cikarir,
                       bildirim kodunu (bildirim.mm) projeye ekler"""
import plistlib
import re
import sys
from pathlib import Path

KULLANILMAYAN = ('NSCameraUsageDescription', 'NSPhotoLibraryUsageDescription')


def once(takim, yapim):
    p = Path('export_presets.cfg')
    s = p.read_text(encoding='utf-8')
    bas = s.index('[preset.2.options]')
    ios = s[bas:]
    ios = re.sub(r'application/app_store_team_id="[^"]*"', f'application/app_store_team_id="{takim}"', ios)
    ios = re.sub(r'application/version="[^"]*"', f'application/version="{yapim}"', ios)
    p.write_text(s[:bas] + ios, encoding='utf-8')


def sonra(klasor):
    k = Path(klasor) / 'LimanUstasi'
    p = k / 'LimanUstasi-Info.plist'
    d = plistlib.loads(p.read_bytes())
    for a in KULLANILMAYAN:
        d.pop(a, None)
    d['CFBundleDevelopmentRegion'] = 'tr'
    bos = [a for a, v in d.items() if a.endswith('UsageDescription') and not v]
    if bos or d.get('ITSAppUsesNonExemptEncryption') is not False:
        sys.exit(f'HATA: Info.plist eksik: {bos}')
    p.write_bytes(plistlib.dumps(d, sort_keys=False))
    for f in k.glob('*.lproj/InfoPlist.strings'):
        s = [x for x in f.read_text(encoding='utf-8').splitlines() if not x.startswith(KULLANILMAYAN)]
        f.write_text('\n'.join(s) + '\n', encoding='utf-8')
    print('Info.plist hazir')
    # Godot'nun kendi dummy.cpp icerigi korunur, sonuna bildirim kodu eklenir
    eski = k / 'dummy.cpp'
    kod = Path(__file__).with_name('bildirim.mm').read_text(encoding='utf-8')
    (k / 'liman.mm').write_text(eski.read_text(encoding='utf-8') + '\n' + kod, encoding='utf-8')
    eski.unlink()
    x = Path(klasor) / 'LimanUstasi.xcodeproj/project.pbxproj'
    t = x.read_text(encoding='utf-8')
    if 'sourcecode.cpp.cpp; path = dummy.cpp' not in t or t.count('OTHER_LDFLAGS = "') < 2:
        sys.exit('HATA: Xcode projesi beklenen yapida degil')
    t = t.replace('sourcecode.cpp.cpp; path = dummy.cpp', 'sourcecode.cpp.objcpp; path = liman.mm').replace('dummy.cpp', 'liman.mm')
    t = t.replace('OTHER_LDFLAGS = "', 'OTHER_LDFLAGS = "-framework UserNotifications ')
    x.write_text(t, encoding='utf-8')
    print('bildirim kodu eklendi')


{'once': once, 'sonra': sonra}[sys.argv[1]](*sys.argv[2:])
