"""App Store ekran goruntuleri (iPhone 6,9 inc, 1320x2868). Kareler cek.sh ile alinir.

Kullanim: python3 araclar/magaza/goruntu.py KARE_KLASORU
Yazilar magaza/metin.json icindeki "goruntu" listesinden gelir; cikti magaza/goruntu/<dil>/1..7.jpg
"""
import json
import os
import subprocess
import sys
import tempfile

KOK = os.path.abspath(os.path.join(os.path.dirname(__file__), '../..'))
FONT = os.path.join(KOK, 'assets/fontlar/RobotoCondensed-Bold.ttf')
RENK = [('#0a3f86', '#1fa3e0'), ('#8a2d0c', '#f08a35'), ('#0d4a55', '#23b3a6'), ('#111c4a', '#3f5fd0'),
        ('#0d5138', '#35b56e'), ('#0b5a78', '#38c6d6'), ('#6b1f1a', '#e05a3c')]


def sayfa(yazi, kare, i):
    a, b = RENK[i]
    return f'''<!doctype html><meta charset="utf8"><style>
@font-face{{font-family:O;src:url("file://{FONT}")}}*{{margin:0;box-sizing:border-box}}
body{{width:1320px;height:2868px;overflow:hidden;background:linear-gradient(170deg,{a},{b});font-family:O;font-weight:700}}
.y{{position:absolute;left:70px;right:70px;top:70px;height:360px;display:flex;align-items:center;justify-content:center;
text-align:center;color:#fff;font-size:138px;line-height:1.08;text-wrap:balance;text-shadow:0 6px 24px rgba(0,0,0,.35)}}
.t{{position:absolute;left:119px;top:470px;width:1082px;height:2329px;border-radius:104px;background:#0b1118;padding:18px;
box-shadow:0 40px 90px rgba(0,0,0,.45),0 0 0 3px rgba(255,255,255,.22)}}
.t img{{width:1046px;height:2293px;object-fit:cover;object-position:top;border-radius:88px;display:block}}
</style><div class="y"><span>{yazi}</span></div><div class="t"><img src="file://{kare}"></div>'''


def main():
    kare = os.path.abspath(sys.argv[1])
    diller = json.load(open(os.path.join(KOK, 'magaza/metin.json')))['diller']
    with tempfile.TemporaryDirectory() as g:
        l = []
        for d, m in diller.items():
            cik = os.path.join(KOK, 'magaza/goruntu', d)
            os.makedirs(cik, exist_ok=True)
            for i, y in enumerate(m['goruntu']):
                h = os.path.join(g, f'{d}{i}.html')
                open(h, 'w').write(sayfa(y, f'{kare}/{d[:2]}_{i+1}.png', i))
                l.append([h, os.path.join(cik, f'{i+1}.jpg')])
        js = '''const {chromium}=require('playwright');(async()=>{const b=await chromium.launch();
const p=await b.newPage({viewport:{width:1320,height:2868}});
for(const [h,c] of %s){await p.goto('file://'+h);await p.evaluate(()=>document.fonts.ready);
await p.evaluate(()=>{const s=document.querySelector('.y span'),k=s.parentElement;let n=138;while((s.offsetHeight>k.clientHeight||s.offsetWidth>k.clientWidth)&&n>70)k.style.fontSize=(n-=4)+'px'});
await p.screenshot({path:c,type:'jpeg',quality:90});}await b.close();})()''' % json.dumps(l)
        subprocess.run(['node', '-e', js], check=True)


if __name__ == '__main__':
    main()
