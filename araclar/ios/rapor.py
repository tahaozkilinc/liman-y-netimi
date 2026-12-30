"""Bir .ips cokme raporunun ozetini yazar: neden ve coken is parcaciginin cagri yigini."""
import json
import sys

m = open(sys.argv[1], encoding='utf-8').read().split('\n', 1)[1]
r = json.loads(m)
print(r.get('exception'), r.get('termination'), r.get('asi'))
t = r['threads'][r.get('faultingThread', 0)]
print('is parcacigi', t.get('name') or t.get('queue'))
for f in t['frames'][:30]:
    print('  ', r['usedImages'][f['imageIndex']].get('name'), f.get('symbol', hex(f['imageOffset'])))
