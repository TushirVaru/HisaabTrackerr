import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

const WINDOW_SECONDS = 15 * 60;
const MAX_ATTEMPTS = 15;

async function sha256Hex(input: string): Promise<string> {
  const bytes = new TextEncoder().encode(input);
  const digest = await crypto.subtle.digest("SHA-256", bytes);
  return Array.from(new Uint8Array(digest))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

function json(body: Record<string, unknown>, status: number): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

/** Rate-limited username + password login (Postgres-backed rate limit).
 *  Works signed out (--no-verify-jwt). Looks up the user's email server-side
 *  with service_role, signs in via Auth, and returns the session WITHOUT email.
 *  Unknown user and wrong password return the exact same 401 response. */
serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return json({ error: "Method not allowed" }, 405);
  }

  try {
    const supabaseUrl = (Deno.env.get("SUPABASE_URL") ?? "").trim();
    const anonKey = (Deno.env.get("SUPABASE_ANON_KEY") ?? "").trim();
    const serviceRoleKey = (Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "").trim();

    if (!supabaseUrl || !anonKey || !serviceRoleKey) {
      return json({ error: "Server configuration missing." }, 500);
    }

    const body = await req.json();
    const rawUsername =
      typeof body?.username === "string" ? body.username.trim().replace(/^@/, "") : "";
    const password = typeof body?.password === "string" ? body.password : "";

    if (!rawUsername || !password) {
      return json({ error: "Username and password are required." }, 400);
    }

    const admin = createClient(supabaseUrl, serviceRoleKey, {
      auth: { autoRefreshToken: false, persistSession: false },
    });

    // Database-backed rate limit keyed by SHA-256(ip:username) — survives cold starts & scales across isolates.
    const ip =
      req.headers.get("x-forwarded-for")?.split(",")[0]?.trim() ??
      req.headers.get("cf-connecting-ip") ??
      "unknown";
    const bucketKey = await sha256Hex(`${ip}:${rawUsername.toLowerCase()}`);

    const { data: allowed, error: rateErr } = await admin.rpc(
      "consume_username_login_attempt",
      {
        p_bucket_key: bucketKey,
        p_max_attempts: MAX_ATTEMPTS,
        p_window_seconds: WINDOW_SECONDS,
      },
    );

    if (rateErr) {
      return json({ error: "Login temporarily unavailable. Please try again." }, 500);
    }
    if (!allowed) {
      return json(
        { error: "Too many login attempts. Please wait 15 minutes and try again." },
        429,
      );
    }

    const { data: profile } = await admin
      .from("profiles")
      .select("id, username, display_name, email")
      .ilike("username", rawUsername)
      .limit(1)
      .maybeSingle();

    if (!profile?.email) {
      return json({ error: "Invalid username or password." }, 401);
    }

    const authClient = createClient(supabaseUrl, anonKey, {
      auth: { autoRefreshToken: false, persistSession: false },
    });

    const { data: authData, error: authErr } = await authClient.auth.signInWithPassword({
      email: profile.email,
      password,
    });

    if (authErr || !authData.session || !authData.user) {
      // Only reveal unconfirmed status after Supabase verified the password itself.
      const msg = (authErr?.message ?? "").toLowerCase();
      if (msg.includes("email not confirmed")) {
        return json(
          {
            error:
              "Please confirm your email before signing in. Check your inbox or sign in with your email to resend the confirmation link.",
            code: "email_not_confirmed",
          },
          403,
        );
      }
      return json({ error: "Invalid username or password." }, 401);
    }

    // Never return email to the caller.
    return json(
      {
        access_token: authData.session.access_token,
        refresh_token: authData.session.refresh_token,
        expires_in: authData.session.expires_in,
        token_type: authData.session.token_type,
        user: {
          id: authData.user.id,
          username: profile.username,
          display_name: profile.display_name,
        },
      },
      200,
    );
  } catch (err) {
    return json({ error: String(err) }, 500);
  }
});
