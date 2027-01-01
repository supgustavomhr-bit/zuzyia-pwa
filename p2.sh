#!/usr/bin/env bash
set -e

cat <<'__EOF__' > src/types/index.ts
export type TabKey = "dashboard" | "sales" | "notifications" | "settings";
export type SaleStatus = "aprovada" | "pendente" | "em_analise" | "cancelada";
export interface Sale { id: string; product_name: string; buyer_name: string; amount: number; sale_date: string; status: SaleStatus; is_test: boolean; created_at: string; }
export interface PushSubscriptionRecord { id: string; device_id: string; device_label: string; endpoint: string; p256dh: string; auth: string; user_agent: string | null; platform: string | null; is_standalone: boolean; is_active: boolean; last_used_at: string | null; created_at: string; }
export interface NotificationConfig { id: number; platform_name: string; simulation_prefix: string; default_title: string; min_amount: number; max_amount: number; default_interval_minutes: number; default_burst_count: number; auto_create_sale: boolean; updated_at: string; }
export interface NotificationSchedule { id: string; title: string; product_name: string; buyer_name: string | null; amount: number | null; use_random_values: boolean; interval_minutes: number; total_runs: number; completed_runs: number; next_run_at: string; auto_create_sale: boolean; status: "active" | "paused" | "completed" | "cancelled"; created_at: string; }
export interface PushLog { id: string; subscription_id: string | null; sale_id: string | null; schedule_id: string | null; title: string; body: string; amount: number | null; endpoint_host: string | null; http_status: number | null; success: boolean; error_message: string | null; is_simulation: boolean; created_at: string; }
__EOF__

cat <<'__EOF__' > src/lib/format.ts
export function formatBRL(v: number): string { return Number(v || 0).toLocaleString("pt-BR", { style: "currency", currency: "BRL" }); }
export function formatDateTime(iso: string): string { return new Date(iso).toLocaleString("pt-BR", { day: "2-digit", month: "2-digit", hour: "2-digit", minute: "2-digit" }); }
export const SAMPLE_PRODUCTS = ["Mentoria Escala Digital 2.0", "Curso Tráfego Lucrativo PRO", "Combo Templates ZuzyIA", "Assinatura Clube VIP Anual", "E-book Funil de Conversão", "Workshop Automação com IA"];
export const SAMPLE_BUYERS = ["Lucas Ferreira", "Mariana Costa", "Rafael Oliveira", "Camila Almeida", "Gabriel Souza", "Beatriz Lima", "Thiago Santos", "Juliana Rocha"];
export function generateRandomTestSale(min = 47, max = 497) {
  const low = Math.min(min, max), high = Math.max(min, max);
  return {
    product_name: SAMPLE_PRODUCTS[Math.floor(Math.random() * SAMPLE_PRODUCTS.length)],
    buyer_name: SAMPLE_BUYERS[Math.floor(Math.random() * SAMPLE_BUYERS.length)],
    amount: Math.round((low + Math.random() * (high - low)) * 100) / 100,
    sale_date: new Date().toISOString(), status: "aprovada" as const, is_test: true
  };
}
__EOF__

cat <<'__EOF__' > src/lib/supabase.ts
import { createClient } from "@supabase/supabase-js";
const u = import.meta.env.VITE_SUPABASE_URL as string;
const k = import.meta.env.VITE_SUPABASE_ANON_KEY as string;
export const isSupabaseEnvConfigured = Boolean(u && k);
export const supabase = createClient(u || "https://placeholder.supabase.co", k || "placeholder-key");
__EOF__

cat <<'__EOF__' > src/lib/push.ts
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
__EOF__

cat <<'__EOF__' > src/components/ZuzyLogo.tsx
import React from "react";
export const ZuzyLogo: React.FC<{ size?: number; className?: string }> = ({ size = 40, className = "" }) => (
  <svg width={size} height={size} viewBox="0 0 512 512" fill="none" xmlns="http://www.w3.org/2000/svg" className={`rounded-[22%] shadow-lg shadow-[#FFD600]/15 shrink-0 ${className}`}>
    <rect width="512" height="512" rx="112" fill="#FFD600" />
    <path d="M 136 132 L 372 132 L 266 238 L 332 238 L 194 340 L 380 340 L 380 388 L 130 388 L 238 276 L 174 276 L 274 182 L 136 182 Z" fill="#0A0A0A" stroke="#0A0A0A" strokeWidth="26" strokeLinejoin="round" strokeLinecap="round" />
  </svg>
);
__EOF__

