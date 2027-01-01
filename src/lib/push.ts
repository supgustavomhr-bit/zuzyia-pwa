import { supabase } from "./supabase";
export const VAPID_PUBLIC_KEY = (import.meta.env.VITE_VAPID_PUBLIC_KEY as string) || "";
export function getOrCreateDeviceId(): string {
  const key = "zuzyia_device_id"; let id = localStorage.getItem(key);
  if (!id) { id = crypto.randomUUID(); localStorage.setItem(key, id); }
  return id;
}
export function isIOSDevice(): boolean {
  const ua = navigator.userAgent || "";
  return /iPad|iPhone|iPod/.test(ua) || (navigator.platform === "MacIntel" && navigator.maxTouchPoints > 1);
}
export function isStandalonePWA(): boolean {
  const nav = window.navigator as Navigator & { standalone?: boolean };
  return nav.standalone === true || window.matchMedia("(display-mode: standalone)").matches;
}
export function getNotificationPermissionSafe(): NotificationPermission | "unsupported" {
  if (typeof window === "undefined" || !("Notification" in window)) return "unsupported";
  return Notification.permission;
}
function urlBase64ToUint8Array(b: string): Uint8Array {
  const pad = "=".repeat((4 - (b.length % 4)) % 4);
  const raw = atob((b + pad).replace(/-/g, "+").replace(/_/g, "/"));
  const out = new Uint8Array(raw.length);
  for (let i = 0; i < raw.length; ++i) out[i] = raw.charCodeAt(i);
  return out;
}
function abToB64Url(buf: ArrayBuffer | null): string {
  if (!buf) return "";
  const bytes = new Uint8Array(buf); let bin = "";
  for (let i = 0; i < bytes.byteLength; i++) bin += String.fromCharCode(bytes[i]);
  return btoa(bin).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}
export async function registerServiceWorker() {
  if (!("serviceWorker" in navigator)) return null;
  return navigator.serviceWorker.register("/sw.js", { scope: "/" });
}
export function detectDeviceLabel(): string {
  const ua = navigator.userAgent;
  if (/iPhone/.test(ua)) return "iPhone (PWA Safari)";
  if (/iPad/.test(ua)) return "iPad (PWA Safari)";
  if (/Android/.test(ua)) return "Android PWA";
  return "Dispositivo Web";
}
export async function enableWebPushOnDevice(customLabel?: string) {
  if (!("Notification" in window)) throw new Error(isIOSDevice() && !isStandalonePWA() ? "Instale o app na Tela de Início pelo Safari antes de ativar." : "Notificações não suportadas.");
  if (!("serviceWorker" in navigator) || !("PushManager" in window)) throw new Error("PushManager indisponível.");
  if (!VAPID_PUBLIC_KEY) throw new Error("VITE_VAPID_PUBLIC_KEY não configurada.");
  const permission = await Notification.requestPermission();
  if (permission !== "granted") throw new Error(permission === "denied" ? "Permissão negada em Ajustes > Notificações." : "Permissão não concedida.");
  await registerServiceWorker();
  const reg = await navigator.serviceWorker.ready;
  let sub = await reg.pushManager.getSubscription();
  if (!sub) sub = await reg.pushManager.subscribe({ userVisibleOnly: true, applicationServerKey: urlBase64ToUint8Array(VAPID_PUBLIC_KEY) as unknown as BufferSource });
  const p256dh = abToB64Url(sub.getKey("p256dh")), auth = abToB64Url(sub.getKey("auth"));
  if (!p256dh || !auth) throw new Error("Falha ao ler chaves da inscrição.");
  const { data, error } = await supabase.from("push_subscriptions").upsert({
    device_id: getOrCreateDeviceId(), device_label: customLabel || detectDeviceLabel(), endpoint: sub.endpoint,
    p256dh, auth, user_agent: navigator.userAgent, platform: navigator.platform || "unknown", is_standalone: isStandalonePWA(), is_active: true
  }, { onConflict: "endpoint" }).select().single();
  if (error) throw new Error(error.message);
  return { permission, subscription: sub, record: data };
}
export async function getCurrentPushSubscription() {
  if (!("serviceWorker" in navigator) || !("PushManager" in window)) return null;
  const reg = await navigator.serviceWorker.getRegistration();
  return reg ? reg.pushManager.getSubscription() : null;
}
export async function sendRealWebPush(input: { title?: string; body?: string; productName?: string; buyerName?: string; amount?: number; saleId?: string; subscriptionId?: string; tag?: string }) {
  const { data, error } = await supabase.functions.invoke("send-push", { body: input });
  if (error) throw new Error(error.message);
  if (data && data.ok === false && data.error) throw new Error(data.error);
  return data;
}
export async function runDiagnosticCheck() {
  const ios = isIOSDevice(), standalone = isStandalonePWA(), swSupported = "serviceWorker" in navigator, pushSupported = "PushManager" in window, permission = getNotificationPermissionSafe();
  let swState = "não registrado", swScope = "-", currentSub: PushSubscription | null = null;
  if (swSupported) {
    const reg = await navigator.serviceWorker.getRegistration();
    if (reg) {
      swScope = reg.scope;
      swState = reg.active ? "active" : reg.installing ? "installing" : reg.waiting ? "waiting" : "desconhecido";
      currentSub = await reg.pushManager.getSubscription().catch(() => null);
    }
  }
  let vapidValid = false;
  try { if (VAPID_PUBLIC_KEY) { const b = urlBase64ToUint8Array(VAPID_PUBLIC_KEY); vapidValid = b.length === 65 && b[0] === 0x04; } } catch { vapidValid = false; }
  const t0 = performance.now();
  const { error: dbErr, count } = await supabase.from("push_subscriptions").select("id", { count: "exact", head: true }).eq("is_active", true);
  const dbLatencyMs = Math.round(performance.now() - t0);
  let edgeOk = false, edgeMessage = "Não testado";
  try {
    const { data, error } = await supabase.functions.invoke("send-push", { body: { ping: true } });
    if (!error && data?.ok) { edgeOk = true; edgeMessage = "Conectada (VAPID pronto)"; } else edgeMessage = error?.message || data?.error || "Erro";
  } catch (e) { edgeMessage = e instanceof Error ? e.message : "Inacessível"; }
  return { ios, standalone, swSupported, swState, swScope, pushSupported, permission, hasBrowserSub: Boolean(currentSub), endpointHost: currentSub ? new URL(currentSub.endpoint).host : null, vapidValid, dbConnected: !dbErr, dbLatencyMs, activeSubscriptionsInDb: count ?? 0, edgeOk, edgeMessage };
}
