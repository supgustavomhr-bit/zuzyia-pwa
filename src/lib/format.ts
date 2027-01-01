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
