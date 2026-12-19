// Offline-Speicher fuer Tank War. Wird von tools/build.py erzeugt.
const C='qs-20261219-003355',CORE=["./", "index.html", "manifest.webmanifest", "fonts/fonts.css", "icon-180.png", "icon-192.png", "icon-512.png", "peerjs.min.js", "fonts/bungee-latin-ext.woff2", "fonts/bungee-latin.woff2", "fonts/rubik-latin-ext.woff2", "fonts/rubik-latin.woff2"];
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
  e.waitUntil(self.registration.showNotification('Tank War',{body:n+' lädt dich ein'+(d.md?' ('+String(d.md).slice(0,12)+')':'')+'! Tippe, um mitzuspielen.',
    icon:'icon-192.png',badge:'icon-192.png',tag:'tw-inv',renotify:true,data:{ts:d.ts||Date.now()}}))});
self.addEventListener('notificationclick',e=>{e.notification.close();
  e.waitUntil(self.clients.matchAll({type:'window',includeUncontrolled:true}).then(cs=>{const c=cs.find(c=>'focus' in c);
    if(c){c.postMessage({t:'inv'});return c.focus()}return self.clients.openWindow('./')}))});
