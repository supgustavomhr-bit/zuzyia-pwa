import { createClient } from "@supabase/supabase-js";
const u = import.meta.env.VITE_SUPABASE_URL as string;
const k = import.meta.env.VITE_SUPABASE_ANON_KEY as string;
export const isSupabaseEnvConfigured = Boolean(u && k);
export const supabase = createClient(u || "https://placeholder.supabase.co", k || "placeholder-key");
