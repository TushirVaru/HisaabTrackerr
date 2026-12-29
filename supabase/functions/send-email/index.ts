import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

const MAX_EMAIL_LENGTH = 254;
const MAX_NAME_LENGTH = 120;
const MAX_SUBJECT_LENGTH = 200;
const MAX_TEXT_LENGTH = 10_000;
const MAX_HTML_LENGTH = 50_000;
const DEFAULT_HOURLY_LIMIT = 30;
const SINGLE_EMAIL_RE = /^[^\s@,;<>]+@[^\s@,;<>]+\.[^\s@,;<>]+$/;

interface EmailPayload {
  to?: unknown;
  recipientMemberId?: unknown;
  groupId?: unknown;
  recipientName?: unknown;
  subject?: unknown;
  text?: unknown;
  html?: unknown;
  eventType?: unknown;
}

function jsonResponse(body: Record<string, unknown>, status: number): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

/** Dispatches single-recipient transactional emails via Brevo (or Resend fallback).
 *  Requires a valid signed-in user JWT verified via `auth.getUser`. */
serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  if (req.method !== "POST") {
    return jsonResponse({ ok: false, error: "Method not allowed" }, 405);
  }

  try {
    const supabaseUrl = (Deno.env.get("SUPABASE_URL") ?? "").trim();
    const serviceRoleKey = (Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "").trim();
    const apiKey = (Deno.env.get("EMAIL_API_KEY") ?? "").trim();
    const emailFrom =
      (Deno.env.get("EMAIL_FROM") ?? "HisaabTrackerr <notifications@hisaabtrackerr.app>").trim();
    const hourlyLimit = Math.max(
      1,
      Number.parseInt(Deno.env.get("EMAIL_HOURLY_LIMIT") ?? String(DEFAULT_HOURLY_LIMIT), 10) ||
        DEFAULT_HOURLY_LIMIT,
    );

    if (!supabaseUrl || !serviceRoleKey) {
      return jsonResponse({ ok: false, error: "Supabase server configuration missing." }, 500);
    }

    if (!apiKey) {
      return jsonResponse(
        { ok: false, error: "EMAIL_API_KEY secret is not configured in Supabase." },
        500,
      );
    }

    // 1. Require a real signed-in user JWT (anon key alone will fail getUser).
    const authHeader = req.headers.get("Authorization") ?? "";
    if (!authHeader.startsWith("Bearer ")) {
      return jsonResponse({ ok: false, error: "Missing Authorization bearer token." }, 401);
    }
    const jwt = authHeader.slice("Bearer ".length).trim();
    if (!jwt) {
      return jsonResponse({ ok: false, error: "Missing Authorization bearer token." }, 401);
    }

    const admin = createClient(supabaseUrl, serviceRoleKey, {
      auth: { autoRefreshToken: false, persistSession: false },
    });

    const { data: userData, error: userError } = await admin.auth.getUser(jwt);
    if (userError || !userData?.user?.id) {
      return jsonResponse({ ok: false, error: "Invalid or expired user session." }, 401);
    }
    const userId = userData.user.id;

    // 2. Validate payload: single recipient via either `to` OR (`recipientMemberId` + `groupId`).
    const body = (await req.json()) as EmailPayload;
    let to = "";
    let recipientName =
      typeof body.recipientName === "string"
        ? body.recipientName.trim().slice(0, MAX_NAME_LENGTH)
        : "";

    const hasMemberTarget =
      typeof body.recipientMemberId === "string" &&
      body.recipientMemberId.trim().length > 0;

    if (hasMemberTarget) {
      const recipientMemberId = (body.recipientMemberId as string).trim();
      const groupId = typeof body.groupId === "string" ? body.groupId.trim() : "";
      if (!groupId) {
        return jsonResponse({ ok: false, error: "groupId is required with recipientMemberId." }, 400);
      }

      // Caller must be a member or creator of groupId.
      const [{ data: callerMember }, { data: groupRow }] = await Promise.all([
        admin
          .from("split_group_members")
          .select("id")
          .eq("group_id", groupId)
          .eq("user_id", userId)
          .limit(1)
          .maybeSingle(),
        admin
          .from("split_groups")
          .select("created_by")
          .eq("id", groupId)
          .maybeSingle(),
      ]);
      const isCallerInGroup = Boolean(callerMember?.id) || groupRow?.created_by === userId;
      if (!isCallerInGroup) {
        return jsonResponse({ ok: false, error: "Caller is not a member of this group." }, 403);
      }

      // Recipient must belong to the SAME group.
      const { data: targetMember } = await admin
        .from("split_group_members")
        .select("id, user_id, invited_email, placeholder_name")
        .eq("id", recipientMemberId)
        .eq("group_id", groupId)
        .maybeSingle();

      if (!targetMember) {
        return jsonResponse({ ok: false, error: "Recipient member not found in group." }, 404);
      }
      if (targetMember.user_id && targetMember.user_id === userId) {
        return jsonResponse({ ok: true, skipped: true }, 200);
      }

      if (targetMember.user_id) {
        const { data: authUser } = await admin.auth.admin.getUserById(targetMember.user_id);
        to = (authUser?.user?.email ?? "").trim();
      }
      if (!to && targetMember.invited_email) {
        to = String(targetMember.invited_email).trim();
      }
      if (!recipientName && targetMember.placeholder_name) {
        recipientName = String(targetMember.placeholder_name).trim().slice(0, MAX_NAME_LENGTH);
      }
      if (!to) {
        return jsonResponse({ ok: true, skipped: true }, 200);
      }
    } else {
      if (typeof body.to !== "string") {
        return jsonResponse(
          { ok: false, error: "Provide either a single 'to' email or 'recipientMemberId' + 'groupId'." },
          400,
        );
      }
      to = body.to.trim();
    }

    if (
      !to ||
      to.length > MAX_EMAIL_LENGTH ||
      !SINGLE_EMAIL_RE.test(to) ||
      /[\r\n]/.test(to)
    ) {
      return jsonResponse({ ok: false, error: "Invalid single recipient email address." }, 400);
    }

    if (typeof body.subject !== "string") {
      return jsonResponse({ ok: false, error: "Missing required field: subject" }, 400);
    }
    const subject = body.subject.trim();
    if (!subject || subject.length > MAX_SUBJECT_LENGTH || /[\r\n]/.test(subject)) {
      return jsonResponse(
        { ok: false, error: `Subject must be 1–${MAX_SUBJECT_LENGTH} characters.` },
        400,
      );
    }

    const text = typeof body.text === "string" ? body.text : "";
    const html = typeof body.html === "string" ? body.html : text;
    const eventType =
      typeof body.eventType === "string" && body.eventType.trim()
        ? body.eventType.trim().slice(0, 64)
        : "generic";

    if (text.length > MAX_TEXT_LENGTH) {
      return jsonResponse(
        { ok: false, error: `Plain text body exceeds ${MAX_TEXT_LENGTH} characters.` },
        413,
      );
    }
    if (html.length > MAX_HTML_LENGTH) {
      return jsonResponse(
        { ok: false, error: `HTML body exceeds ${MAX_HTML_LENGTH} characters.` },
        413,
      );
    }

    // 3. Per-user hourly rate limit (no email addresses or bodies stored).
    const oneHourAgo = new Date(Date.now() - 60 * 60 * 1000).toISOString();
    const { count, error: countError } = await admin
      .from("email_send_log")
      .select("id", { count: "exact", head: true })
      .eq("user_id", userId)
      .gte("sent_at", oneHourAgo);

    if (countError) {
      return jsonResponse({ ok: false, error: "Rate limit check failed." }, 500);
    }

    if ((count ?? 0) >= hourlyLimit) {
      return jsonResponse(
        { ok: false, error: `Hourly email limit (${hourlyLimit}) exceeded. Try again later.` },
        429,
      );
    }

    // 4. Send via Brevo (or Resend fallback).
    const isBrevo = apiKey.startsWith("xkeysib-");
    let providerResponse: Response;

    if (isBrevo) {
      const match = emailFrom.match(/<([^>]+)>/);
      const senderEmail = match ? match[1] : emailFrom;
      const senderName =
        match ? emailFrom.replace(/<[^>]+>/, "").trim() || "HisaabTrackerr" : "HisaabTrackerr";

      providerResponse = await fetch("https://api.brevo.com/v3/smtp/email", {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "api-key": apiKey,
        },
        body: JSON.stringify({
          sender: { name: senderName, email: senderEmail },
          to: [
            {
              email: to,
              ...(recipientName ? { name: recipientName } : {}),
            },
          ],
          subject,
          htmlContent: html,
          textContent: text,
        }),
      });
    } else {
      providerResponse = await fetch("https://api.resend.com/emails", {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          Authorization: `Bearer ${apiKey}`,
        },
        body: JSON.stringify({
          from: emailFrom,
          to: [to],
          subject,
          text,
          html,
        }),
      });
    }

    const responseText = await providerResponse.text();
    if (!providerResponse.ok) {
      return jsonResponse(
        {
          ok: false,
          provider: isBrevo ? "brevo" : "resend",
          status: providerResponse.status,
          details: responseText,
        },
        502,
      );
    }

    // Record successful send for hourly rate limiting (metadata only, no body/email).
    await admin.from("email_send_log").insert({
      user_id: userId,
      event_type: eventType,
    });

    return jsonResponse(
      {
        ok: true,
        provider: isBrevo ? "brevo" : "resend",
        status: providerResponse.status,
      },
      200,
    );
  } catch (err) {
    return jsonResponse({ ok: false, error: String(err) }, 500);
  }
});
