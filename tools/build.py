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
<meta name="apple-mobile-web-app-title" content="Tank War">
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
 'ios-safari':['1. Tippe unten auf <b>Teilen</b> <svg viewBox=\"0 0 24 24\" width=\"20\" height=\"20\" style=\"vertical-align:-4px\" fill=\"none\" stroke=\"#5aa9ff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M12 3v12M8 7l4-4 4 4\"/><path d=\"M6 11H5v10h14V11h-1\"/></svg><br>2. Wähle <b>„Zum Home-Bildschirm“</b> (evtl. etwas nach unten wischen)<br>3. Tippe auf <b>„Hinzufügen“</b>','Apple erlaubt kein automatisches Hinzufügen – es sind aber nur drei Tipper.'],
 'ios-chrome':['Tippe in der Adressleiste rechts auf <b>Teilen</b> <svg viewBox=\"0 0 24 24\" width=\"20\" height=\"20\" style=\"vertical-align:-4px\" fill=\"none\" stroke=\"#5aa9ff\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M12 3v12M8 7l4-4 4 4\"/><path d=\"M6 11H5v10h14V11h-1\"/></svg>, dann auf <b>„Zum Home-Bildschirm“</b>.','Klappt das nicht, öffne die Seite in Safari – das geht immer.'],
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
if(!standalone&&btns){const b=document.createElement('button');b.id='appbtn';b.textContent='App installieren';btns.prepend(b);
  b.onclick=()=>{if(deferred){deferred.prompt();deferred.userChoice.finally(()=>{deferred=null});return}
    document.getElementById('instb').innerHTML=T[key][0];document.getElementById('instn').textContent=T[key][1];box.hidden=false};
  addEventListener('appinstalled',()=>b.remove())}
