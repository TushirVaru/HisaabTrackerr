import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

interface ServiceAccount {
  project_id: string;
  client_email: string;
  private_key: string;
  token_uri?: string;
}

interface NotificationRecord {
  id?: string;
  user_id?: string;
  module?: string;
  title?: string;
  body?: string;
  route?: string;
  data?: Record<string, unknown>;
}

function base64UrlEncode(data: Uint8Array | string): string {
  const bytes = typeof data === "string" ? new TextEncoder().encode(data) : data;
  let binary = "";
  for (let i = 0; i < bytes.byteLength; i++) {
    binary += String.fromCharCode(bytes[i]);
  }
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

function pemToDer(pem: string): Uint8Array {
  const clean = pem
    .replace(/-----BEGIN PRIVATE KEY-----/g, "")
    .replace(/-----END PRIVATE KEY-----/g, "")
    .replace(/\\n/g, "")
    .replace(/\s+/g, "");
  const binary = atob(clean);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) {
    bytes[i] = binary.charCodeAt(i);
  }
  return bytes;
}

async function getAccessToken(sa: ServiceAccount): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const header = base64UrlEncode(JSON.stringify({ alg: "RS256", typ: "JWT" }));
  const tokenUri = sa.token_uri ?? "https://oauth2.googleapis.com/token";
  const claim = base64UrlEncode(
    JSON.stringify({
      iss: sa.client_email,
      scope: "https://www.googleapis.com/auth/firebase.messaging",
      aud: tokenUri,
      iat: now,
      exp: now + 3600,
    }),
  );

  const unsignedJwt = `${header}.${claim}`;
  const keyDer = pemToDer(sa.private_key);
  const cryptoKey = await crypto.subtle.importKey(
    "pkcs8",
    keyDer,
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const sigBuf = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    cryptoKey,
    new TextEncoder().encode(unsignedJwt),
  );
  const jwt = `${unsignedJwt}.${base64UrlEncode(new Uint8Array(sigBuf))}`;

  const res = await fetch(tokenUri, {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: jwt,
    }),
  });

  if (!res.ok) {
    throw new Error(`OAuth token exchange failed (${res.status}): ${await res.text()}`);
  }
  const json = await res.json();
  return json.access_token as string;
}

/** Sends FCM HTTP v1 push notifications whenever a row is inserted into `notifications`. */
serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
    const saRaw = Deno.env.get("FIREBASE_SERVICE_ACCOUNT") ?? "";

    if (!supabaseUrl || !serviceRoleKey) {
      return new Response(
        JSON.stringify({ ok: false, error: "Supabase credentials not configured" }),
        { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }
    if (!saRaw) {
      return new Response(
        JSON.stringify({
          ok: false,
          error: "FIREBASE_SERVICE_ACCOUNT secret is not configured in Supabase Edge Functions.",
        }),
        { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    const sa: ServiceAccount = JSON.parse(saRaw);
    const body = await req.json();
    const record: NotificationRecord = (body?.record ?? body ?? {}) as NotificationRecord;

    const userId = (record.user_id ?? "").trim();
    if (!userId) {
      return new Response(
        JSON.stringify({ ok: true, skipped: "Missing user_id" }),
        { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    const supabase = createClient(supabaseUrl, serviceRoleKey);

    const { data: tokenRows, error: tokenErr } = await supabase
      .from("fcm_tokens")
      .select("token")
      .eq("user_id", userId);

    if (tokenErr) {
      return new Response(
        JSON.stringify({ ok: false, error: tokenErr.message }),
        { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    const tokens = (tokenRows ?? [])
      .map((r) => String(r.token ?? "").trim())
      .filter((t) => t.length > 0);

    if (tokens.length === 0) {
      return new Response(
        JSON.stringify({ ok: true, sent: 0, reason: "No FCM tokens registered for user" }),
        { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    const accessToken = await getAccessToken(sa);
    const fcmEndpoint = `https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`;

    const title = record.title ?? "HisaabTrackerr";
    const text = record.body ?? "";
    const dataMap = record.data ?? {};
    const stringData: Record<string, string> = {
      module: String(record.module ?? "split"),
      route: String(record.route ?? "/split"),
      title,
      body: text,
    };
    for (const [k, v] of Object.entries(dataMap)) {
      stringData[k] = v == null ? "" : String(v);
    }

    let sent = 0;
    const staleTokens: string[] = [];

    for (const token of tokens) {
      const fcmRes = await fetch(fcmEndpoint, {
        method: "POST",
        headers: {
          Authorization: `Bearer ${accessToken}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          message: {
            token,
            notification: {
              title,
              body: text,
            },
            data: stringData,
            android: {
              priority: "HIGH",
              notification: {
                channel_id: "split_chat_channel",
                sound: "default",
                default_vibrate_timings: true,
                tag: stringData.group_id || record.id || undefined,
              },
            },
          },
        }),
      });

      if (fcmRes.ok) {
        sent++;
      } else {
        const errText = await fcmRes.text();
        if (errText.includes("UNREGISTERED") || errText.includes("NOT_FOUND")) {
          staleTokens.push(token);
        }
      }
    }

    if (staleTokens.length > 0) {
      await supabase.from("fcm_tokens").delete().in("token", staleTokens);
    }

    return new Response(
      JSON.stringify({ ok: true, sent, total: tokens.length, removedStale: staleTokens.length }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } },
    );
  } catch (err) {
    return new Response(
      JSON.stringify({ ok: false, error: String(err) }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } },
    );
  }
});
