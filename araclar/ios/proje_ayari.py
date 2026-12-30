"""iOS disa aktarma ayarlari.
  once   TAKIM YAPIM   export_presets.cfg icine takim kodunu ve yapim numarasini yazar
  sonra  KLASOR        olusan Xcode projesinden kullanilmayan izin metinlerini cikarir,
                       bildirim ve magaza kodunu (bildirim.mm, magaza.mm) projeye ekler,
                       Google reklam kitapligini indirip baglar (reklam.json)"""
import hashlib
import json
import plistlib
import re
import shutil
import sys
import urllib.request
import zipfile
from pathlib import Path

KULLANILMAYAN = ('NSCameraUsageDescription', 'NSPhotoLibraryUsageDescription')


BURASI = Path(__file__).parent
ACIK = json.loads((BURASI / '../../data/dukkan.json').read_text(encoding='utf-8'))['acik']      # magaza ve reklam bu surumde var mi
REKLAM = json.loads((BURASI / 'reklam.json').read_text(encoding='utf-8'))
# kitapliklarin istedigi sistem parcalari (GoogleMobileAds module.modulemap)
CERCEVE = ('AdSupport AudioToolbox AVFoundation CFNetwork CoreGraphics CoreMedia CoreTelephony CoreVideo JavaScriptCore '
           'MarketplaceKit MediaPlayer MessageUI MobileCoreServices Network QuartzCore SafariServices Security StoreKit '
           'SystemConfiguration UIKit WebKit UserNotifications MetricKit').split()


def reklam_kur(klasor):
    """Kitapligi indirir, ozetini denetler; telefon ve benzetici parcalarini ayri klasore acar."""
    hedef = Path(klasor).parent / 'reklam_sdk'
    shutil.rmtree(hedef, ignore_errors=True)
    hedef.mkdir(parents=True)
    zipi = hedef / 'sdk.zip'
    with urllib.request.urlopen(REKLAM['sdk']['adres'], timeout=300) as c:
        zipi.write_bytes(c.read())
    if hashlib.sha256(zipi.read_bytes()).hexdigest() != REKLAM['sdk']['sha256']:
        sys.exit('HATA: reklam kitapliginin ozeti tutmuyor')
    with zipfile.ZipFile(zipi) as z:
        for ad in z.namelist():
            m = re.search(r'/(GoogleMobileAds|UserMessagingPlatform)\.xcframework/ios-arm64(_x86_64-simulator)?/(\1\.framework/.*[^/])$', ad)
            if m:
                yol = hedef / ('iphonesimulator' if m[2] else 'iphoneos') / m[3]
                yol.parent.mkdir(parents=True, exist_ok=True)
                yol.write_bytes(z.read(ad))
    zipi.unlink()
    return hedef


def gizlilik_birlestir(klasor, sdk):
    """Kitaplik duragan baglandigi icin onun gizlilik bildirimi uygulamanin bildirimine katilir."""
    p = Path(klasor) / 'PrivacyInfo.xcprivacy'
    d = plistlib.loads(p.read_bytes())
    veri = {v['NSPrivacyCollectedDataType']: v for v in d.get('NSPrivacyCollectedDataTypes', [])}
    erisim = {v['NSPrivacyAccessedAPIType']: v for v in d.get('NSPrivacyAccessedAPITypes', [])}
    for f in sorted((sdk / 'iphoneos').glob('*/PrivacyInfo.xcprivacy')):
        q = plistlib.loads(f.read_bytes())
        for v in q.get('NSPrivacyCollectedDataTypes', []):
            e = veri.setdefault(v['NSPrivacyCollectedDataType'], dict(v, NSPrivacyCollectedDataTypePurposes=[]))
            e['NSPrivacyCollectedDataTypeLinked'] = e['NSPrivacyCollectedDataTypeLinked'] or v['NSPrivacyCollectedDataTypeLinked']
            # izleme izni istenmez, reklam kimligi okunmaz ve reklamlar kisisellestirilmez
            e['NSPrivacyCollectedDataTypeTracking'] = False
            e['NSPrivacyCollectedDataTypePurposes'] = sorted(set(e['NSPrivacyCollectedDataTypePurposes']) | set(v['NSPrivacyCollectedDataTypePurposes']))
        for v in q.get('NSPrivacyAccessedAPITypes', []):
            e = erisim.setdefault(v['NSPrivacyAccessedAPIType'], dict(v, NSPrivacyAccessedAPITypeReasons=[]))
            e['NSPrivacyAccessedAPITypeReasons'] = sorted(set(e['NSPrivacyAccessedAPITypeReasons']) | set(v['NSPrivacyAccessedAPITypeReasons']))
    d['NSPrivacyCollectedDataTypes'] = list(veri.values())
    d['NSPrivacyAccessedAPITypes'] = list(erisim.values())
    d['NSPrivacyTracking'] = False
    p.write_bytes(plistlib.dumps(d))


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
    if ACIK:
        d['GADApplicationIdentifier'] = REKLAM['uygulama']
        d['LimanOdulluReklam'] = REKLAM['odullu']
        d['SKAdNetworkItems'] = [{'SKAdNetworkIdentifier': a} for a in REKLAM['skadnetwork']]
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
    kod = '\n'.join((BURASI / a).read_text(encoding='utf-8') for a in ['bildirim.mm'] + ['magaza.mm'] * ACIK)
    (k / 'liman.mm').write_text(eski.read_text(encoding='utf-8') + '\n' + kod, encoding='utf-8')
    eski.unlink()
    x = Path(klasor) / 'LimanUstasi.xcodeproj/project.pbxproj'
    t = x.read_text(encoding='utf-8')
    if 'sourcecode.cpp.cpp; path = dummy.cpp' not in t or t.count('OTHER_LDFLAGS = "') < 2 or t.count('"$(PROJECT_DIR)/**"') < 2:
        sys.exit('HATA: Xcode projesi beklenen yapida degil')
    t = t.replace('sourcecode.cpp.cpp; path = dummy.cpp', 'sourcecode.cpp.objcpp; path = liman.mm').replace('dummy.cpp', 'liman.mm')
    if not ACIK:
        t = t.replace('OTHER_LDFLAGS = "', 'OTHER_LDFLAGS = "-framework UserNotifications -framework UIKit -framework MetricKit ')
        x.write_text(t, encoding='utf-8')
        print('bildirim eklendi; magaza ve reklam bu surumde yok')
        return
    sdk = reklam_kur(klasor)
    gizlilik_birlestir(klasor, sdk)
    yer = '$(PROJECT_DIR)/../reklam_sdk/$(PLATFORM_NAME)'
    # -ObjC motorun butun kitapliklarini da zorlardi; yalniz bu ikisi tam yuklenir
    bayrak = ' '.join([f'-force_load {yer}/{a}.framework/{a}' for a in ('GoogleMobileAds', 'UserMessagingPlatform')]
                      + [f'-framework {a}' for a in CERCEVE] + ['-lsqlite3 -lz'])
    t = t.replace('OTHER_LDFLAGS = "', 'OTHER_LDFLAGS = "' + bayrak + ' ')
    # her ortam yalniz kendi parcasini gorur
    t = t.replace('"$(PROJECT_DIR)/**"', f'"$(PROJECT_DIR)/**", "{yer}"')
    x.write_text(t, encoding='utf-8')
    print('bildirim, magaza ve reklam eklendi')


{'once': once, 'sonra': sonra}[sys.argv[1]](*sys.argv[2:])
