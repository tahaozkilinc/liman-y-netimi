"""App Store Connect islemleri. Ek kutuphane gerekmez, imza icin openssl kullanilir.
  anahtar DOSYA         ASC_P8 gizli degerini duzgun PEM olarak DOSYA'ya yazar
  kontrol DOSYA         kimligi ve uygulama kaydini denetler, takim kodunu yazdirir
  bekle   DOSYA YAPIM   yuklenen surum islenene kadar bekler, TestFlight ic test grubuna baglar
Ortam: ASC_KEY_ID, ASC_ISSUER_ID, PAKET, (yalniz anahtar icin) ASC_P8"""
import base64
import json
import os
import re
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

KOK = 'https://api.appstoreconnect.apple.com/v1/'
PAKET = os.environ.get('PAKET', '')


def dur(m):
    print(f'::error::{m}', file=sys.stderr)
    sys.exit(1)


def anahtar(dosya):
    s = os.environ['ASC_P8'].strip()
    if 'PRIVATE KEY' not in s:
        try:
            c = base64.b64decode(re.sub(r'\s', '', s), validate=True)
            s = c.decode() if b'PRIVATE KEY' in c else s
        except ValueError:
            pass
    g = re.sub(r'-----[^-]*-----|\\n|\s', '', s)
    os.makedirs(os.path.dirname(dosya) or '.', exist_ok=True)
    with open(os.open(dosya, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), 'w') as f:
        f.write('-----BEGIN PRIVATE KEY-----\n' + '\n'.join(g[i:i + 64] for i in range(0, len(g), 64)) + '\n-----END PRIVATE KEY-----\n')
    if subprocess.run(['openssl', 'pkey', '-in', dosya, '-noout'], capture_output=True).returncode:
        os.remove(dosya)
        dur('ASC_P8 okunamadi. AuthKey dosyasini metin olarak acip BEGIN ve END satirlariyla birlikte tamamini yapistir.')
    print('Anahtar okundu')


def b64(b):
    return base64.urlsafe_b64encode(b).rstrip(b'=').decode()


def jeton(dosya):
    n = int(time.time())
    m = b64(json.dumps({'alg': 'ES256', 'kid': os.environ['ASC_KEY_ID'], 'typ': 'JWT'}).encode()) + '.' + b64(
        json.dumps({'iss': os.environ['ASC_ISSUER_ID'], 'iat': n - 30, 'exp': n + 900, 'aud': 'appstoreconnect-v1'}).encode())
    d = subprocess.run(['openssl', 'dgst', '-sha256', '-sign', dosya], input=m.encode(), capture_output=True, check=True).stdout
    # DER (SEQUENCE { r, s }) -> 64 bayt r||s
    i, p = 2, []
    for _ in range(2):
        u = d[i + 1]
        p.append(int.from_bytes(d[i + 2:i + 2 + u], 'big').to_bytes(32, 'big'))
        i += 2 + u
    return m + '.' + b64(b''.join(p))


def api(dosya, yol, govde=None, **sorgu):
    a = KOK + yol + ('?' + urllib.parse.urlencode(sorgu) if sorgu else '')
    r = urllib.request.Request(a, data=json.dumps(govde).encode() if govde else None,
                               headers={'Authorization': 'Bearer ' + jeton(dosya), 'Content-Type': 'application/json'})
    try:
        c = urllib.request.urlopen(r, timeout=60).read()
        return json.loads(c) if c else {}
    except urllib.error.HTTPError as e:
        g = e.read().decode(errors='replace')
        if e.code == 401:
            dur('Apple anahtari kabul etmedi (401). Key ID, Issuer ID ve p8 dosyasi ayni anahtara ait olmali.')
        raise RuntimeError(f'{e.code} {yol}: {g[:600]}') from None


def uygulama(dosya):
    return next((a for a in api(dosya, 'apps', **{'filter[bundleId]': PAKET})['data'] if a['attributes']['bundleId'] == PAKET), None)


def kontrol(dosya):
    k = next((b for b in api(dosya, 'bundleIds', **{'filter[identifier]': PAKET, 'limit': 200})['data']
              if b['attributes']['identifier'] == PAKET), None)
    if not k:
        k = api(dosya, 'bundleIds', {'data': {'type': 'bundleIds', 'attributes': {
            'identifier': PAKET, 'name': 'Liman Ustasi', 'platform': 'IOS'}}})['data']
        print('Bundle ID kaydedildi:', PAKET, file=sys.stderr)
    if not uygulama(dosya):
        dur(f'App Store Connect uygulama kaydi yok. Apps > + > New App: iOS, Bundle ID {PAKET}. Kayit acilinca isi yeniden calistir.')
    print(k['attributes']['seedId'])


def bekle(dosya, yapim):
    u = uygulama(dosya)['id']
    y = None
    for _ in range(40):
        y = next(iter(api(dosya, 'builds', **{'filter[app]': u, 'filter[version]': yapim})['data']), None)
        d = y['attributes']['processingState'] if y else 'HENUZ YOK'
        print('Durum:', d, flush=True)
        if d == 'VALID':
            break
        if d in ('FAILED', 'INVALID'):
            dur(f'Apple surumu isleyemedi: {d}. Ayrinti Apple e-postasinda.')
        time.sleep(30)
    else:
        print('::warning::Apple 20 dakikada isleyemedi, islenince TestFlight ekraninda gorunur.')
        return
    g = [x for x in api(dosya, 'betaGroups', **{'filter[app]': u})['data'] if x['attributes'].get('isInternalGroup')]
    if not g:
        g = [api(dosya, 'betaGroups', {'data': {'type': 'betaGroups', 'attributes': {
            'name': 'Ic Test', 'isInternalGroup': True, 'hasAccessToAllBuilds': True},
            'relationships': {'app': {'data': {'type': 'apps', 'id': u}}}}})['data']]
        print('Ic test grubu kuruldu')
        try:
            s = api(dosya, 'users', **{'filter[roles]': 'ACCOUNT_HOLDER'})['data'][0]['attributes']
            api(dosya, 'betaTesters', {'data': {'type': 'betaTesters', 'attributes': {
                'email': s['username'], 'firstName': s['firstName'], 'lastName': s['lastName']},
                'relationships': {'betaGroups': {'data': [{'type': 'betaGroups', 'id': g[0]['id']}]}}}})
            print('Hesap sahibi test kullanicisi olarak eklendi')
        except (RuntimeError, LookupError) as e:
            print(f'::warning::Test kullanicisi eklenemedi, TestFlight > Ic Test ekranindan ekle. {e}')
    if not g[0]['attributes'].get('hasAccessToAllBuilds'):
        try:
            api(dosya, f'betaGroups/{g[0]["id"]}/relationships/builds', {'data': [{'type': 'builds', 'id': y['id']}]})
        except RuntimeError as e:
            print(f'::warning::Surum gruba eklenemedi: {e}')
    print('TestFlight hazir: yapim', yapim)


if __name__ == '__main__':
    try:
        {'anahtar': anahtar, 'kontrol': kontrol, 'bekle': bekle}[sys.argv[1]](*sys.argv[2:])
    except RuntimeError as h:
        dur(str(h))
