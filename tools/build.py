#!/usr/bin/env python3
"""Baut die App-Version (PWA) aus der Spiel-Datei.
Aufruf: python3 tools/build.py <spiel.html>
Schreibt index.html, sw.js und version.txt in den Repo-Ordner."""
import sys, re, os, time, json
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
src = open(sys.argv[1], encoding='utf-8').read()
build = time.strftime('%Y%m%d-%H%M%S')

html = re.sub(r'<link[^>]*fonts\.googleapis[^>]*>', '<link rel="stylesheet" href="fonts/fonts.css">', src)
head = '''<link rel="manifest" href="manifest.webmanifest">
<link rel="apple-touch-icon" href="icon-180.png">
<link rel="icon" href="icon-192.png">
<meta name="apple-mobile-web-app-title" content="Panzer Ayris">
<meta name="apple-mobile-web-app-status-bar-style" content="black-translucent">
<meta name="theme-color" content="#2b211c">
'''
html = html.replace('<title>', head + '<title>', 1)
tail = '''<div id="upd" hidden style="position:fixed;left:50%;bottom:max(12px,env(safe-area-inset-bottom));transform:translateX(-50%);z-index:20"><button id="updb" style="background:#ffb27a;box-shadow:0 6px 20px #0008">🔄 Neue Version da – tippen zum Aktualisieren</button></div>
<script>
{const BUILD=__BUILD__;
if('serviceWorker' in navigator)navigator.serviceWorker.register('sw.js').catch(()=>{});
const upd=document.getElementById('upd');document.getElementById('updb').onclick=()=>location.reload();
const check=()=>{if(!navigator.onLine)return;fetch('version.txt?'+Date.now(),{cache:'no-store'}).then(r=>r.ok?r.text():null).then(t=>{if(t&&t.trim()!==BUILD)upd.hidden=false}).catch(()=>{})};
document.addEventListener('visibilitychange',()=>{if(!document.hidden)check()});addEventListener('online',check);setInterval(check,10*60*1000);setTimeout(check,5000);}
</script>
</body>'''.replace('__BUILD__', json.dumps(build))
assert html.count('</body>') == 1
html = html.replace('</body>', tail)
open(os.path.join(root, 'index.html'), 'w', encoding='utf-8').write(html)
open(os.path.join(root, 'version.txt'), 'w').write(build + '\n')

core = ['./', 'index.html', 'manifest.webmanifest', 'fonts/fonts.css', 'icon-180.png', 'icon-192.png', 'icon-512.png'] + \
       ['fonts/' + f for f in sorted(os.listdir(os.path.join(root, 'fonts'))) if f.endswith('.woff2')]
sw = '''// Offline-Speicher fuer Panzer Ayris. Wird von tools/build.py erzeugt.
const C='qs-__BUILD__',CORE=__CORE__;
self.addEventListener('install',e=>{e.waitUntil(caches.open(C).then(c=>c.addAll(CORE)));self.skipWaiting()});
self.addEventListener('activate',e=>{e.waitUntil(caches.keys().then(ks=>Promise.all(ks.filter(k=>k!==C).map(k=>caches.delete(k)))).then(()=>self.clients.claim()))});
const timeout=(p,ms)=>Promise.race([p,new Promise((_,rej)=>setTimeout(()=>rej('timeout'),ms))]);
self.addEventListener('fetch',e=>{const r=e.request,u=new URL(r.url);if(r.method!=='GET'||u.origin!==location.origin)return;
  if(u.pathname.endsWith('version.txt'))return;
  if(r.mode==='navigate'||u.pathname.endsWith('.html')||u.pathname.endsWith('/')){
    e.respondWith(timeout(fetch(r,{cache:'no-store'}),3500).then(res=>{if(res.ok){const cp=res.clone();caches.open(C).then(c=>c.put('index.html',cp))}return res})
      .catch(()=>caches.match('index.html').then(m=>m||caches.match('./'))));return}
  e.respondWith(caches.match(r).then(m=>m||fetch(r).then(res=>{if(res.ok){const cp=res.clone();caches.open(C).then(c=>c.put(r,cp))}return res})));
});
'''.replace('__BUILD__', build).replace('__CORE__', json.dumps(core))
open(os.path.join(root, 'sw.js'), 'w').write(sw)
print('Build', build)
