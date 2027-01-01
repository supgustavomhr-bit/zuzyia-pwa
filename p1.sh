#!/usr/bin/env bash
set -e
mkdir -p scripts public/icons src/types src/lib src/components src/pages

cat <<'__EOF__' > .gitignore
node_modules
dist
.env
__EOF__

cat <<'__EOF__' > package.json
{
  "name": "zuzyia-pwa",
  "private": true,
  "version": "1.0.0",
  "type": "module",
  "scripts": {
    "icons": "node scripts/generate-icons.mjs",
    "dev": "vite",
    "build": "tsc && vite build",
    "preview": "vite preview"
  },
  "dependencies": {
    "@supabase/supabase-js": "^2.49.1",
    "lucide-react": "^0.475.0",
    "react": "^18.3.1",
    "react-dom": "^18.3.1"
  },
  "devDependencies": {
    "@resvg/resvg-js": "^2.6.2",
    "@types/react": "^18.3.18",
    "@types/react-dom": "^18.3.1",
    "@vitejs/plugin-react": "^4.3.4",
    "autoprefixer": "^10.4.20",
    "postcss": "^10.4.20",
    "tailwindcss": "^3.4.17",
    "typescript": "^5.7.3",
    "vite": "^6.1.0"
  }
}
__EOF__

cat <<'__EOF__' > tsconfig.json
{
  "compilerOptions": {
    "target": "ES2020",
    "useDefineForClassFields": true,
    "lib": ["ES2020", "DOM", "DOM.Iterable"],
    "module": "ESNext",
    "skipLibCheck": true,
    "moduleResolution": "bundler",
    "allowImportingTsExtensions": true,
    "resolveJsonModule": true,
    "isolatedModules": true,
    "noEmit": true,
    "jsx": "react-jsx",
    "strict": true
  },
  "include": ["src"]
}
__EOF__

cat <<'__EOF__' > vite.config.ts
import { defineConfig } from "vite";
import react from "@vitejs/plugin-react";
export default defineConfig({ plugins: [react()] });
__EOF__

cat <<'__EOF__' > tailwind.config.js
export default {
  content: ["./index.html", "./src/**/*.{js,ts,jsx,tsx}"],
  theme: {
    extend: {
      colors: {
        zuzy: { yellow: "#FFD600", black: "#000000", card: "#141416", elevated: "#1C1C1F", border: "#2A2A2E" }
      }
    }
  },
  plugins: []
};
__EOF__

cat <<'__EOF__' > postcss.config.js
export default { plugins: { tailwindcss: {}, autoprefixer: {} } };
__EOF__

cat <<'__EOF__' > index.html
<!doctype html>
<html lang="pt-BR" class="dark">
  <head>
    <meta charset="UTF-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no, viewport-fit=cover" />
    <title>ZuzyIA — Simulador de Vendas e Web Push</title>
    <link rel="manifest" href="/manifest.json" />
    <meta name="theme-color" content="#000000" />
    <meta name="apple-mobile-web-app-capable" content="yes" />
    <meta name="apple-mobile-web-app-status-bar-style" content="black-translucent" />
    <meta name="apple-mobile-web-app-title" content="ZuzyIA" />
    <meta name="format-detection" content="telephone=no" />
    <link rel="icon" type="image/svg+xml" href="/logo.svg" />
    <link rel="apple-touch-icon" sizes="180x180" href="/icons/icon-180.png" />
  </head>
  <body class="bg-black text-white antialiased selection:bg-[#FFD600] selection:text-black">
    <div id="root"></div>
    <script type="module" src="/src/main.tsx"></script>
  </body>
</html>
__EOF__

cat <<'__EOF__' > public/logo.svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512" width="512" height="512">
  <rect width="512" height="512" fill="#FFD600" />
  <path d="M 136 132 L 372 132 L 266 238 L 332 238 L 194 340 L 380 340 L 380 388 L 130 388 L 238 276 L 174 276 L 274 182 L 136 182 Z" fill="#0A0A0A" stroke="#0A0A0A" stroke-width="26" stroke-linejoin="round" stroke-linecap="round" />
</svg>
__EOF__

