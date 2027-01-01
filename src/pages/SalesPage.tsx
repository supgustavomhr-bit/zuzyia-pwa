import React, { useMemo, useState } from "react";
import { Plus, Zap, Search, Pencil, Trash2, Bell } from "lucide-react";
import type { Sale, SaleStatus } from "../types";
import { formatBRL, formatDateTime } from "../lib/format";
import { SaleModal } from "../components/SaleModal";

const STATUS_BADGES: Record<SaleStatus, { label: string; cls: string }> = {
  aprovada: { label: "Aprovada", cls: "bg-emerald-500/15 text-emerald-400 border-emerald-500/30" },
  pendente: { label: "Pix Pendente", cls: "bg-amber-500/15 text-amber-300 border-amber-500/30" },
  em_analise: { label: "Em Análise", cls: "bg-sky-500/15 text-sky-300 border-sky-500/30" },
  cancelada: { label: "Cancelada", cls: "bg-red-500/15 text-red-400 border-red-500/30" }
};

export const SalesPage: React.FC<{
  sales: Sale[];
  onCreateSale: (payload: { product_name: string; buyer_name: string; amount: number; sale_date: string; status: SaleStatus }, notifyPush: boolean) => Promise<void>;
  onUpdateSale: (id: string, payload: { product_name: string; buyer_name: string; amount: number; sale_date: string; status: SaleStatus }) => Promise<void>;
  onDeleteSale: (id: string) => Promise<void>;
  onGenerateTestSale: () => Promise<void>;
  onSendPushForSale: (sale: Sale) => Promise<void>;
}> = ({ sales, onCreateSale, onUpdateSale, onDeleteSale, onGenerateTestSale, onSendPushForSale }) => {
  const [search, setSearch] = useState("");
  const [statusFilter, setStatusFilter] = useState<"all" | SaleStatus>("all");
  const [modalOpen, setModalOpen] = useState(false);
  const [editingSale, setEditingSale] = useState<Sale | null>(null);
  const [generating, setGenerating] = useState(false);
  const [pushingId, setPushingId] = useState<string | null>(null);
  const [deletingId, setDeletingId] = useState<string | null>(null);

  const filtered = useMemo(() => {
    const q = search.trim().toLowerCase();
    return sales.filter((s) => (statusFilter === "all" || s.status === statusFilter) && (!q || s.product_name.toLowerCase().includes(q) || s.buyer_name.toLowerCase().includes(q)));
  }, [sales, search, statusFilter]);

  return (
    <div className="space-y-4">
      <div className="grid grid-cols-2 gap-2.5">
        <button type="button" disabled={generating} onClick={async () => { setGenerating(true); try { await onGenerateTestSale(); } finally { setGenerating(false); } }} className="py-3.5 px-3 rounded-2xl bg-[#FFD600] text-black font-bold text-xs sm:text-sm flex items-center justify-center gap-1.5 active:scale-95 transition disabled:opacity-50">
          <Zap className="w-4 h-4 fill-black shrink-0" /><span>{generating ? "Gerando..." : "Gerar Venda Teste"}</span>
        </button>
        <button type="button" onClick={() => { setEditingSale(null); setModalOpen(true); }} className="py-3.5 px-3 rounded-2xl bg-zuzy-card border border-zuzy-border text-white font-semibold text-xs sm:text-sm flex items-center justify-center gap-1.5 active:scale-95 transition">
          <Plus className="w-4 h-4 text-[#FFD600] shrink-0" /><span>Cadastrar Venda</span>
        </button>
      </div>

      <div className="space-y-2.5">
        <div className="relative">
          <Search className="w-4 h-4 text-zinc-500 absolute left-3.5 top-1/2 -translate-y-1/2" />
          <input type="search" value={search} onChange={(e) => setSearch(e.target.value)} placeholder="Buscar produto ou comprador..." className="w-full bg-zuzy-card border border-zuzy-border rounded-xl pl-10 pr-4 py-2.5 text-sm text-white placeholder:text-zinc-500 focus:outline-none focus:border-[#FFD600]" />
        </div>
        <div className="flex gap-1.5 overflow-x-auto pb-1">
          {([{ key: "all", label: "Todas" }, { key: "aprovada", label: "Aprovadas" }, { key: "pendente", label: "Pendentes" }, { key: "em_analise", label: "Em Análise" }, { key: "cancelada", label: "Canceladas" }] as const).map((tab) => (
            <button key={tab.key} type="button" onClick={() => setStatusFilter(tab.key)} className={`px-3 py-1.5 rounded-full text-xs font-semibold whitespace-nowrap transition ${statusFilter === tab.key ? "bg-[#FFD600] text-black" : "bg-zuzy-card border border-zuzy-border text-zinc-400"}`}>{tab.label}</button>
          ))}
        </div>
      </div>

      {filtered.length === 0 ? (
        <div className="bg-zuzy-card border border-zuzy-border rounded-2xl p-8 text-center">
          <p className="text-sm font-medium text-zinc-300">Nenhuma venda simulada encontrada</p>
          <p className="text-xs text-zinc-500 mt-1">Toque em "Gerar Venda Teste" ou cadastre manualmente.</p>
        </div>
      ) : (
        <div className="space-y-2.5">
          {filtered.map((sale) => {
            const badge = STATUS_BADGES[sale.status] || STATUS_BADGES.aprovada;
            const confirmDelete = deletingId === sale.id;
            return (
              <div key={sale.id} className="bg-zuzy-card border border-zuzy-border rounded-2xl p-4">
                <div className="flex items-start justify-between gap-2">
                  <div className="min-w-0">
                    <div className="flex items-center gap-2 flex-wrap">
                      <span className={`text-[10px] font-bold px-2 py-0.5 rounded-full border ${badge.cls}`}>{badge.label}</span>
                      <span className="text-[10px] text-zinc-500">{formatDateTime(sale.sale_date)}</span>
                    </div>
                    <h4 className="text-sm font-bold text-white mt-1.5 truncate">{sale.product_name}</h4>
                    <p className="text-xs text-zinc-400">Comprador: {sale.buyer_name}</p>
                  </div>
                  <p className="text-base font-extrabold text-[#FFD600] shrink-0">{formatBRL(sale.amount)}</p>
                </div>
                <div className="flex items-center justify-end gap-2 mt-3 pt-3 border-t border-zuzy-border/70">
                  <button type="button" disabled={pushingId === sale.id} onClick={async () => { setPushingId(sale.id); try { await onSendPushForSale(sale); } finally { setPushingId(null); } }} className="px-3 py-1.5 rounded-lg bg-[#FFD600]/15 text-[#FFD600] text-xs font-semibold flex items-center gap-1 active:scale-95 transition disabled:opacity-50"><Bell className="w-3.5 h-3.5" />{pushingId === sale.id ? "Enviando..." : "Notificar"}</button>
                  <button type="button" onClick={() => { setEditingSale(sale); setModalOpen(true); }} className="px-3 py-1.5 rounded-lg bg-zuzy-elevated text-zinc-200 text-xs font-semibold flex items-center gap-1 active:scale-95 transition"><Pencil className="w-3.5 h-3.5" />Editar</button>
                  <button type="button" onClick={async () => { if (confirmDelete) { await onDeleteSale(sale.id); setDeletingId(null); } else { setDeletingId(sale.id); setTimeout(() => setDeletingId((c) => (c === sale.id ? null : c)), 4000); } }} className={`px-3 py-1.5 rounded-lg text-xs font-semibold flex items-center gap-1 active:scale-95 transition ${confirmDelete ? "bg-red-600 text-white" : "bg-red-500/10 text-red-400"}`}><Trash2 className="w-3.5 h-3.5" />{confirmDelete ? "Confirmar?" : "Excluir"}</button>
                </div>
              </div>
            );
          })}
        </div>
      )}

      <SaleModal open={modalOpen} editingSale={editingSale} onClose={() => { setModalOpen(false); setEditingSale(null); }} onSave={async (payload, notifyPush) => { if (editingSale) await onUpdateSale(editingSale.id, payload); else await onCreateSale(payload, notifyPush); }} />
    </div>
  );
};
