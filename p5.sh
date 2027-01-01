#!/usr/bin/env bash
set -e

cat <<'__EOF__' > src/pages/SettingsPage.tsx
import React, { useEffect, useState } from "react";
import { Activity, Smartphone, ShieldCheck, RefreshCw, Trash2, Send, Share, PlusSquare, Sliders } from "lucide-react";
import type { NotificationConfig, PushSubscriptionRecord } from "../types";
import { runDiagnosticCheck, sendRealWebPush } from "../lib/push";
import { formatDateTime } from "../lib/format";

type DiagnosticResult = Awaited<ReturnType<typeof runDiagnosticCheck>>;

export const SettingsPage: React.FC<{
  config: NotificationConfig;
  subscriptions: PushSubscriptionRecord[];
  onSaveConfig: (patch: Partial<NotificationConfig>) => Promise<void>;
  onDeleteSubscription: (id: string) => Promise<void>;
  onActivatePush: () => Promise<void>;
  onRefreshAll: () => Promise<void>;
  onNotifyToast: (msg: string, type?: "ok" | "err") => void;
}> = ({ config, subscriptions, onSaveConfig, onDeleteSubscription, onActivatePush, onRefreshAll, onNotifyToast }) => {
  const [diag, setDiag] = useState<DiagnosticResult | null>(null);
  const [loadingDiag, setLoadingDiag] = useState(false);
  const [platformName, setPlatformName] = useState(config.platform_name);
  const [prefix, setPrefix] = useState(config.simulation_prefix);
  const [defaultTitle, setDefaultTitle] = useState(config.default_title);
  const [savingBrand, setSavingBrand] = useState(false);
  const [testingSubId, setTestingSubId] = useState<string | null>(null);

  useEffect(() => {
    setPlatformName(config.platform_name);
    setPrefix(config.simulation_prefix);
    setDefaultTitle(config.default_title);
  }, [config]);

  async function executeDiagnostic() {
    setLoadingDiag(true);
    try { setDiag(await runDiagnosticCheck()); } finally { setLoadingDiag(false); }
  }

  useEffect(() => { executeDiagnostic(); }, []);

  const Badge = ({ ok, labelOk, labelFail }: { ok: boolean; labelOk: string; labelFail: string }) => (
    <span className={`text-[11px] font-bold px-2.5 py-0.5 rounded-full ${ok ? "bg-emerald-500/15 text-emerald-400" : "bg-red-500/15 text-red-400"}`}>{ok ? labelOk : labelFail}</span>
  );

  return (
    <div className="space-y-4">
      <div className="bg-zuzy-card border border-zuzy-border rounded-2xl p-4 space-y-3">
        <div className="flex items-center justify-between">
          <div className="flex items-center gap-2"><Activity className="w-4 h-4 text-[#FFD600]" /><h3 className="text-sm font-bold text-white">Diagnóstico de Permissões e Push</h3></div>
          <button type="button" onClick={executeDiagnostic} disabled={loadingDiag} className="px-2.5 py-1 rounded-lg bg-zuzy-elevated text-[#FFD600] text-xs font-semibold flex items-center gap-1"><RefreshCw className={`w-3.5 h-3.5 ${loadingDiag ? "animate-spin" : ""}`} />Verificar</button>
        </div>
        {diag && (
          <div className="divide-y divide-zuzy-border/60 text-xs">
            <div className="py-2 flex items-center justify-between"><span className="text-zinc-400">Modo PWA (Tela de Início)</span><Badge ok={diag.standalone} labelOk="Standalone ativo" labelFail={diag.ios ? "Navegador (instale)" : "Aba do navegador"} /></div>
            <div className="py-2 flex items-center justify-between"><span className="text-zinc-400">Permissão Notification API</span><Badge ok={diag.permission === "granted"} labelOk="granted" labelFail={String(diag.permission)} /></div>
            <div className="py-2 flex items-center justify-between"><span className="text-zinc-400">Service Worker (/sw.js)</span><Badge ok={diag.swState === "active"} labelOk="active" labelFail={diag.swState} /></div>
            <div className="py-2 flex items-center justify-between"><span className="text-zinc-400">PushManager + Inscrição local</span><Badge ok={diag.hasBrowserSub} labelOk={diag.endpointHost || "Inscrito"} labelFail="Sem inscrição" /></div>
            <div className="py-2 flex items-center justify-between"><span className="text-zinc-400">Chave Pública VAPID</span><Badge ok={diag.vapidValid} labelOk="Válida (65B)" labelFail="Inválida/Ausente" /></div>
            <div className="py-2 flex items-center justify-between"><span className="text-zinc-400">Supabase PostgreSQL</span><Badge ok={diag.dbConnected} labelOk={`Conectado (${diag.dbLatencyMs}ms)`} labelFail="Erro de conexão" /></div>
            <div className="py-2 flex items-center justify-between"><span className="text-zinc-400">Edge Function (send-push)</span><Badge ok={diag.edgeOk} labelOk="Online + VAPID" labelFail={diag.edgeMessage} /></div>
          </div>
        )}
        <button type="button" onClick={async () => { await onActivatePush(); await executeDiagnostic(); }} className="w-full py-3 rounded-xl bg-[#FFD600] text-black font-bold text-xs flex items-center justify-center gap-1.5 active:scale-95 transition"><ShieldCheck className="w-4 h-4" />Registrar / Reparar Inscrição Push</button>
      </div>

      <div className="bg-zuzy-card border border-zuzy-border rounded-2xl p-4 space-y-2.5">
        <div className="flex items-center gap-2"><Smartphone className="w-4 h-4 text-[#FFD600]" /><h3 className="text-sm font-bold text-white">Instalação no iPhone (Safari iOS 16.4+)</h3></div>
        <ol className="text-xs text-zinc-300 space-y-2 list-decimal list-inside">
          <li>Abra o link do ZuzyIA no <strong className="text-white">Safari</strong>.</li>
          <li className="flex items-center gap-1.5"><span>Toque em</span><Share className="w-3.5 h-3.5 text-[#FFD600] inline" /><strong className="text-white">Compartilhar</strong>.</li>
          <li className="flex items-center gap-1.5"><span>Escolha</span><PlusSquare className="w-3.5 h-3.5 text-[#FFD600] inline" /><strong className="text-white">Adicionar à Tela de Início</strong>.</li>
          <li>Abra pelo ícone <strong className="text-[#FFD600]">ZuzyIA</strong> e ative as notificações.</li>
        </ol>
      </div>

      <div className="bg-zuzy-card border border-zuzy-border rounded-2xl p-4 space-y-3">
        <div className="flex items-center justify-between"><h3 className="text-sm font-bold text-white">Dispositivos Inscritos ({subscriptions.length})</h3><button type="button" onClick={onRefreshAll} className="text-xs font-semibold text-[#FFD600]">Atualizar</button></div>
        {subscriptions.length === 0 ? <p className="text-xs text-zinc-500 py-3 text-center">Nenhum dispositivo registrado ainda.</p> : (
          <div className="space-y-2">
            {subscriptions.map((sub) => {
              let host = "-"; try { host = new URL(sub.endpoint).host; } catch { host = "endpoint"; }
              return (
                <div key={sub.id} className="bg-zuzy-elevated/80 border border-zuzy-border rounded-xl p-3 flex items-center justify-between gap-2">
                  <div className="min-w-0">
                    <div className="flex items-center gap-2"><span className={`w-2 h-2 rounded-full ${sub.is_active ? "bg-emerald-400" : "bg-red-400"}`} /><p className="text-xs font-bold text-white truncate">{sub.device_label}</p></div>
                    <p className="text-[11px] text-zinc-400 truncate">{host}</p>
                    <p className="text-[10px] text-zinc-500">{sub.is_standalone ? "PWA Standalone" : "Browser"} • {formatDateTime(sub.created_at)}</p>
                  </div>
                  <div className="flex items-center gap-1.5 shrink-0">
                    <button type="button" disabled={testingSubId === sub.id} onClick={async () => { setTestingSubId(sub.id); try { await sendRealWebPush({ subscriptionId: sub.id, title: "Teste ZuzyIA", body: "Notificação entregue neste aparelho.", amount: 97 }); await onRefreshAll(); onNotifyToast("Push enviado para o aparelho.", "ok"); } catch (err) { onNotifyToast(err instanceof Error ? err.message : "Falha.", "err"); } finally { setTestingSubId(null); } }} className="px-2.5 py-1.5 rounded-lg bg-[#FFD600]/15 text-[#FFD600] text-xs font-semibold flex items-center gap-1"><Send className="w-3 h-3" />{testingSubId === sub.id ? "..." : "Ping"}</button>
                    <button type="button" onClick={() => onDeleteSubscription(sub.id)} className="w-8 h-8 rounded-lg bg-red-500/10 text-red-400 flex items-center justify-center"><Trash2 className="w-3.5 h-3.5" /></button>
                  </div>
                </div>
              );
            })}
          </div>
        )}
      </div>

      <form onSubmit={async (e) => { e.preventDefault(); setSavingBrand(true); try { await onSaveConfig({ platform_name: platformName.trim() || "ZuzyIA Pay", simulation_prefix: prefix.trim() || "[SIMULAÇÃO]", default_title: defaultTitle.trim() || "Venda Aprovada!" }); } finally { setSavingBrand(false); } }} className="bg-zuzy-card border border-zuzy-border rounded-2xl p-4 space-y-3">
        <div className="flex items-center gap-2"><Sliders className="w-4 h-4 text-[#FFD600]" /><h3 className="text-sm font-bold text-white">Identificação das Simulações</h3></div>
        <div><label className="block text-[11px] text-zinc-400 mb-1">Prefixo obrigatório</label><input type="text" value={prefix} onChange={(e) => setPrefix(e.target.value)} className="w-full bg-zuzy-elevated border border-zuzy-border rounded-xl px-3 py-2.5 text-sm text-white focus:outline-none focus:border-[#FFD600]" /></div>
        <div><label className="block text-[11px] text-zinc-400 mb-1">Nome da plataforma simulada</label><input type="text" value={platformName} onChange={(e) => setPlatformName(e.target.value)} className="w-full bg-zuzy-elevated border border-zuzy-border rounded-xl px-3 py-2.5 text-sm text-white focus:outline-none focus:border-[#FFD600]" /></div>
        <div><label className="block text-[11px] text-zinc-400 mb-1">Título padrão</label><input type="text" value={defaultTitle} onChange={(e) => setDefaultTitle(e.target.value)} className="w-full bg-zuzy-elevated border border-zuzy-border rounded-xl px-3 py-2.5 text-sm text-white focus:outline-none focus:border-[#FFD600]" /></div>
        <button type="submit" disabled={savingBrand} className="w-full py-3 rounded-xl bg-zuzy-elevated border border-zuzy-border text-white font-semibold text-xs active:scale-95 transition">{savingBrand ? "Salvando..." : "Salvar Identificação"}</button>
      </form>
    </div>
  );
};
__EOF__
