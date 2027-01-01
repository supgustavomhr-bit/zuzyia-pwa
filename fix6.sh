#!/usr/bin/env bash
set -e

cat <<'__EOF__' > src/App.tsx
import { useCallback, useEffect, useState } from "react";
import type { NotificationConfig, NotificationSchedule, PushLog, PushSubscriptionRecord, Sale, SaleStatus, TabKey } from "./types";
import { supabase, isSupabaseEnvConfigured } from "./lib/supabase";
import { enableWebPushOnDevice, registerServiceWorker, sendRealWebPush } from "./lib/push";
import { generateRandomTestSale } from "./lib/format";
import { ZuzyLogo } from "./components/ZuzyLogo";
import { BottomNav } from "./components/BottomNav";
import { DashboardPage } from "./pages/DashboardPage";
import { SalesPage } from "./pages/SalesPage";
import { NotificationsPage } from "./pages/NotificationsPage";
import { SettingsPage } from "./pages/SettingsPage";

const DEFAULT_CONFIG: NotificationConfig = {
  id: 1, platform_name: "ZuzyIA Pay", simulation_prefix: "[SIMULAÇÃO]", default_title: "Venda Aprovada!",
  min_amount: 47, max_amount: 497, default_interval_minutes: 5, default_burst_count: 3, auto_create_sale: true, updated_at: new Date().toISOString()
};
const TAB_TITLES: Record<TabKey, string> = { dashboard: "Dashboard", sales: "Vendas Simuladas", notifications: "Notificações Push", settings: "Configurações" };

