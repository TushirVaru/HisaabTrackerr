import { serve } from "https://deno.land/std@0.168.0/http/server.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

interface EmailPayload {
  to?: string;
  recipientName?: string;
  subject?: string;
  text?: string;
  html?: string;
  eventType?: string;
}

/** Dispatches transactional HTML emails via Brevo (or Resend fallback). */
serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const apiKey = (Deno.env.get("EMAIL_API_KEY") ?? "").trim();
    const emailFrom =
      (Deno.env.get("EMAIL_FROM") ?? "HisaabTrackerr <notifications@hisaabtrackerr.app>").trim();

    if (!apiKey) {
      return new Response(
        JSON.stringify({ ok: false, error: "EMAIL_API_KEY secret is not configured in Supabase." }),
        { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    const body = (await req.json()) as EmailPayload;
    const to = (body.to ?? "").trim();
    const subject = (body.subject ?? "").trim();

    if (!to || !to.includes("@") || !subject) {
      return new Response(
        JSON.stringify({ ok: false, error: "Missing required fields: to, subject" }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    const isBrevo = apiKey.startsWith("xkeysib-");
    let providerResponse: Response;

    if (isBrevo) {
      const match = emailFrom.match(/<([^>]+)>/);
      const senderEmail = match ? match[1] : emailFrom;
      const senderName = match ? emailFrom.replace(/<[^>]+>/, "").trim() || "HisaabTrackerr" : "HisaabTrackerr";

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
              ...(body.recipientName ? { name: body.recipientName } : {}),
            },
          ],
          subject,
          htmlContent: body.html ?? body.text ?? "",
          textContent: body.text ?? "",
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
          text: body.text ?? "",
          html: body.html ?? body.text ?? "",
        }),
      });
    }

    const responseText = await providerResponse.text();
    if (!providerResponse.ok) {
      return new Response(
        JSON.stringify({
          ok: false,
          provider: isBrevo ? "brevo" : "resend",
          status: providerResponse.status,
          details: responseText,
        }),
        { status: 502, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    return new Response(
      JSON.stringify({
        ok: true,
        provider: isBrevo ? "brevo" : "resend",
        status: providerResponse.status,
      }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } },
    );
  } catch (err) {
    return new Response(
      JSON.stringify({ ok: false, error: String(err) }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } },
    );
  }
});