cat <<'__EOF__' > src/components/BottomNav.tsx
import React from "react";
import { LayoutDashboard, ShoppingBag, Bell, Settings } from "lucide-react";
import type { TabKey } from "../types";
const ITEMS: { key: TabKey; label: string; icon: React.ComponentType<{ className?: string }> }[] = [
  { key: "dashboard", label: "Dashboard", icon: LayoutDashboard },
  { key: "sales", label: "Vendas", icon: ShoppingBag },
  { key: "notifications", label: "Notificações", icon: Bell },
  { key: "settings", label: "Configurações", icon: Settings }
];
export const BottomNav: React.FC<{ activeTab: TabKey; onChange: (tab: TabKey) => void }> = ({ activeTab, onChange }) => (
  <nav className="fixed bottom-0 inset-x-0 z-40 bg-[#0C0C0E]/90 backdrop-blur-xl border-t border-zuzy-border safe-bottom">
    <div className="max-w-xl mx-auto grid grid-cols-4 h-16 px-2">
      {ITEMS.map((item) => {
        const Icon = item.icon, active = activeTab === item.key;
        return (
          <button key={item.key} type="button" onClick={() => onChange(item.key)} className={`flex flex-col items-center justify-center gap-1 rounded-xl transition-colors active:scale-95 ${active ? "text-[#FFD600]" : "text-zinc-400"}`}>
            <Icon className={`w-5 h-5 ${active ? "stroke-[2.4]" : "stroke-[1.8]"}`} />
            <span className={`text-[11px] leading-none ${active ? "font-semibold" : "font-medium"}`}>{item.label}</span>
          </button>
        );
      })}
    </div>
  </nav>
);
__EOF__

cat <<'__EOF__' > src/components/PerformanceChart.tsx
import React, { useMemo, useState } from "react";
import type { Sale } from "../types";
import { formatBRL } from "../lib/format";
export const PerformanceChart: React.FC<{ sales: Sale[]; days: number }> = ({ sales, days }) => {
  const [selectedIndex, setSelectedIndex] = useState<number | null>(null);
  const series = useMemo(() => {
    const now = new Date();
    return Array.from({ length: days }, (_, idx) => {
      const i = days - 1 - idx;
      const d = new Date(now); d.setHours(0, 0, 0, 0); d.setDate(d.getDate() - i);
      const next = new Date(d); next.setDate(next.getDate() + 1);
      const ds = sales.filter((s) => s.status !== "cancelada" && new Date(s.sale_date) >= d && new Date(s.sale_date) < next);
      return {
        label: d.toLocaleDateString("pt-BR", { day: "2-digit", month: "2-digit" }),
        fullDate: d.toLocaleDateString("pt-BR", { weekday: "short", day: "2-digit", month: "short" }),
        total: ds.reduce((a, s) => a + Number(s.amount), 0), count: ds.length
      };
    });
  }, [sales, days]);
  const maxVal = Math.max(...series.map((b) => b.total), 100);
  const active = selectedIndex !== null ? series[selectedIndex] : series[series.length - 1];
  const w = 340, h = 140, px = 12, py = 16;
  const pts = series.map((b, i) => ({ x: series.length === 1 ? w / 2 : px + (i / (series.length - 1)) * (w - px * 2), y: h - py - (b.total / maxVal) * (h - py * 2), ...b }));
  const line = pts.map((p, i) => `${i === 0 ? "M" : "L"} ${p.x.toFixed(1)} ${p.y.toFixed(1)}`).join(" ");
  const area = pts.length ? `${line} L ${pts[pts.length - 1].x.toFixed(1)} ${h - py} L ${pts[0].x.toFixed(1)} ${h - py} Z` : "";
  return (
    <div className="bg-zuzy-card border border-zuzy-border rounded-2xl p-4">
      <div className="flex items-start justify-between mb-3">
        <div><p className="text-xs text-zinc-400">Desempenho Simulado ({days}d)</p><p className="text-lg font-bold text-white mt-0.5">{active ? formatBRL(active.total) : formatBRL(0)}</p></div>
        {active && <span className="text-[11px] font-medium px-2.5 py-1 rounded-full bg-[#FFD600]/15 text-[#FFD600]">{active.fullDate} • {active.count} venda(s)</span>}
      </div>
      <svg viewBox={`0 0 ${w} ${h}`} className="w-full h-36 overflow-visible">
        <defs><linearGradient id="zuzyArea" x1="0" y1="0" x2="0" y2="1"><stop offset="0%" stopColor="#FFD600" stopOpacity="0.35" /><stop offset="100%" stopColor="#FFD600" stopOpacity="0" /></linearGradient></defs>
        {[0.25, 0.5, 0.75].map((r) => <line key={r} x1={px} x2={w - px} y1={h - py - r * (h - py * 2)} y2={h - py - r * (h - py * 2)} stroke="#2A2A2E" strokeDasharray="3 4" />)}
        {area && <path d={area} fill="url(#zuzyArea)" />}
        {line && <path d={line} fill="none" stroke="#FFD600" strokeWidth="3" strokeLinecap="round" strokeLinejoin="round" />}
        {pts.map((p, i) => {
          const sel = selectedIndex === i || (selectedIndex === null && i === pts.length - 1);
          return <g key={p.label + i} onClick={() => setSelectedIndex(i)}><circle cx={p.x} cy={p.y} r="16" fill="transparent" /><circle cx={p.x} cy={p.y} r={sel ? 5 : 3.2} fill={sel ? "#FFD600" : "#141416"} stroke="#FFD600" strokeWidth="2.2" /></g>;
        })}
      </svg>
      <div className="flex justify-between text-[10px] text-zinc-500 mt-1 px-1"><span>{series[0]?.label}</span><span>{series[Math.floor(series.length / 2)]?.label}</span><span>{series[series.length - 1]?.label}</span></div>
    </div>
  );
};
__EOF__

