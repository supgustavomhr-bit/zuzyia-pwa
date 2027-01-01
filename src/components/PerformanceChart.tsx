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
