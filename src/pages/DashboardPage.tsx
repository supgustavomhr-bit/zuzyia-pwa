import React, { useMemo, useState } from "react";
import { Zap, TrendingUp, ShoppingBag, Receipt, CheckCircle2, XCircle, ArrowUpRight } from "lucide-react";
import type { PushLog, Sale, TabKey } from "../types";
import { formatBRL, formatDateTime } from "../lib/format";
import { PerformanceChart } from "../components/PerformanceChart";

export const DashboardPage: React.FC<{
  sales: Sale[];
  pushLogs: PushLog[];
  onQuickTestSaleAndPush: () => Promise<void>;
  onNavigate: (tab: TabKey) => void;
}> = ({ sales, pushLogs, onQuickTestSaleAndPush, onNavigate }) => {
  const [chartDays, setChartDays] = useState<7 | 14 | 30>(7);
  const [runningQuickTest, setRunningQuickTest] = useState(false);

  const metrics = useMemo(() => {
    const validSales = sales.filter((s) => s.status !== "cancelada");
    const revenue = validSales.reduce((acc, s) => acc + Number(s.amount), 0);
    const count = validSales.length;
    const avgTicket = count > 0 ? revenue / count : 0;
    const successPushes = pushLogs.filter((l) => l.success).length;
    return { revenue, count, avgTicket, successPushes };
  }, [sales, pushLogs]);

  return (
    <div className="space-y-4">
      <div className="bg-gradient-to-br from-[#1A1A1D] to-[#111113] border border-zuzy-border rounded-3xl p-5 relative overflow-hidden">
        <div className="flex items-center justify-between mb-1">
          <span className="text-xs font-medium text-zinc-400 uppercase tracking-wider">Faturamento Simulado</span>
          <span className="text-[10px] font-bold px-2.5 py-0.5 rounded-full bg-[#FFD600]/15 text-[#FFD600] border border-[#FFD600]/30">AMBIENTE DE TESTE</span>
        </div>
        <p className="text-3xl font-extrabold text-white tracking-tight mt-1">{formatBRL(metrics.revenue)}</p>
        <div className="grid grid-cols-2 gap-3 mt-4 pt-4 border-t border-zuzy-border/70">
          <div className="flex items-center gap-2.5">
            <div className="w-9 h-9 rounded-xl bg-zuzy-elevated flex items-center justify-center text-[#FFD600]"><ShoppingBag className="w-4 h-4" /></div>
            <div><p className="text-[11px] text-zinc-400">Vendas de teste</p><p className="text-base font-bold text-white">{metrics.count}</p></div>
          </div>
          <div className="flex items-center gap-2.5">
            <div className="w-9 h-9 rounded-xl bg-zuzy-elevated flex items-center justify-center text-[#FFD600]"><Receipt className="w-4 h-4" /></div>
            <div><p className="text-[11px] text-zinc-400">Ticket médio</p><p className="text-base font-bold text-white">{formatBRL(metrics.avgTicket)}</p></div>
          </div>
        </div>
        <button
          type="button"
          disabled={runningQuickTest}
          onClick={async () => { setRunningQuickTest(true); try { await onQuickTestSaleAndPush(); } finally { setRunningQuickTest(false); } }}
          className="mt-4 w-full py-3.5 rounded-2xl bg-[#FFD600] text-black font-bold text-sm flex items-center justify-center gap-2 active:scale-[0.98] transition disabled:opacity-60 shadow-lg shadow-[#FFD600]/15"
        >
          <Zap className="w-4 h-4 fill-black" />
          {runningQuickTest ? "Gerando venda e disparando push..." : "Gerar Venda Teste + Disparar Push"}
        </button>
      </div>

      <div className="flex items-center justify-between px-1">
        <div className="flex items-center gap-1.5 text-sm font-semibold text-white"><TrendingUp className="w-4 h-4 text-[#FFD600]" /><span>Gráfico de Desempenho</span></div>
        <div className="flex bg-zuzy-card border border-zuzy-border rounded-xl p-0.5">
          {([7, 14, 30] as const).map((d) => (
            <button key={d} type="button" onClick={() => setChartDays(d)} className={`px-2.5 py-1 rounded-lg text-xs font-semibold transition ${chartDays === d ? "bg-[#FFD600] text-black" : "text-zinc-400"}`}>{d}d</button>
          ))}
        </div>
      </div>

      <PerformanceChart sales={sales} days={chartDays} />

      <div className="bg-zuzy-card border border-zuzy-border rounded-2xl p-4">
        <div className="flex items-center justify-between mb-3">
          <div>
            <h3 className="text-sm font-bold text-white">Histórico de Demonstrações</h3>
            <p className="text-[11px] text-zinc-400">{metrics.successPushes} push(es) entregue(s) com sucesso</p>
          </div>
          <button type="button" onClick={() => onNavigate("notifications")} className="text-xs font-semibold text-[#FFD600] flex items-center gap-0.5">Ver tudo<ArrowUpRight className="w-3.5 h-3.5" /></button>
        </div>
        {pushLogs.length === 0 ? (
          <p className="text-xs text-zinc-500 py-4 text-center">Nenhuma demonstração registrada ainda. Toque no botão amarelo acima para testar.</p>
        ) : (
          <div className="space-y-2.5">
            {pushLogs.slice(0, 5).map((log) => (
              <div key={log.id} className="flex items-start justify-between gap-3 bg-zuzy-elevated/70 border border-zuzy-border/60 rounded-xl p-3">
                <div className="flex items-start gap-2.5 min-w-0">
                  {log.success ? <CheckCircle2 className="w-4 h-4 text-emerald-400 shrink-0 mt-0.5" /> : <XCircle className="w-4 h-4 text-red-400 shrink-0 mt-0.5" />}
                  <div className="min-w-0">
                    <p className="text-xs font-semibold text-white truncate">{log.title}</p>
                    <p className="text-[11px] text-zinc-400 line-clamp-2">{log.body}</p>
                    <p className="text-[10px] text-zinc-500 mt-1">{formatDateTime(log.created_at)} • {log.endpoint_host || "Dispositivo"} • HTTP {log.http_status ?? "-"}</p>
                  </div>
                </div>
                {log.amount !== null && <span className="text-xs font-bold text-[#FFD600] shrink-0">{formatBRL(log.amount)}</span>}
              </div>
            ))}
          </div>
        )}
      </div>
    </div>
  );
};
