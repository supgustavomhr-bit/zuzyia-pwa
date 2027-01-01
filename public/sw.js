const CACHE_NAME = "zuzyia-v2";
const APP_SHELL = ["/", "/manifest.json", "/logo.svg", "/icons/icon-192.png", "/icons/icon-512.png"];

self.addEventListener("install", (e) => {
  e.waitUntil(caches.open(CACHE_NAME).then((c) => c.addAll(APP_SHELL)).catch(() => {}));
  self.skipWaiting();
});

self.addEventListener("activate", (e) => {
  e.waitUntil(caches.keys().then((ks) => Promise.all(ks.filter((k) => k !== CACHE_NAME).map((k) => caches.delete(k)))));
  self.clients.claim();
});

self.addEventListener("fetch", (e) => {
  if (e.request.method !== "GET") return;
  const u = new URL(e.request.url);
  if (u.origin !== self.location.origin) return;
  e.respondWith(
    fetch(e.request).then((r) => {
      if (r.ok && r.type === "basic") {
        const c = r.clone();
        caches.open(CACHE_NAME).then((ca) => ca.put(e.request, c));
      }
      return r;
    }).catch(() => caches.match(e.request).then((c) => c || caches.match("/")))
  );
});

self.addEventListener("push", (e) => {
  let d = {};

  try {
    d = e.data ? e.data.json() : {};
  } catch {
    d = { body: e.data ? e.data.text() : "Nova venda de teste." };
  }

  const title = String(d.title || "Venda aprovada!")
    .replace(/^\[(SIMULAÇÃO|TESTE)\]\s*/gi, "")
    .replace(/\s*\(Teste\)$/i, "");

  const body = String(d.body || "Notificação ZuzyIA.")
    .replace(/\s*•\s*Simulação$/i, "");

  e.waitUntil(self.registration.showNotification(title, {
    body,
    icon: d.icon || "/icons/icon-192.png",
    badge: d.badge || "/icons/badge-96.png",
    tag: d.tag || `zuzyia-${Date.now()}`,
    renotify: true,
    vibrate: [120, 60, 120],
    data: {
      url: d.url || "/",
      isSimulation: true,
      saleId: d.saleId || null
    }
  }));
});

self.addEventListener("notificationclick", (e) => {
  e.notification.close();
  const target = (e.notification.data && e.notification.data.url) || "/";
  e.waitUntil(self.clients.matchAll({
    type: "window",
    includeUncontrolled: true
  }).then((cs) => {
    for (const c of cs) {
      if ("focus" in c) {
        c.focus();
        return "navigate" in c ? c.navigate(target) : c;
      }
    }
    if (self.clients.openWindow) return self.clients.openWindow(target);
  }));
});