addEventListener('beforeinstallprompt',e=>{e.preventDefault();deferred=e});}
</script>
"""

tail = INSTALL + '''<style>#upd{position:fixed;left:50%;top:max(10px,env(safe-area-inset-top));transform:translateX(-50%);z-index:28}
#updb{background:#ffb27a;color:#2b211c;font-weight:700;box-shadow:0 6px 24px #000a;animation:updp 1.2s ease-in-out infinite}
@keyframes updp{50%{transform:scale(1.06)}}
#ver{position:fixed;right:max(8px,env(safe-area-inset-right));top:max(6px,env(safe-area-inset-top));z-index:27;font:12px/1 Rubik,system-ui,sans-serif;
 color:#f6ead6;background:#0008;border:0;border-radius:9px;padding:6px 9px;opacity:.75;cursor:pointer;box-shadow:none;min-height:0}
#ver[hidden]{display:none}
#ver.new{background:#ffb27a;color:#2b211c;opacity:1;font-weight:700}</style>
<div id="upd" hidden><button id="updb">🔄 Neue Version da – hier tippen zum Aktualisieren</button></div>
<button id="ver" title="Version – tippen zum Prüfen"></button>
<script>
{const BUILD=__BUILD__,upd=document.getElementById('upd'),ver=document.getElementById('ver');
const nice=b=>{const m=/^(\\d{4})(\\d\\d)(\\d\\d)-(\\d\\d)(\\d\\d)/.exec(b||'');return m?m[3]+'.'+m[2]+'. '+m[4]+':'+m[5]:b};
let latest=null,busy=false;const show=()=>{const nw=latest&&latest!==BUILD;upd.hidden=!nw;ver.classList.toggle('new',!!nw);
  ver.textContent=nw?'🔄 Neu: '+nice(latest)+' – tippen':'Version '+nice(BUILD)};
let reg=null;if('serviceWorker' in navigator)navigator.serviceWorker.register('sw.js').then(r=>reg=r).catch(()=>{});
const check=()=>{if(busy)return Promise.resolve();busy=true;try{reg&&reg.update().catch(()=>{})}catch(e){}
  return fetch('version.txt?nc='+Date.now(),{cache:'no-store'}).then(r=>r.ok?r.text():null).then(t=>{t=t&&t.trim();if(t&&/^\\d{8}-\\d{6}$/.test(t)&&t>BUILD)latest=t;show()}).catch(()=>{}).finally(()=>busy=false)};
const go=()=>{ver.textContent='⏳ Lade neue Version …';upd.hidden=true;
  fetch('index.html?nc='+Date.now(),{cache:'no-store'}).catch(()=>{}).finally(()=>{location.replace(location.pathname+'?v='+(latest||Date.now()))})};
document.getElementById('updb').onclick=go;
ver.onclick=()=>{if(latest&&latest!==BUILD)return go();ver.textContent='⏳ Prüfe …';check().then(()=>{if(!(latest&&latest!==BUILD)){ver.textContent='✓ Neueste Version ('+nice(BUILD)+')';setTimeout(show,2500)}})};
if(/[?&]v=/.test(location.search))try{history.replaceState(null,'',location.pathname)}catch(e){}
show();document.addEventListener('visibilitychange',()=>{if(!document.hidden)check()});addEventListener('online',check);addEventListener('focus',check);
setInterval(check,2*60*1000);setTimeout(check,1500);
const mn=document.getElementById('menu');setInterval(()=>{const sk=document.getElementById('skm'),h=!!(mn&&(mn.hidden||mn.dataset.v!=='main'||(sk&&!sk.hidden)))&&!ver.classList.contains('new');if(ver.hidden!==h)ver.hidden=h},400);}
</script>
</body>'''.replace('__BUILD__', json.dumps(build))
assert html.count('</body>') == 1
html = html.replace('</body>', tail)
open(os.path.join(root, 'index.html'), 'w', encoding='utf-8').write(html)
open(os.path.join(root, 'version.txt'), 'w').write(build + '\n')

core = ['./', 'index.html', 'manifest.webmanifest', 'fonts/fonts.css', 'icon-180.png', 'icon-192.png', 'icon-512.png', 'peerjs.min.js'] + \
       ['fonts/' + f for f in sorted(os.listdir(os.path.join(root, 'fonts'))) if f.endswith('.woff2')]
sw = '''// Offline-Speicher fuer Tank War. Wird von tools/build.py erzeugt.
const C='qs-__BUILD__',CORE=__CORE__;
self.addEventListener('install',e=>{e.waitUntil(caches.open(C).then(c=>c.addAll(CORE)));self.skipWaiting()});
self.addEventListener('activate',e=>{e.waitUntil(caches.keys().then(ks=>Promise.all(ks.filter(k=>k!==C).map(k=>caches.delete(k)))).then(()=>self.clients.claim()))});
const timeout=(p,ms)=>Promise.race([p,new Promise((_,rej)=>setTimeout(()=>rej('timeout'),ms))]);
self.addEventListener('fetch',e=>{const r=e.request,u=new URL(r.url);if(r.method!=='GET'||u.origin!==location.origin)return;
  if(u.pathname.endsWith('version.txt'))return;
  if(r.mode==='navigate'||u.pathname.endsWith('.html')||u.pathname.endsWith('/')){
    e.respondWith(timeout(fetch(u.origin+u.pathname+'?nc='+Date.now(),{cache:'no-store'}),4000).then(res=>{if(res.ok){const cp=res.clone();caches.open(C).then(c=>c.put('index.html',cp))}return res})
      .catch(()=>caches.match('index.html').then(m=>m||caches.match('./'))));return}
  e.respondWith(caches.match(r).then(m=>m||fetch(r).then(res=>{if(res.ok){const cp=res.clone();caches.open(C).then(c=>c.put(r,cp))}return res})));
});
// Einladung per Web-Push: immer eine Mitteilung zeigen (Safari verlangt das), Tippen oeffnet das Spiel
self.addEventListener('push',e=>{let d={};try{d=e.data?e.data.json():{}}catch(x){}
  const n=String(d.n||'Ein Freund').replace(/[<>]/g,'').slice(0,12);
  e.waitUntil(self.registration.showNotification('Tank War',{body:n+' l\u00e4dt dich ein'+(d.md?' ('+String(d.md).slice(0,12)+')':'')+'! Tippe, um mitzuspielen.',
    icon:'icon-192.png',badge:'icon-192.png',tag:'tw-inv',renotify:true,data:{ts:d.ts||Date.now()}}))});
self.addEventListener('notificationclick',e=>{e.notification.close();
  e.waitUntil(self.clients.matchAll({type:'window',includeUncontrolled:true}).then(cs=>{const c=cs.find(c=>'focus' in c);
    if(c){c.postMessage({t:'inv'});return c.focus()}return self.clients.openWindow('./')}))});
'''.replace('__BUILD__', build).replace('__CORE__', json.dumps(core))
open(os.path.join(root, 'sw.js'), 'w').write(sw)
print('Build', build)
