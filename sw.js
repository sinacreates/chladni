// Offline cache: network first (so updates arrive), cached copy when offline.
const V='chladni-v2', FILES=['./','index.html','manifest.json','icon.png','icon-192.png','icon-512.png'];
self.addEventListener('install',e=>{e.waitUntil(caches.open(V).then(c=>c.addAll(FILES)).then(()=>self.skipWaiting()));});
self.addEventListener('activate',e=>{e.waitUntil(caches.keys().then(ks=>Promise.all(ks.filter(k=>k!==V).map(k=>caches.delete(k)))).then(()=>self.clients.claim()));});
self.addEventListener('fetch',e=>{
  if(e.request.method!=='GET') return;
  e.respondWith(fetch(e.request).then(r=>{const c=r.clone(); caches.open(V).then(x=>x.put(e.request,c)).catch(()=>{}); return r;}).catch(()=>caches.match(e.request).then(m=>m||caches.match('index.html'))));
});