export function App() {
  const [activeTab, setActiveTab] = useState<TabKey>("dashboard");
  const [sales, setSales] = useState<Sale[]>([]);
  const [schedules, setSchedules] = useState<NotificationSchedule[]>([]);
  const [pushLogs, setPushLogs] = useState<PushLog[]>([]);
  const [subscriptions, setSubscriptions] = useState<PushSubscriptionRecord[]>([]);
  const [config, setConfig] = useState<NotificationConfig>(DEFAULT_CONFIG);
  const [loading, setLoading] = useState(true);
  const [toast, setToast] = useState<{ msg: string; type: "ok" | "err" } | null>(null);

  const showToast = useCallback((msg: string, type: "ok" | "err" = "ok") => {
    setToast({ msg, type });
    setTimeout(() => setToast((c) => (c?.msg === msg ? null : c)), 4500);
  }, []);

  const fetchAllData = useCallback(async () => {
    if (!isSupabaseEnvConfigured) { setLoading(false); return; }
    const [sR, scR, lR, subR, cR] = await Promise.all([
      supabase.from("sales").select("*").order("sale_date", { ascending: false }).limit(200),
      supabase.from("notification_schedules").select("*").order("created_at", { ascending: false }).limit(50),
      supabase.from("push_logs").select("*").order("created_at", { ascending: false }).limit(50),
      supabase.from("push_subscriptions").select("*").order("created_at", { ascending: false }),
      supabase.from("notification_configs").select("*").eq("id", 1).maybeSingle()
    ]);
    if (sR.data) setSales(sR.data as Sale[]);
    if (scR.data) setSchedules(scR.data as NotificationSchedule[]);
    if (lR.data) setPushLogs(lR.data as PushLog[]);
    if (subR.data) setSubscriptions(subR.data as PushSubscriptionRecord[]);
    if (cR.data) setConfig(cR.data as NotificationConfig);
    setLoading(false);
  }, []);

  useEffect(() => { registerServiceWorker().catch(() => {}); fetchAllData(); }, [fetchAllData]);

  async function handleActivatePush() {
    try { await enableWebPushOnDevice(); await fetchAllData(); showToast("Web Push ativado e salvo no Supabase!", "ok"); }
    catch (err) { showToast(err instanceof Error ? err.message : "Erro ao ativar notificações.", "err"); }
  }

  async function handleCreateSale(payload: { product_name: string; buyer_name: string; amount: number; sale_date: string; status: SaleStatus }, notifyPush: boolean) {
    const { data, error } = await supabase.from("sales").insert({ ...payload, is_test: true }).select().single();
    if (error) { showToast(`Erro: ${error.message}`, "err"); throw error; }
    const created = data as Sale;
    setSales((prev) => [created, ...prev]);
    if (notifyPush) {
      try {
        const res = await sendRealWebPush({ title: config.default_title, productName: created.product_name, buyerName: created.buyer_name, amount: created.amount, saleId: created.id });
        await fetchAllData();
        showToast(`Venda salva e push enviado (${res.sent} dispositivo(s)).`, "ok");
      } catch (err) { showToast(`Venda salva, mas push falhou: ${err instanceof Error ? err.message : "erro"}`, "err"); }
    } else showToast("Venda simulada cadastrada.", "ok");
  }

  async function handleUpdateSale(id: string, payload: { product_name: string; buyer_name: string; amount: number; sale_date: string; status: SaleStatus }) {
    const { data, error } = await supabase.from("sales").update(payload).eq("id", id).select().single();
    if (error) { showToast(error.message, "err"); throw error; }
    setSales((prev) => prev.map((s) => (s.id === id ? (data as Sale) : s)));
    showToast("Venda atualizada.", "ok");
  }

  async function handleDeleteSale(id: string) {
    const { error } = await supabase.from("sales").delete().eq("id", id);
    if (error) { showToast(error.message, "err"); return; }
    setSales((prev) => prev.filter((s) => s.id !== id));
    showToast("Venda excluída.", "ok");
  }

  async function handleSendPushForSale(sale: Sale) {
    try {
      const res = await sendRealWebPush({ title: config.default_title, productName: sale.product_name, buyerName: sale.buyer_name, amount: sale.amount, saleId: sale.id });
      await fetchAllData();
      showToast(`Push enviado (${res.sent} dispositivo(s)).`, "ok");
    } catch (err) { showToast(err instanceof Error ? err.message : "Erro no push.", "err"); }
  }

  async function handleSendTestPush(input: { title: string; productName: string; buyerName: string; amount: number }) {
    try { const res = await sendRealWebPush(input); await fetchAllData(); showToast(`Push entregue (${res.sent} dispositivo(s)).`, "ok"); }
    catch (err) { showToast(err instanceof Error ? err.message : "Falha no envio.", "err"); }
  }

  async function handleSaveConfig(patch: Partial<NotificationConfig>) {
    const { data, error } = await supabase.from("notification_configs").upsert({ id: 1, ...config, ...patch, updated_at: new Date().toISOString() }).select().single();
    if (error) { showToast(error.message, "err"); return; }
    setConfig(data as NotificationConfig);
    showToast("Configurações salvas.", "ok");
  }

  async function handleCreateSchedule(input: { title: string; product_name: string; buyer_name: string | null; amount: number | null; use_random_values: boolean; interval_minutes: number; total_runs: number; delay_minutes: number; auto_create_sale: boolean }) {
    const { error } = await supabase.from("notification_schedules").insert({
      title: input.title, product_name: input.product_name, buyer_name: input.buyer_name, amount: input.amount,
      use_random_values: input.use_random_values, interval_minutes: input.interval_minutes, total_runs: input.total_runs,
      completed_runs: 0, next_run_at: new Date(Date.now() + input.delay_minutes * 60_000).toISOString(), auto_create_sale: input.auto_create_sale, status: "active"
    });
    if (error) { showToast(error.message, "err"); return; }
    await fetchAllData();
    showToast("Agendamento criado!", "ok");
  }

  async function handleToggleScheduleStatus(sc: NotificationSchedule) {
    const { error } = await supabase.from("notification_schedules").update({ status: sc.status === "active" ? "paused" : "active" }).eq("id", sc.id);
    if (error) { showToast(error.message, "err"); return; }
    await fetchAllData();
  }

  async function handleDeleteSchedule(id: string) {
    const { error } = await supabase.from("notification_schedules").delete().eq("id", id);
    if (error) { showToast(error.message, "err"); return; }
    setSchedules((prev) => prev.filter((s) => s.id !== id));
    showToast("Agendamento removido.", "ok");
  }

  async function handleDeleteSubscription(id: string) {
    const { error } = await supabase.from("push_subscriptions").delete().eq("id", id);
    if (error) { showToast(error.message, "err"); return; }
    setSubscriptions((prev) => prev.filter((s) => s.id !== id));
    showToast("Dispositivo removido.", "ok");
  }

  return (
    <div className="min-h-screen bg-black text-white flex flex-col">
      <header className="sticky top-0 z-30 bg-black/85 backdrop-blur-xl border-b border-zuzy-border/70 safe-top">
        <div className="max-w-xl mx-auto px-4 pb-3 flex items-center justify-between">
          <div className="flex items-center gap-3">
            <ZuzyLogo size={38} />
            <div><h1 className="text-base font-extrabold tracking-tight text-white leading-tight">Zuzy<span className="text-[#FFD600]">IA</span></h1><p className="text-[11px] text-zinc-400">{TAB_TITLES[activeTab]}</p></div>
          </div>
          <span className="text-[10px] font-bold px-2.5 py-1 rounded-full bg-zuzy-card border border-zuzy-border text-[#FFD600]">PWA iOS PUSH</span>
        </div>
      </header>
      {toast && (
        <div className="fixed top-20 inset-x-4 z-50 max-w-md mx-auto">
          <div className={`px-4 py-3 rounded-2xl border text-xs font-semibold shadow-2xl backdrop-blur-lg ${toast.type === "ok" ? "bg-[#141416]/95 border-[#FFD600]/50 text-[#FFD600]" : "bg-red-950/95 border-red-500/50 text-red-200"}`}>{toast.msg}</div>
        </div>
      )}
      <main className="flex-1 max-w-xl w-full mx-auto px-4 pt-4 pb-tabbar">
        {!isSupabaseEnvConfigured ? (
          <div className="bg-zuzy-card border border-[#FFD600]/40 rounded-2xl p-5 text-sm space-y-2"><p className="font-bold text-[#FFD600]">Configure as variáveis de ambiente</p><p className="text-xs text-zinc-300">Defina VITE_SUPABASE_URL, VITE_SUPABASE_ANON_KEY e VITE_VAPID_PUBLIC_KEY na Vercel.</p></div>
        ) : loading ? (
          <div className="space-y-3 animate-pulse"><div className="h-44 rounded-3xl bg-zuzy-card" /><div className="h-40 rounded-2xl bg-zuzy-card" /></div>
        ) : (
          <>
            {activeTab === "dashboard" && <DashboardPage sales={sales} pushLogs={pushLogs} onQuickTestSaleAndPush={() => handleCreateSale(generateRandomTestSale(config.min_amount, config.max_amount), true)} onNavigate={setActiveTab} />}
            {activeTab === "sales" && <SalesPage sales={sales} onCreateSale={handleCreateSale} onUpdateSale={handleUpdateSale} onDeleteSale={handleDeleteSale} onGenerateTestSale={() => handleCreateSale(generateRandomTestSale(config.min_amount, config.max_amount), true)} onSendPushForSale={handleSendPushForSale} />}
            {activeTab === "notifications" && <NotificationsPage config={config} schedules={schedules} pushLogs={pushLogs} onActivatePush={handleActivatePush} onSendTestPush={handleSendTestPush} onSaveConfig={handleSaveConfig} onCreateSchedule={handleCreateSchedule} onToggleScheduleStatus={handleToggleScheduleStatus} onDeleteSchedule={handleDeleteSchedule} onRefreshAll={fetchAllData} onNotifyToast={showToast} />}
            {activeTab === "settings" && <SettingsPage config={config} subscriptions={subscriptions} onSaveConfig={handleSaveConfig} onDeleteSubscription={handleDeleteSubscription} onActivatePush={handleActivatePush} onRefreshAll={fetchAllData} onNotifyToast={showToast} />}
          </>
        )}
      </main>
      <BottomNav activeTab={activeTab} onChange={setActiveTab} />
    </div>
  );
}
export default App;
__EOF__