cat <<'__EOF__' > src/components/SaleModal.tsx
import React, { useEffect, useState } from "react";
import { X, BellRing } from "lucide-react";
import type { Sale, SaleStatus } from "../types";

interface Props {
  open: boolean;
  editingSale: Sale | null;
  onClose: () => void;
  onSave: (payload: { product_name: string; buyer_name: string; amount: number; sale_date: string; status: SaleStatus }, notifyPush: boolean) => Promise<void>;
}

function toLocalInputValue(iso?: string): string {
  const d = iso ? new Date(iso) : new Date();
  const local = new Date(d.getTime() - d.getTimezoneOffset() * 60_000);
  return local.toISOString().slice(0, 16);
}

export const SaleModal: React.FC<Props> = ({ open, editingSale, onClose, onSave }) => {
  const [productName, setProductName] = useState("");
  const [buyerName, setBuyerName] = useState("");
  const [amount, setAmount] = useState("197.00");
  const [saleDate, setSaleDate] = useState(toLocalInputValue());
  const [status, setStatus] = useState<SaleStatus>("aprovada");
  const [notifyPush, setNotifyPush] = useState(true);
  const [saving, setSaving] = useState(false);

  useEffect(() => {
    if (editingSale) {
      setProductName(editingSale.product_name);
      setBuyerName(editingSale.buyer_name);
      setAmount(String(editingSale.amount));
      setSaleDate(toLocalInputValue(editingSale.sale_date));
      setStatus(editingSale.status);
      setNotifyPush(false);
    } else {
      setProductName("");
      setBuyerName("");
      setAmount("197.00");
      setSaleDate(toLocalInputValue());
      setStatus("aprovada");
      setNotifyPush(true);
    }
  }, [editingSale, open]);

  if (!open) return null;

  async function handleSubmit(e: React.FormEvent) {
    e.preventDefault();
    const numericAmount = parseFloat(amount.replace(",", "."));
    if (!productName.trim() || !buyerName.trim() || Number.isNaN(numericAmount) || numericAmount < 0) return;
    setSaving(true);
    try {
      await onSave({ product_name: productName.trim(), buyer_name: buyerName.trim(), amount: numericAmount, sale_date: new Date(saleDate).toISOString(), status }, notifyPush);
      onClose();
    } finally { setSaving(false); }
  }

  return (
    <div className="fixed inset-0 z-50 bg-black/80 backdrop-blur-sm flex items-end sm:items-center justify-center p-0 sm:p-4">
      <div className="w-full max-w-lg bg-[#141416] border-t sm:border border-zuzy-border rounded-t-3xl sm:rounded-3xl p-5 safe-bottom">
        <div className="flex items-center justify-between mb-4">
          <h2 className="text-lg font-bold text-white">{editingSale ? "Editar Venda Simulada" : "Nova Venda Simulada"}</h2>
          <button type="button" onClick={onClose} className="w-9 h-9 rounded-full bg-zuzy-elevated flex items-center justify-center text-zinc-400 hover:text-white"><X className="w-5 h-5" /></button>
        </div>
        <form onSubmit={handleSubmit} className="space-y-3.5">
          <div>
            <label className="block text-xs text-zinc-400 mb-1">Produto</label>
            <input type="text" required value={productName} onChange={(e) => setProductName(e.target.value)} placeholder="Ex: Mentoria Escala PRO" className="w-full bg-zuzy-elevated border border-zuzy-border rounded-xl px-3.5 py-3 text-sm text-white focus:outline-none focus:border-[#FFD600]" />
          </div>
          <div>
            <label className="block text-xs text-zinc-400 mb-1">Comprador fictício</label>
            <input type="text" required value={buyerName} onChange={(e) => setBuyerName(e.target.value)} placeholder="Ex: Lucas Ferreira" className="w-full bg-zuzy-elevated border border-zuzy-border rounded-xl px-3.5 py-3 text-sm text-white focus:outline-none focus:border-[#FFD600]" />
          </div>
          <div className="grid grid-cols-2 gap-3">
            <div>
              <label className="block text-xs text-zinc-400 mb-1">Valor (R$)</label>
              <input type="number" step="0.01" min="0" required value={amount} onChange={(e) => setAmount(e.target.value)} className="w-full bg-zuzy-elevated border border-zuzy-border rounded-xl px-3.5 py-3 text-sm text-white focus:outline-none focus:border-[#FFD600]" />
            </div>
            <div>
              <label className="block text-xs text-zinc-400 mb-1">Status</label>
              <select value={status} onChange={(e) => setStatus(e.target.value as SaleStatus)} className="w-full bg-zuzy-elevated border border-zuzy-border rounded-xl px-3 py-3 text-sm text-white focus:outline-none focus:border-[#FFD600]">
                <option value="aprovada">Aprovada</option>
                <option value="pendente">Pix Pendente</option>
                <option value="em_analise">Em Análise</option>
                <option value="cancelada">Cancelada</option>
              </select>
            </div>
          </div>
          <div>
            <label className="block text-xs text-zinc-400 mb-1">Data e hora</label>
            <input type="datetime-local" required value={saleDate} onChange={(e) => setSaleDate(e.target.value)} className="w-full bg-zuzy-elevated border border-zuzy-border rounded-xl px-3.5 py-3 text-sm text-white focus:outline-none focus:border-[#FFD600]" />
          </div>
          {!editingSale && (
            <label className="flex items-center justify-between bg-zuzy-elevated border border-zuzy-border rounded-xl px-3.5 py-3 cursor-pointer">
              <div className="flex items-center gap-2.5">
                <BellRing className="w-4 h-4 text-[#FFD600]" />
                <div>
                  <p className="text-sm font-medium text-white">Disparar Web Push ao salvar</p>
                  <p className="text-[11px] text-zinc-400">Envia notificação simulada real</p>
                </div>
              </div>
              <input type="checkbox" checked={notifyPush} onChange={(e) => setNotifyPush(e.target.checked)} className="w-5 h-5 accent-[#FFD600]" />
            </label>
          )}
          <div className="pt-2 flex gap-2.5">
            <button type="button" onClick={onClose} className="flex-1 py-3.5 rounded-xl bg-zuzy-elevated text-zinc-300 font-semibold text-sm active:scale-95 transition">Cancelar</button>
            <button type="submit" disabled={saving} className="flex-1 py-3.5 rounded-xl bg-[#FFD600] text-black font-bold text-sm active:scale-95 transition disabled:opacity-50">{saving ? "Salvando..." : editingSale ? "Atualizar" : "Cadastrar Venda"}</button>
          </div>
        </form>
      </div>
    </div>
  );
};
__EOF__
