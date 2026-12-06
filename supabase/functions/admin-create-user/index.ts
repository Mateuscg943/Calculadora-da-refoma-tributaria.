// Supabase Edge Function: admin-create-user
// Deploy: supabase functions deploy admin-create-user
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  const json = (body: unknown, status = 200) =>
    new Response(JSON.stringify(body), { status, headers: { ...corsHeaders, "Content-Type": "application/json" } });

  try {
    const url = Deno.env.get("SUPABASE_URL")!;
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY")!;
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
    const authHeader = req.headers.get("Authorization") || "";
    if (!authHeader.startsWith("Bearer ")) return json({ error: "Não autenticado." }, 401);

    const callerClient = createClient(url, anonKey, {
      global: { headers: { Authorization: authHeader } },
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: { user }, error: userError } = await callerClient.auth.getUser();
    if (userError || !user) return json({ error: "Sessão inválida." }, 401);

    const adminClient = createClient(url, serviceKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: profile, error: profileError } = await adminClient
      .from("profiles").select("role,access_status").eq("id", user.id).single();
    if (profileError || profile?.role !== "admin" || profile?.access_status !== "approved") {
      return json({ error: "Somente administrador aprovado pode cadastrar usuários." }, 403);
    }

    const body = await req.json();
    const email = String(body.email || "").trim().toLowerCase();
    const password = String(body.password || "");
    const full_name = String(body.full_name || "").trim();
    if (!email || password.length < 8 || !full_name) {
      return json({ error: "Informe nome, e-mail e senha com pelo menos 8 caracteres." }, 400);
    }

    const { data, error } = await adminClient.auth.admin.createUser({
      email, password, email_confirm: false, user_metadata: { full_name },
    });
    if (error) return json({ error: error.message }, 400);

    return json({ user: { id: data.user.id, email: data.user.email }, access_status: "pending" }, 201);
  } catch (_error) {
    return json({ error: "Erro interno ao cadastrar usuário." }, 500);
  }
});
