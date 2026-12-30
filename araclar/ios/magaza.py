"""App Store sayfasini taslak olarak doldurur. Incelemeye GONDERMEZ, satin alma urunu acmaz.
  durum DOSYA   magazadaki su anki kaydi yazdirir, hicbir seyi degistirmez
  cokme DOSYA   TestFlight cokme kayitlarinin teknik kismini yazdirir (kisi bilgisi yazilmaz)
  yukle DOSYA   magaza/metin.json ve magaza/goruntu icerigini taslak surume yazar
Ortam: asc.py ile ayni."""
import hashlib
import json
import os
import sys
import time
import urllib.error
import urllib.request

import asc

KOK = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../..')
ACIK = ('PREPARE_FOR_SUBMISSION', 'DEVELOPER_REJECTED', 'REJECTED', 'METADATA_REJECTED', 'INVALID_BINARY')
EKRAN = 'APP_IPHONE_67'
SURUM = '1.0.0'


class Magaza:
    def __init__(self, dosya):
        self.d = dosya
        self.u = asc.uygulama(dosya)

    def al(self, yol, **s):
        return asc.api(self.d, yol, **s)['data']

    def yaz(self, tur, oz, id_=None, iliski=None):
        v = {'type': tur}
        if oz:
            v['attributes'] = oz
        if iliski:
            v['relationships'] = {k: {'data': {'type': t, 'id': i}} for k, (t, i) in iliski.items()}
        if id_:
            v['id'] = id_
        return istek(self.d, f'{tur}/{id_}' if id_ else tur, {'data': v}, 'PATCH' if id_ else 'POST')

    def bilgi(self):
        for b in self.al(f'apps/{self.u["id"]}/appInfos'):
            if b['attributes'].get('state', b['attributes'].get('appStoreState')) in ACIK:
                return b
        return None

    def surum(self):
        for s in self.al(f'apps/{self.u["id"]}/appStoreVersions', **{'filter[platform]': 'IOS', 'limit': 10}):
            if s['attributes'].get('appVersionState', s['attributes'].get('appStoreState')) in ACIK:
                return s
        return None


def istek(dosya, yol, govde, yontem):
    """Apple arada bir gecerli anahtara 401 ya da 5xx doner: uc kez denenir."""
    for n in range(3):
        r = urllib.request.Request(asc.KOK + yol, data=json.dumps(govde).encode() if govde else None, method=yontem,
                                   headers={'Authorization': 'Bearer ' + asc.jeton(dosya), 'Content-Type': 'application/json'})
        try:
            c = urllib.request.urlopen(r, timeout=60).read()
            return json.loads(c)['data'] if c else {}
        except urllib.error.HTTPError as e:
            if n < 2 and (e.code == 401 or e.code >= 500):
                time.sleep(4 * (n + 1))
                continue
            raise RuntimeError(f'{e.code} {yontem} {yol}: {e.read().decode(errors="replace")[:900]}') from None


def kisa(o):
    return {k: (v if not isinstance(v, str) or len(v) < 60 else v[:57] + '...') for k, v in o.items() if v not in (None, '')}


def durum(dosya):
    m = Magaza(dosya)
    print('UYGULAMA', kisa(m.u['attributes']))
    for b in m.al(f'apps/{m.u["id"]}/appInfos'):
        print('BILGI', b['id'], kisa(b['attributes']))
        for y in m.al(f'appInfos/{b["id"]}/appInfoLocalizations', limit=50):
            print('  ', kisa(y['attributes']))
    for s in m.al(f'apps/{m.u["id"]}/appStoreVersions', limit=10):
        print('SURUM', s['id'], kisa(s['attributes']))
        for y in m.al(f'appStoreVersions/{s["id"]}/appStoreVersionLocalizations', limit=50):
            k = m.al(f'appStoreVersionLocalizations/{y["id"]}/appScreenshotSets')
            print('  ', kisa(y['attributes']), [q['attributes']['screenshotDisplayType'] for q in k])
    print('URUNLER', [kisa(p['attributes']) for p in m.al(f'apps/{m.u["id"]}/inAppPurchasesV2', limit=50)])


def cokme(dosya):
    m = Magaza(dosya)
    y = {b['id']: b['attributes']['version'] for b in m.al('builds', **{'filter[app]': m.u['id'], 'limit': 20, 'sort': '-uploadedDate'})}
    print('YAPIMLAR', y)
    try:
        l = m.al(f'apps/{m.u["id"]}/betaFeedbackCrashSubmissions', limit=10, sort='-createdDate')
    except RuntimeError as e:
        print('COKME LISTESI ALINAMADI', e)
        l = []
    print('COKME BILDIRIMI', len(l))
    for c in l:
        a = c['attributes']
        print('=====', a.get('createdDate'), a.get('deviceModel'), a.get('osVersion'), 'acik kaldigi ms', a.get('appUptimeInMilliseconds'))
        try:
            t = m.al(f'betaFeedbackCrashSubmissions/{c["id"]}/crashLog')['attributes']['logText'].splitlines()
        except RuntimeError as e:
            print(e)
            continue
        i = next((i for i, x in enumerate(t) if 'Crashed:' in x), 0)
        bas = [x for x in t[:60] if x.startswith(('Version:', 'Role:', 'Exception', 'Termination', 'Triggered', 'Last Exception', 'OS Version', 'Launch Time', 'Date/Time'))]
        print('\n'.join(bas + t[i:i + 40])[:6000])
    for i, v in list(y.items())[:3]:
        try:
            for q in m.al(f'builds/{i}/diagnosticSignatures', limit=5):
                print('TANI', v, q['attributes'])
        except RuntimeError as e:
            print('TANI', v, str(e)[:160])


