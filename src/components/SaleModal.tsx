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