cat <<'__EOF__' > public/manifest.json
{
  "id": "/",
  "name": "ZuzyIA",
  "short_name": "ZuzyIA",
  "description": "Simulador de vendas e testes reais de notificações Web Push para iPhone.",
  "start_url": "/",
  "scope": "/",
  "display": "standalone",
  "background_color": "#000000",
  "theme_color": "#000000",
  "lang": "pt-BR",
  "icons": [
    { "src": "/icons/icon-192.png", "sizes": "192x192", "type": "image/png", "purpose": "any" },
    { "src": "/icons/icon-512.png", "sizes": "512x512", "type": "image/png", "purpose": "any" },
    { "src": "/icons/icon-512.png", "sizes": "512x512", "type": "image/png", "purpose": "maskable" }
  ]
}
__EOF__

cat <<'__EOF__' > public/sw.js
const CACHE_NAME = "zuzyia-v1";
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
      if (r.ok && r.type === "basic") { const c = r.clone(); caches.open(CACHE_NAME).then((ca) => ca.put(e.request, c)); }
      return r;
    }).catch(() => caches.match(e.request).then((c) => c || caches.match("/")))
  );
});
self.addEventListener("push", (e) => {
  let d = {};
  try { d = e.data ? e.data.json() : {}; } catch { d = { body: e.data ? e.data.text() : "Nova venda simulada." }; }
  const rt = d.title || "[SIMULAÇÃO] Venda Aprovada!";
  const title = rt.toLowerCase().includes("simula") ? rt : `[SIMULAÇÃO] ${rt}`;
  const rb = d.body || "Disparo de teste via ZuzyIA.";
  const body = rb.toLowerCase().includes("simula") ? rb : `${rb} • Simulação`;
  e.waitUntil(self.registration.showNotification(title, {
    body, icon: d.icon || "/icons/icon-192.png", badge: d.badge || "/icons/badge-96.png",
    tag: d.tag || `zuzyia-${Date.now()}`, renotify: true, vibrate: [120, 60, 120],
    data: { url: d.url || "/", isSimulation: true, saleId: d.saleId || null }
  }));
});
self.addEventListener("notificationclick", (e) => {
  e.notification.close();
  const target = (e.notification.data && e.notification.data.url) || "/";
  e.waitUntil(self.clients.matchAll({ type: "window", includeUncontrolled: true }).then((cs) => {
    for (const c of cs) { if ("focus" in c) { c.focus(); return "navigate" in c ? c.navigate(target) : c; } }
    if (self.clients.openWindow) return self.clients.openWindow(target);
  }));
});
__EOF__

cat <<'__EOF__' > scripts/generate-icons.mjs
import fs from "node:fs";
import path from "node:path";
import { Resvg } from "@resvg/resvg-js";
const svg = fs.readFileSync(path.resolve("public/logo.svg"), "utf-8");
const outDir = path.resolve("public/icons");
fs.mkdirSync(outDir, { recursive: true });
for (const size of [96, 180, 192, 512]) {
  const png = new Resvg(svg, { fitTo: { mode: "width", value: size } }).render().asPng();
  fs.writeFileSync(path.join(outDir, size === 96 ? "badge-96.png" : `icon-${size}.png`), png);
}
console.log("Icones gerados!");
__EOF__

cat <<'__EOF__' > src/vite-env.d.ts
/// <reference types="vite/client" />
__EOF__

cat <<'__EOF__' > src/index.css
@tailwind base;
@tailwind components;
@tailwind utilities;
:root { color-scheme: dark; }
html, body { background: #000; color: #fff; overscroll-behavior-y: contain; -webkit-tap-highlight-color: transparent; font-family: -apple-system, BlinkMacSystemFont, "SF Pro Display", sans-serif; }
.safe-top { padding-top: max(14px, env(safe-area-inset-top)); }
.safe-bottom { padding-bottom: max(12px, env(safe-area-inset-bottom)); }
.pb-tabbar { padding-bottom: calc(88px + env(safe-area-inset-bottom)); }
__EOF__

cat <<'__EOF__' > src/main.tsx
import React from "react";
import ReactDOM from "react-dom/client";
import App from "./App";
import "./index.css";
ReactDOM.createRoot(document.getElementById("root")!).render(<React.StrictMode><App /></React.StrictMode>);
__EOF__