def goruntuler(m, yer, klasor):
    """Ayni ozetli goruntuler zaten yukluyse dokunmaz."""
    dosyalar = sorted(os.path.join(klasor, f) for f in os.listdir(klasor) if f.endswith('.jpg'))
    veri = [open(f, 'rb').read() for f in dosyalar]
    ozet = [hashlib.md5(v).hexdigest() for v in veri]
    kume = next((q for q in m.al(f'appStoreVersionLocalizations/{yer}/appScreenshotSets')
                 if q['attributes']['screenshotDisplayType'] == EKRAN), None)
    if not kume:
        kume = m.yaz('appScreenshotSets', {'screenshotDisplayType': EKRAN},
                     iliski={'appStoreVersionLocalization': ('appStoreVersionLocalizations', yer)})
    eski = m.al(f'appScreenshotSets/{kume["id"]}/appScreenshots')
    if [e['attributes'].get('sourceFileChecksum') for e in eski] == ozet:
        return 'ayni'
    for e in eski:
        istek(m.d, f'appScreenshots/{e["id"]}', None, 'DELETE')
    for f, v, o in zip(dosyalar, veri, ozet):
        k = m.yaz('appScreenshots', {'fileName': os.path.basename(f), 'fileSize': len(v)},
                  iliski={'appScreenshotSet': ('appScreenshotSets', kume['id'])})
        for p in k['attributes']['uploadOperations']:
            r = urllib.request.Request(p['url'], data=v[p['offset']:p['offset'] + p['length']], method=p['method'],
                                       headers={h['name']: h['value'] for h in p['requestHeaders']})
            urllib.request.urlopen(r, timeout=120).read()
        m.yaz('appScreenshots', {'uploaded': True, 'sourceFileChecksum': o}, k['id'])
    return f'{len(dosyalar)} goruntu'


def yukle(dosya):
    m = Magaza(dosya)
    veri = json.load(open(os.path.join(KOK, 'magaza/metin.json')))
    hata = 0

    def dene(ad, f):
        nonlocal hata
        try:
            print('TAMAM', ad, f() or '')
        except RuntimeError as e:
            hata += 1
            print('HATA', ad, e)

    b, s = m.bilgi(), m.surum()
    if not b:
        asc.dur('Duzenlenebilir uygulama bilgisi yok: inceleme suruyor olabilir.')
    if not s:
        s = m.yaz('appStoreVersions', {'platform': 'IOS', 'versionString': SURUM, 'releaseType': 'MANUAL'}, iliski={'app': ('apps', m.u['id'])})
    # onaydan sonra kendiliginden yayina cikmasin
    dene('surum ayari', lambda: m.yaz('appStoreVersions', {'versionString': SURUM, 'releaseType': 'MANUAL'}, s['id']) and '')
    dene('icerik haklari', lambda: m.yaz('apps', {'contentRightsDeclaration': 'DOES_NOT_USE_THIRD_PARTY_CONTENT'}, m.u['id']) and '')
    dene('kategori', lambda: m.yaz('appInfos', None, b['id'], {
        'primaryCategory': ('appCategories', 'GAMES'), 'primarySubcategoryOne': ('appCategories', 'GAMES_SIMULATION'),
        'primarySubcategoryTwo': ('appCategories', 'GAMES_STRATEGY')}) and '')
    by = {y['attributes']['locale']: y for y in m.al(f'appInfos/{b["id"]}/appInfoLocalizations', limit=50)}

    def sayfalar():
        return {y['attributes']['locale']: y for y in m.al(f'appStoreVersions/{s["id"]}/appStoreVersionLocalizations', limit=50)}

    for d, t in veri['diller'].items():
        def ad():
            o = {'name': t['ad'], 'subtitle': t['alt'], 'privacyPolicyUrl': veri['gizlilik']}
            if d in by:
                return m.yaz('appInfoLocalizations', o, by[d]['id']) and ''
            return m.yaz('appInfoLocalizations', {'locale': d, **o}, iliski={'appInfo': ('appInfos', b['id'])}) and ''

        def metin():
            o = {'description': t['aciklama'], 'keywords': t['anahtar'], 'promotionalText': t['tanitim'], 'supportUrl': veri['destek']}
            if d in sy:
                m.yaz('appStoreVersionLocalizations', o, sy[d]['id'])
            else:
                sy[d] = m.yaz('appStoreVersionLocalizations', {'locale': d, **o}, iliski={'appStoreVersion': ('appStoreVersions', s['id'])})

        dene(d + ' ad', ad)
        sy = sayfalar()        # yeni bir dilin adi yazilinca Apple surum sayfasini kendisi acar
        dene(d + ' metin', metin)
        if d in sy:
            dene(d + ' goruntu', lambda: goruntuler(m, sy[d]['id'], os.path.join(KOK, 'magaza/goruntu', d)))
    if hata:
        asc.dur(f'{hata} adim yazilamadi')


if __name__ == '__main__':
    try:
        {'durum': durum, 'cokme': cokme, 'yukle': yukle}[sys.argv[1]](sys.argv[2])
    except RuntimeError as h:
        asc.dur(str(h))
