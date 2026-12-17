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

INSTALL = r"""<style>#inst[hidden],#upd[hidden]{display:none!important}</style><div id="inst" hidden style="position:fixed;inset:0;z-index:30;background:#000b;display:flex;align-items:center;justify-content:center;padding:16px">
<div style="background:#1b1714;color:#f6ead6;border-radius:18px;max-width:440px;padding:20px 22px;box-shadow:0 20px 60px #000a;font:16px/1.5 Rubik,system-ui,sans-serif">
<h2 style="margin:0 0 6px;font:400 22px/1.2 Bungee,sans-serif;color:#ffb27a">Als App speichern</h2>
<p id="instb" style="margin:0 0 6px"></p><p id="instn" style="margin:0 0 14px;opacity:.7;font-size:14px"></p>
<div style="display:flex;gap:8px;flex-wrap:wrap;justify-content:flex-end"><button id="instfs" hidden>⛶ Vollbild</button><button id="instok">OK</button></div></div></div>
<script>
{const ua=navigator.userAgent,iOS=/iPad|iPhone|iPod/.test(ua)||(/Macintosh/.test(ua)&&navigator.maxTouchPoints>0),android=/Android/.test(ua);
const mm=q=>window.matchMedia&&matchMedia(q).matches,standalone=mm('(display-mode: standalone)')||mm('(display-mode: fullscreen)')||navigator.standalone===true;
const br=iOS?(/CriOS/.test(ua)?'chrome':/FxiOS/.test(ua)?'firefox':/EdgiOS/.test(ua)?'edge':/OPiOS|OPT\//.test(ua)?'opera':/Safari/.test(ua)?'safari':'other')
  :/SamsungBrowser/.test(ua)?'samsung':/Firefox\//.test(ua)?'firefox':/Edg(A|e)?\//.test(ua)?'edge':/OPR\//.test(ua)?'opera':/Chrome\//.test(ua)?'chrome':/Safari\//.test(ua)?'safari':'other';
const T={
 'ios-safari':['Tippe auf <b>Teilen</b> (□ mit Pfeil) und dann auf <b>„Zum Home-Bildschirm“</b> → <b>„Hinzufügen“</b>.',''],
 'ios-chrome':['Tippe in der Adressleiste rechts auf <b>Teilen</b> (□ mit Pfeil), dann auf <b>„Zum Home-Bildschirm“</b>.','Klappt das nicht, öffne die Seite in Safari – das geht immer.'],
 'ios-firefox':['Tippe auf das <b>Menü</b> (☰), dann <b>„Teilen“</b> → <b>„Zum Home-Bildschirm“</b>.','Klappt das nicht, öffne die Seite in Safari – das geht immer.'],
 'ios-edge':['Tippe auf das <b>Menü</b> (…), dann <b>„Teilen“</b> → <b>„Zum Home-Bildschirm“</b>.','Klappt das nicht, öffne die Seite in Safari – das geht immer.'],
 'ios-other':['Öffne das <b>Teilen</b>-Menü und wähle <b>„Zum Home-Bildschirm“</b>.','Am sichersten klappt es in Safari.'],
 'android-firefox':['Tippe auf das <b>Menü</b> (⋮) und dann auf <b>„Installieren“</b> bzw. <b>„Zum Startbildschirm hinzufügen“</b>.',''],
 'android':['Tippe auf das <b>Menü</b> (⋮) und dann auf <b>„App installieren“</b> bzw. <b>„Zum Startbildschirm hinzufügen“</b>.',''],
 'desk-safari':['Mac: Menü <b>„Ablage“</b> → <b>„Zum Dock hinzufügen“</b>.',''],
 'desk-firefox':['Firefox am Computer kann keine Apps speichern – spielen geht hier aber ganz normal.','Als App klappt es mit Chrome oder Edge.'],
 'desk':['Klicke rechts in der Adressleiste auf das <b>Installieren</b>-Symbol oder im Menü auf <b>„App installieren“</b>.','']};
const key=iOS?'ios-'+(T['ios-'+br]?br:'other'):android?(br==='firefox'?'android-firefox':'android'):br==='safari'?'desk-safari':br==='firefox'?'desk-firefox':'desk';
const box=document.getElementById('inst'),fs=document.getElementById('instfs');let deferred=null;
document.getElementById('instok').onclick=()=>box.hidden=true;
if(document.fullscreenEnabled&&!standalone){fs.hidden=false;fs.onclick=()=>{box.hidden=true;document.documentElement.requestFullscreen().catch(()=>{})}}
const btns=document.querySelector('.btns');
if(!standalone&&btns){const b=document.createElement('button');b.id='appbtn';b.textContent='📲 App';btns.prepend(b);
  b.onclick=()=>{if(deferred){deferred.prompt();deferred.userChoice.finally(()=>{deferred=null});return}
    document.getElementById('instb').innerHTML=T[key][0];document.getElementById('instn').textContent=T[key][1];box.hidden=false};
  addEventListener('appinstalled',()=>b.remove())}
addEventListener('beforeinstallprompt',e=>{e.preventDefault();deferred=e});}
</script>
"""

tail = INSTALL + '''<div id="upd" hidden style="position:fixed;left:50%;bottom:max(12px,env(safe-area-inset-bottom));transform:translateX(-50%);z-index:20"><button id="updb" style="background:#ffb27a;box-shadow:0 6px 20px #0008">🔄 Neue Version da – tippen zum Aktualisieren</button></div>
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

core = ['./', 'index.html', 'manifest.webmanifest', 'fonts/fonts.css', 'icon-180.png', 'icon-192.png', 'icon-512.png', 'peerjs.min.js'] + \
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
