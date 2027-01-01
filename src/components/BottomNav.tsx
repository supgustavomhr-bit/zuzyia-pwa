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
