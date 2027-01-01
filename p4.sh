#!/usr/bin/env bash
set -e

cat <<'__EOF__' > src/pages/NotificationsPage.tsx
import React, { useEffect, useState } from "react";
import { BellRing, Send, CalendarClock, Sliders, Play, Pause, Trash2, RefreshCw, CheckCircle2, XCircle, AlertTriangle } from "lucide-react";
import type { NotificationConfig, NotificationSchedule, PushLog } from "../types";
import { getNotificationPermissionSafe, isIOSDevice, isStandalonePWA, getCurrentPushSubscription } from "../lib/push";
import { formatBRL, formatDateTime, SAMPLE_PRODUCTS } from "../lib/format";
import { supabase } from "../lib/supabase";

export const NotificationsPage: React.FC<{
  config: NotificationConfig;
  schedules: NotificationSchedule[];
  pushLogs: PushLog[];
  onActivatePush: () => Promise<void>;
  onSendTestPush: (input: { title: string; productName: string; buyerName: string; amount: number }) => Promise<void>;
  onSaveConfig: (patch: Partial<NotificationConfig>) => Promise<void>;
  onCreateSchedule: (input: { title: string; product_name: string; buyer_name: string | null; amount: number | null; use_random_values: boolean; interval_minutes: number; total_runs: number; delay_minutes: number; auto_create_sale: boolean }) => Promise<void>;
  onToggleScheduleStatus: (schedule: NotificationSchedule) => Promise<void>;
  onDeleteSchedule: (id: string) => Promise<void>;
  onRefreshAll: () => Promise<void>;
  onNotifyToast: (msg: string, type?: "ok" | "err") => void;
}> = ({ config, schedules, pushLogs, onActivatePush, onSendTestPush, onSaveConfig, onCreateSchedule, onToggleScheduleStatus, onDeleteSchedule, onRefreshAll, onNotifyToast }) => {
  const [activating, setActivating] = useState(false);
  const [hasSub, setHasSub] = useState(false);
  const [permission, setPermission] = useState(getNotificationPermissionSafe());
  const [testTitle, setTestTitle] = useState(config.default_title || "Venda Aprovada!");
  const [testProduct, setTestProduct] = useState(SAMPLE_PRODUCTS[0]);
  const [testBuyer, setTestBuyer] = useState("Mariana Costa");
  const [testAmount, setTestAmount] = useState("297.00");
  const [sendingTest, setSendingTest] = useState(false);
  const [schedTitle, setSchedTitle] = useState("Nova Comissão Recebida!");
  const [schedProduct, setSchedProduct] = useState("Mentoria Escala Digital 2.0");
  const [schedRandom, setSchedRandom] = useState(true);
  const [schedAmount, setSchedAmount] = useState("197.00");
  const [schedBuyer, setSchedBuyer] = useState("Lucas Ferreira");
  const [schedInterval, setSchedInterval] = useState(String(config.default_interval_minutes || 5));
  const [schedRuns, setSchedRuns] = useState(String(config.default_burst_count || 3));
  const [schedDelay, setSchedDelay] = useState("1");
  const [schedAutoSale, setSchedAutoSale] = useState(config.auto_create_sale);
  const [creatingSched, setCreatingSched] = useState(false);
  const [runningProcessor, setRunningProcessor] = useState(false);
  const [minVal, setMinVal] = useState(String(config.min_amount));
  const [maxVal, setMaxVal] = useState(String(config.max_amount));
  const [defInterval, setDefInterval] = useState(String(config.default_interval_minutes));
  const [defBurst, setDefBurst] = useState(String(config.default_burst_count));
  const [savingCfg, setSavingCfg] = useState(false);

  useEffect(() => {
    setMinVal(String(config.min_amount));
    setMaxVal(String(config.max_amount));
    setDefInterval(String(config.default_interval_minutes));
    setDefBurst(String(config.default_burst_count));
  }, [config]);

  useEffect(() => {
    setPermission(getNotificationPermissionSafe());
    getCurrentPushSubscription().then((s) => setHasSub(Boolean(s)));
  }, [pushLogs.length]);

  const iosNotStandalone = isIOSDevice() && !isStandalonePWA();

  return (
    <div className="space-y-4">
      {iosNotStandalone && (
        <div className="bg-[#FFD600]/10 border border-[#FFD600]/40 rounded-2xl p-4 flex items-start gap-3">
          <AlertTriangle className="w-5 h-5 text-[#FFD600] shrink-0 mt-0.5" />
          <div className="text-xs text-zinc-200 leading-relaxed">
            <p className="font-bold text-[#FFD600]">Instale na Tela de Início do iPhone</p>
            No iOS, Web Push real só funciona após tocar em <span className="font-semibold text-white">Compartilhar → Adicionar à Tela de Início</span> no Safari.
          </div>
        </div>
      )}

      <div className="bg-zuzy-card border border-zuzy-border rounded-2xl p-4 flex items-center justify-between gap-3">
        <div className="flex items-center gap-3">
          <div className="w-10 h-10 rounded-xl bg-[#FFD600]/15 flex items-center justify-center text-[#FFD600]"><BellRing className="w-5 h-5" /></div>
          <div>
            <h3 className="text-sm font-bold text-white">Notificações Web Push</h3>
            <p className="text-xs text-zinc-400">Status: <span className="font-semibold text-white">{permission === "granted" && hasSub ? "Ativo neste dispositivo" : permission === "denied" ? "Bloqueado no sistema" : "Aguardando ativação"}</span></p>
          </div>
        </div>
        <button type="button" disabled={activating} onClick={async () => { setActivating(true); try { await onActivatePush(); setPermission(getNotificationPermissionSafe()); setHasSub(Boolean(await getCurrentPushSubscription())); } finally { setActivating(false); } }} className="px-4 py-2.5 rounded-xl bg-[#FFD600] text-black font-bold text-xs active:scale-95 transition disabled:opacity-50 shrink-0">{activating ? "Ativando..." : hasSub ? "Sincronizar" : "Ativar"}</button>
      </div>

      <form onSubmit={async (e) => { e.preventDefault(); setSendingTest(true); try { await onSendTestPush({ title: testTitle.trim() || "Venda Aprovada!", productName: testProduct.trim() || "Produto Teste", buyerName: testBuyer.trim() || "Comprador Teste", amount: parseFloat(testAmount.replace(",", ".")) || 197 }); } finally { setSendingTest(false); } }} className="bg-zuzy-card border border-zuzy-border rounded-2xl p-4 space-y-3">
        <div className="flex items-center justify-between">
          <div className="flex items-center gap-2"><Send className="w-4 h-4 text-[#FFD600]" /><h3 className="text-sm font-bold text-white">Testar Notificação Agora</h3></div>
          <span className="text-[10px] font-bold px-2 py-0.5 rounded bg-zuzy-elevated text-[#FFD600]">[SIMULAÇÃO]</span>
        </div>
        <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5">
          <div><label className="block text-[11px] text-zinc-400 mb-1">Título</label><input type="text" value={testTitle} onChange={(e) => setTestTitle(e.target.value)} className="w-full bg-zuzy-elevated border border-zuzy-border rounded-xl px-3 py-2.5 text-sm text-white focus:outline-none focus:border-[#FFD600]" /></div>
          <div><label className="block text-[11px] text-zinc-400 mb-1">Valor simulado (R$)</label><input type="number" step="0.01" value={testAmount} onChange={(e) => setTestAmount(e.target.value)} className="w-full bg-zuzy-elevated border border-zuzy-border rounded-xl px-3 py-2.5 text-sm text-white focus:outline-none focus:border-[#FFD600]" /></div>
          <div><label className="block text-[11px] text-zinc-400 mb-1">Produto</label><input type="text" value={testProduct} onChange={(e) => setTestProduct(e.target.value)} className="w-full bg-zuzy-elevated border border-zuzy-border rounded-xl px-3 py-2.5 text-sm text-white focus:outline-none focus:border-[#FFD600]" /></div>
          <div><label className="block text-[11px] text-zinc-400 mb-1">Comprador fictício</label><input type="text" value={testBuyer} onChange={(e) => setTestBuyer(e.target.value)} className="w-full bg-zuzy-elevated border border-zuzy-border rounded-xl px-3 py-2.5 text-sm text-white focus:outline-none focus:border-[#FFD600]" /></div>
        </div>
        <button type="submit" disabled={sendingTest} className="w-full py-3 rounded-xl bg-[#FFD600] text-black font-bold text-sm active:scale-95 transition disabled:opacity-50">{sendingTest ? "Enviando Web Push..." : "Enviar Notificação de Simulação"}</button>
      </form>

      <form onSubmit={async (e) => { e.preventDefault(); setCreatingSched(true); try { await onCreateSchedule({ title: schedTitle.trim() || "Venda Aprovada!", product_name: schedProduct.trim() || "Produto ZuzyIA", buyer_name: schedRandom ? null : schedBuyer.trim() || "Comprador Fictício", amount: schedRandom ? null : parseFloat(schedAmount.replace(",", ".")) || 197, use_random_values: schedRandom, interval_minutes: Math.max(1, parseInt(schedInterval, 10) || 1), total_runs: Math.min(100, Math.max(1, parseInt(schedRuns, 10) || 1)), delay_minutes: Math.max(0, parseInt(schedDelay, 10) || 0), auto_create_sale: schedAutoSale }); } finally { setCreatingSched(false); } }} className="bg-zuzy-card border border-zuzy-border rounded-2xl p-4 space-y-3">
        <div className="flex items-center justify-between">
          <div className="flex items-center gap-2"><CalendarClock className="w-4 h-4 text-[#FFD600]" /><h3 className="text-sm font-bold text-white">Agendar Notificações</h3></div>
          <button type="button" disabled={runningProcessor} onClick={async () => { setRunningProcessor(true); try { const { data, error } = await supabase.functions.invoke("process-schedules", { body: {} }); if (error) throw new Error(error.message); await onRefreshAll(); onNotifyToast(`Fila processada: ${data?.processed ?? 0} executado(s).`, "ok"); } catch (err) { onNotifyToast(err instanceof Error ? err.message : "Erro ao processar.", "err"); } finally { setRunningProcessor(false); } }} className="text-[11px] font-semibold text-[#FFD600] flex items-center gap-1"><RefreshCw className={`w-3 h-3 ${runningProcessor ? "animate-spin" : ""}`} />Executar vencidos</button>
        </div>
        <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5">
          <div><label className="block text-[11px] text-zinc-400 mb-1">Título</label><input type="text" required value={schedTitle} onChange={(e) => setSchedTitle(e.target.value)} className="w-full bg-zuzy-elevated border border-zuzy-border rounded-xl px-3 py-2.5 text-sm text-white focus:outline-none focus:border-[#FFD600]" /></div>
          <div><label className="block text-[11px] text-zinc-400 mb-1">Produto</label><input type="text" required value={schedProduct} onChange={(e) => setSchedProduct(e.target.value)} className="w-full bg-zuzy-elevated border border-zuzy-border rounded-xl px-3 py-2.5 text-sm text-white focus:outline-none focus:border-[#FFD600]" /></div>
        </div>
        <div className="grid grid-cols-3 gap-2">
          <div><label className="block text-[11px] text-zinc-400 mb-1">Iniciar (min)</label><input type="number" min="0" value={schedDelay} onChange={(e) => setSchedDelay(e.target.value)} className="w-full bg-zuzy-elevated border border-zuzy-border rounded-xl px-3 py-2.5 text-sm text-white focus:outline-none focus:border-[#FFD600]" /></div>
          <div><label className="block text-[11px] text-zinc-400 mb-1">Intervalo (min)</label><input type="number" min="1" value={schedInterval} onChange={(e) => setSchedInterval(e.target.value)} className="w-full bg-zuzy-elevated border border-zuzy-border rounded-xl px-3 py-2.5 text-sm text-white focus:outline-none focus:border-[#FFD600]" /></div>
          <div><label className="block text-[11px] text-zinc-400 mb-1">Disparos</label><input type="number" min="1" max="100" value={schedRuns} onChange={(e) => setSchedRuns(e.target.value)} className="w-full bg-zuzy-elevated border border-zuzy-border rounded-xl px-3 py-2.5 text-sm text-white focus:outline-none focus:border-[#FFD600]" /></div>
        </div>
        <label className="flex items-center justify-between bg-zuzy-elevated rounded-xl px-3 py-2.5 cursor-pointer">
          <span className="text-xs text-zinc-200">Valores aleatórios ({formatBRL(config.min_amount)} – {formatBRL(config.max_amount)})</span>
          <input type="checkbox" checked={schedRandom} onChange={(e) => setSchedRandom(e.target.checked)} className="w-4 h-4 accent-[#FFD600]" />
        </label>
        {!schedRandom && (
          <div className="grid grid-cols-2 gap-2.5">
            <div><label className="block text-[11px] text-zinc-400 mb-1">Valor fixo (R$)</label><input type="number" step="0.01" value={schedAmount} onChange={(e) => setSchedAmount(e.target.value)} className="w-full bg-zuzy-elevated border border-zuzy-border rounded-xl px-3 py-2.5 text-sm text-white focus:outline-none focus:border-[#FFD600]" /></div>
            <div><label className="block text-[11px] text-zinc-400 mb-1">Comprador</label><input type="text" value={schedBuyer} onChange={(e) => setSchedBuyer(e.target.value)} className="w-full bg-zuzy-elevated border border-zuzy-border rounded-xl px-3 py-2.5 text-sm text-white focus:outline-none focus:border-[#FFD600]" /></div>
          </div>
        )}
        <label className="flex items-center justify-between bg-zuzy-elevated rounded-xl px-3 py-2.5 cursor-pointer">
          <span className="text-xs text-zinc-200">Registrar venda no Dashboard a cada disparo</span>
          <input type="checkbox" checked={schedAutoSale} onChange={(e) => setSchedAutoSale(e.target.checked)} className="w-4 h-4 accent-[#FFD600]" />
        </label>
        <button type="submit" disabled={creatingSched} className="w-full py-3 rounded-xl bg-zuzy-elevated border border-[#FFD600]/50 text-[#FFD600] font-bold text-sm active:scale-95 transition disabled:opacity-50">{creatingSched ? "Salvando..." : "Criar Agendamento no Backend"}</button>
        {schedules.length > 0 && (
          <div className="pt-2 space-y-2">
            {schedules.map((sc) => (
              <div key={sc.id} className="bg-zuzy-elevated/80 border border-zuzy-border rounded-xl p-3 flex items-center justify-between gap-2">
                <div className="min-w-0">
                  <div className="flex items-center gap-2">
                    <span className={`text-[10px] font-bold px-2 py-0.5 rounded-full ${sc.status === "active" ? "bg-[#FFD600]/20 text-[#FFD600]" : sc.status === "completed" ? "bg-emerald-500/20 text-emerald-400" : "bg-zinc-700 text-zinc-300"}`}>{sc.status === "active" ? "Ativo" : sc.status === "completed" ? "Concluído" : "Pausado"}</span>
                    <span className="text-[11px] text-zinc-400">{sc.completed_runs}/{sc.total_runs} • {sc.interval_minutes}m</span>
                  </div>
                  <p className="text-xs font-semibold text-white truncate mt-1">{sc.product_name}</p>
                  <p className="text-[10px] text-zinc-500">Próximo: {formatDateTime(sc.next_run_at)}</p>
                </div>
                <div className="flex items-center gap-1.5 shrink-0">
                  {sc.status !== "completed" && <button type="button" onClick={() => onToggleScheduleStatus(sc)} className="w-8 h-8 rounded-lg bg-zuzy-card flex items-center justify-center text-[#FFD600]">{sc.status === "active" ? <Pause className="w-4 h-4" /> : <Play className="w-4 h-4" />}</button>}
                  <button type="button" onClick={() => onDeleteSchedule(sc.id)} className="w-8 h-8 rounded-lg bg-red-500/10 flex items-center justify-center text-red-400"><Trash2 className="w-4 h-4" /></button>
                </div>
              </div>
            ))}
          </div>
        )}
      </form>

      <form onSubmit={async (e) => { e.preventDefault(); setSavingCfg(true); try { await onSaveConfig({ min_amount: Math.max(1, parseFloat(minVal.replace(",", ".")) || 47), max_amount: Math.max(1, parseFloat(maxVal.replace(",", ".")) || 497), default_interval_minutes: Math.max(1, parseInt(defInterval, 10) || 5), default_burst_count: Math.min(50, Math.max(1, parseInt(defBurst, 10) || 1)) }); } finally { setSavingCfg(false); } }} className="bg-zuzy-card border border-zuzy-border rounded-2xl p-4 space-y-3">
        <div className="flex items-center gap-2"><Sliders className="w-4 h-4 text-[#FFD600]" /><h3 className="text-sm font-bold text-white">Configurar Valores e Intervalos</h3></div>
        <div className="grid grid-cols-2 gap-2.5">
          <div><label className="block text-[11px] text-zinc-400 mb-1">Valor mínimo (R$)</label><input type="number" step="0.01" value={minVal} onChange={(e) => setMinVal(e.target.value)} className="w-full bg-zuzy-elevated border border-zuzy-border rounded-xl px-3 py-2.5 text-sm text-white focus:outline-none focus:border-[#FFD600]" /></div>
          <div><label className="block text-[11px] text-zinc-400 mb-1">Valor máximo (R$)</label><input type="number" step="0.01" value={maxVal} onChange={(e) => setMaxVal(e.target.value)} className="w-full bg-zuzy-elevated border border-zuzy-border rounded-xl px-3 py-2.5 text-sm text-white focus:outline-none focus:border-[#FFD600]" /></div>
          <div><label className="block text-[11px] text-zinc-400 mb-1">Intervalo padrão (min)</label><input type="number" min="1" value={defInterval} onChange={(e) => setDefInterval(e.target.value)} className="w-full bg-zuzy-elevated border border-zuzy-border rounded-xl px-3 py-2.5 text-sm text-white focus:outline-none focus:border-[#FFD600]" /></div>
          <div><label className="block text-[11px] text-zinc-400 mb-1">Disparos padrão</label><input type="number" min="1" max="50" value={defBurst} onChange={(e) => setDefBurst(e.target.value)} className="w-full bg-zuzy-elevated border border-zuzy-border rounded-xl px-3 py-2.5 text-sm text-white focus:outline-none focus:border-[#FFD600]" /></div>
        </div>
        <button type="submit" disabled={savingCfg} className="w-full py-2.5 rounded-xl bg-zuzy-elevated text-white font-semibold text-xs border border-zuzy-border active:scale-95 transition">{savingCfg ? "Salvando..." : "Salvar Parâmetros"}</button>
      </form>

      <div className="bg-zuzy-card border border-zuzy-border rounded-2xl p-4 space-y-3">
        <div className="flex items-center justify-between">
          <h3 className="text-sm font-bold text-white">Histórico de Disparos</h3>
          <button type="button" onClick={onRefreshAll} className="text-xs text-[#FFD600] font-semibold flex items-center gap-1"><RefreshCw className="w-3.5 h-3.5" />Atualizar</button>
        </div>
        {pushLogs.length === 0 ? <p className="text-xs text-zinc-500 text-center py-4">Nenhum disparo registrado ainda.</p> : (
          <div className="space-y-2">
            {pushLogs.map((log) => (
              <div key={log.id} className="bg-zuzy-elevated/70 border border-zuzy-border/60 rounded-xl p-3">
                <div className="flex items-start justify-between gap-2">
                  <div className="flex items-center gap-1.5 min-w-0">
                    {log.success ? <CheckCircle2 className="w-4 h-4 text-emerald-400 shrink-0" /> : <XCircle className="w-4 h-4 text-red-400 shrink-0" />}
                    <p className="text-xs font-bold text-white truncate">{log.title}</p>
                  </div>
                  <span className="text-[10px] font-bold px-1.5 py-0.5 rounded bg-black/50 text-[#FFD600] shrink-0">SIMULAÇÃO</span>
                </div>
                <p className="text-xs text-zinc-300 mt-1">{log.body}</p>
                {log.error_message && <p className="text-[11px] text-red-400 mt-1">Erro: {log.error_message}</p>}
                <div className="flex items-center justify-between text-[10px] text-zinc-500 mt-1.5">
                  <span>{formatDateTime(log.created_at)} • {log.endpoint_host || "-"}</span>
                  <span>HTTP {log.http_status ?? "-"}</span>
                </div>
              </div>
            ))}
          </div>
        )}
      </div>
    </div>
  );
};
__EOF__
