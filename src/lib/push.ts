import { supabase } from "./supabase";

export const VAPID_PUBLIC_KEY = (import.meta.env.VITE_VAPID_PUBLIC_KEY as string) || "";

let sessionTask: Promise<void> | null = null;

async function ensureSession() {
  if (!sessionTask) {
    sessionTask = (async () => {
      const { data, error } = await supabase.auth.getSession();
      if (error) throw error;
      if (!data.session) {
        const { error: authError } = await supabase.auth.signInAnonymously();
        if (authError) throw authError;
      }
    })().finally(() => { sessionTask = null; });
  }
  await sessionTask;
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
  const ua = navigator.userAgent || "";
  return /iPad|iPhone|iPod/.test(ua) ||
    (navigator.platform === "MacIntel" && navigator.maxTouchPoints > 1);
}

export function isStandalonePWA(): boolean {
  const nav = window.navigator as Navigator & { standalone?: boolean };
  return nav.standalone === true ||
    window.matchMedia("(display-mode: standalone)").matches;
}

export function getNotificationPermissionSafe(): NotificationPermission | "unsupported" {
  if (typeof window === "undefined" || !("Notification" in window)) return "unsupported";
  return Notification.permission;
}

function urlBase64ToUint8Array(b: string): Uint8Array {
  const pad = "=".repeat((4 - (b.length % 4)) % 4);
  const raw = atob((b + pad).replace(/-/g, "+").replace(/_/g, "/"));
  const out = new Uint8Array(raw.length);
  for (let i = 0; i < raw.length; i++) out[i] = raw.charCodeAt(i);
  return out;
}

function abToB64Url(buf: ArrayBuffer | null): string {
  if (!buf) return "";
  const bytes = new Uint8Array(buf);
  let bin = "";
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
  if (!("Notification" in window)) throw new Error("Notificações não suportadas.");
  if (!("serviceWorker" in navigator) || !("PushManager" in window)) throw new Error("PushManager indisponível.");
  if (!VAPID_PUBLIC_KEY) throw new Error("VAPID não configurada.");

  const permission = await Notification.requestPermission();
  if (permission !== "granted") throw new Error("Permissão não concedida.");

  await registerServiceWorker();
  const reg = await navigator.serviceWorker.ready;
  let sub = await reg.pushManager.getSubscription();

  if (!sub) {
    sub = await reg.pushManager.subscribe({
      userVisibleOnly: true,
      applicationServerKey: urlBase64ToUint8Array(VAPID_PUBLIC_KEY) as unknown as BufferSource
    });
  }

  await ensureSession();

  const p256dh = abToB64Url(sub.getKey("p256dh"));
  const auth = abToB64Url(sub.getKey("auth"));

  if (!p256dh || !auth) throw new Error("Falha ao ler chaves da inscrição.");

  const { data, error } = await supabase.from("push_subscriptions").upsert({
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
      title: "[SIMULAÇÃO] " + (input.title || "Notificação de teste"),
      body: "[TESTE] " + (input.body || "Venda fictícia — ambiente de demonstração.")
    }
  });

  if (error) throw new Error(error.message);
  if (data && data.ok === false) throw new Error(data.error || "Falha no envio.");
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
      swState = reg.active ? "active" : reg.installing ? "installing" : reg.waiting ? "waiting" : "desconhecido";
      currentSub = await reg.pushManager.getSubscription().catch(() => null);
    }
  }

  let vapidValid = false;

  try {
    if (VAPID_PUBLIC_KEY) {
      const b = urlBase64ToUint8Array(VAPID_PUBLIC_KEY);
      vapidValid = b.length === 65 && b[0] === 0x04;
    }
  } catch {
    vapidValid = false;
  }

  const t0 = performance.now();
  let dbConnected = false;
  let activeSubscriptionsInDb = 0;
  let edgeOk = false;
  let edgeMessage = "Não testado";

  try {
    await ensureSession();

    const { error: dbErr, count } = await supabase
      .from("push_subscriptions")
      .select("id", { count: "exact", head: true })
      .eq("is_active", true);

    dbConnected = !dbErr;
    activeSubscriptionsInDb = count ?? 0;
  } catch {
    dbConnected = false;
  }

  const dbLatencyMs = Math.round(performance.now() - t0);

  try {
    await ensureSession();

    const { data, error } = await supabase.functions.invoke("send-push", {
      body: { ping: true }
    });

    if (!error && data?.ok) {
      edgeOk = true;
      edgeMessage = "Conectada";
    } else {
      edgeMessage = error?.message || data?.error || "Erro";
    }
  } catch (e) {
    edgeMessage = e instanceof Error ? e.message : "Inacessível";
  }

  return {
    ios,
    standalone,
    swSupported,
    swState,
    swScope,
    pushSupported,
    permission,
    hasBrowserSub: Boolean(currentSub),
    endpointHost: currentSub ? new URL(currentSub.endpoint).host : null,
    vapidValid,
    dbConnected,
    dbLatencyMs,
    activeSubscriptionsInDb,
    edgeOk,
    edgeMessage
  };
}
