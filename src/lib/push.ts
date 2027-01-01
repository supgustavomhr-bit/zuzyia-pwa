import { supabase } from "./supabase";

export const VAPID_PUBLIC_KEY = (import.meta.env.VITE_VAPID_PUBLIC_KEY as string) || "";

let loginTask: Promise<string> | null = null;

async function ensureSession(): Promise<string> {
  if (!loginTask) {
    loginTask = (async () => {
      const { data, error } = await supabase.auth.getSession();
      if (error) throw error;
      if (data.session) return data.session.user.id;
      const result = await supabase.auth.signInAnonymously();
      if (result.error) throw result.error;
      if (!result.data.user) throw new Error("Falha na autenticação.");
      return result.data.user.id;
    })().finally(() => { loginTask = null; });
  }
  return loginTask;
}

export function getOrCreateDeviceId(): string {
  const key = "zuzyia_device_id";
  let id = localStorage.getItem(key);
  if (!id) {
    id = crypto.randomUUID();
    localStorage.setItem(key, id);
  }
  return id;
}

export function isIOSDevice(): boolean {
  return /iPad|iPhone|iPod/.test(navigator.userAgent) ||
    (navigator.platform === "MacIntel" && navigator.maxTouchPoints > 1);
}

export function isStandalonePWA(): boolean {
  const nav = navigator as Navigator & { standalone?: boolean };
  return nav.standalone === true ||
    window.matchMedia("(display-mode: standalone)").matches;
}

export function getNotificationPermissionSafe(): NotificationPermission | "unsupported" {
  return "Notification" in window ? Notification.permission : "unsupported";
}

function urlBase64ToUint8Array(b: string): Uint8Array {
  const pad = "=".repeat((4 - b.length % 4) % 4);
  const raw = atob((b + pad).replace(/-/g, "+").replace(/_/g, "/"));
  return Uint8Array.from(raw, c => c.charCodeAt(0));
}

function abToB64Url(buf: ArrayBuffer | null): string {
  if (!buf) return "";
  return btoa(String.fromCharCode(...new Uint8Array(buf)))
    .replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

export async function registerServiceWorker() {
  if (!("serviceWorker" in navigator)) return null;
  return navigator.serviceWorker.register("/sw.js", { scope: "/" });
}

export function detectDeviceLabel(): string {
  if (/iPhone/.test(navigator.userAgent)) return "iPhone (PWA Safari)";
  if (/iPad/.test(navigator.userAgent)) return "iPad (PWA Safari)";
  if (/Android/.test(navigator.userAgent)) return "Android PWA";
  return "Dispositivo Web";
}

export async function enableWebPushOnDevice(customLabel?: string) {
  if (!("Notification" in window)) throw new Error("Abra o app pela tela inicial.");
  if (!("serviceWorker" in navigator) || !("PushManager" in window)) {
    throw new Error("Push indisponível.");
  }
  if (!VAPID_PUBLIC_KEY) throw new Error("VAPID não configurada.");

  const permission = await Notification.requestPermission();
  if (permission !== "granted") throw new Error("Permissão não concedida.");

  await registerServiceWorker();
  const reg = await navigator.serviceWorker.ready;
  let sub = await reg.pushManager.getSubscription();

  if (sub && sub.options.applicationServerKey &&
      abToB64Url(sub.options.applicationServerKey) !== VAPID_PUBLIC_KEY.replace(/=+$/, "")) {
    await sub.unsubscribe();
    sub = null;
  }

  if (!sub) {
    sub = await reg.pushManager.subscribe({
      userVisibleOnly: true,
      applicationServerKey: urlBase64ToUint8Array(VAPID_PUBLIC_KEY) as unknown as BufferSource
    });
  }

  const userId = await ensureSession();
  const p256dh = abToB64Url(sub.getKey("p256dh"));
  const auth = abToB64Url(sub.getKey("auth"));

  if (!p256dh || !auth) throw new Error("Falha nas chaves do dispositivo.");

  const { data, error } = await supabase.from("push_subscriptions").upsert({
    user_id: userId,
    device_id: getOrCreateDeviceId(),
    device_label: customLabel || detectDeviceLabel(),
    endpoint: sub.endpoint,
    p256dh,
    auth,
    user_agent: navigator.userAgent,
    platform: navigator.platform || "unknown",
    is_standalone: isStandalonePWA(),
    is_active: true
  }, { onConflict: "endpoint" }).select().single();

  if (error) throw new Error(error.message);
  return { permission, subscription: sub, record: data };
}

export async function getCurrentPushSubscription() {
  if (!("serviceWorker" in navigator) || !("PushManager" in window)) return null;
  const reg = await navigator.serviceWorker.getRegistration();
  return reg ? reg.pushManager.getSubscription() : null;
}

export async function sendRealWebPush(input: {
  title?: string;
  body?: string;
  productName?: string;
  buyerName?: string;
  amount?: number;
  saleId?: string;
  subscriptionId?: string;
  tag?: string;
}) {
  await ensureSession();

  const { data, error } = await supabase.functions.invoke("send-push", {
    body: {
      ...input,
      title: "[SIMULAÇÃO] " + (input.title || "Venda de teste"),
      body: "[TESTE] " + (input.body || "Venda fictícia de demonstração.")
    }
  });

  if (error) throw new Error(error.message);
  if (data?.ok === false) throw new Error(data.error || "Falha no envio.");
  return data;
}

export async function runDiagnosticCheck() {
  const ios = isIOSDevice();
  const standalone = isStandalonePWA();
  const swSupported = "serviceWorker" in navigator;
  const pushSupported = "PushManager" in window;
  const permission = getNotificationPermissionSafe();

  let swState = "não registrado";
  let swScope = "-";
  let currentSub: PushSubscription | null = null;

  if (swSupported) {
    const reg = await navigator.serviceWorker.getRegistration();
    if (reg) {
      swScope = reg.scope;
      swState = reg.active ? "active" : "installing";
      currentSub = await reg.pushManager.getSubscription().catch(() => null);
    }
  }

  let vapidValid = false;
  try {
    const b = urlBase64ToUint8Array(VAPID_PUBLIC_KEY);
    vapidValid = b.length === 65 && b[0] === 4;
  } catch {}

  const t0 = performance.now();
  let dbConnected = false;
  let activeSubscriptionsInDb = 0;
  let edgeOk = false;
  let edgeMessage = "Não testado";

  try {
    const userId = await ensureSession();

    const { error, count } = await supabase
      .from("push_subscriptions")
      .select("id", { count: "exact", head: true })
      .eq("user_id", userId)
      .eq("is_active", true);

    dbConnected = !error;
    activeSubscriptionsInDb = count ?? 0;

    const result = await supabase.functions.invoke("send-push", {
      body: { ping: true }
    });

    edgeOk = !result.error && Boolean(result.data?.ok);
    edgeMessage = edgeOk ? "Conectada" : result.error?.message || result.data?.error || "Erro";
  } catch (error) {
    edgeMessage = error instanceof Error ? error.message : "Erro de conexão";
  }

  return {
    ios, standalone, swSupported, swState, swScope,
    pushSupported, permission,
    hasBrowserSub: Boolean(currentSub),
    endpointHost: currentSub ? new URL(currentSub.endpoint).host : null,
    vapidValid, dbConnected,
    dbLatencyMs: Math.round(performance.now() - t0),
    activeSubscriptionsInDb, edgeOk, edgeMessage
  };
}
