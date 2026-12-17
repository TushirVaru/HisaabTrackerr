import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const ANDROID_PACKAGE = "com.example.hisaabtrackerr";

function buildAppOrDownloadRedirect(req: Request, inviteCode: string, downloadUrl: string): Response {
  const ua = (req.headers.get("user-agent") ?? "").toLowerCase();
  if (ua.includes("android")) {
    const intentUrl =
      `intent://split/join?code=${encodeURIComponent(inviteCode)}` +
      `#Intent;scheme=hisaabtrackerr;package=${ANDROID_PACKAGE};` +
      `S.browser_fallback_url=${encodeURIComponent(downloadUrl)};end`;
    return new Response(null, {
      status: 302,
      headers: { Location: intentUrl },
    });
  }
  return Response.redirect(downloadUrl, 302);
}

function textResponse(title: string, message: string, status = 200): Response {
  return new Response(
    `${title}\n\n${message}\n\nYou can close this tab and return to HisaabTrackerr.`,
    {
      status,
      headers: { "Content-Type": "text/plain; charset=utf-8" },
    },
  );
}

serve(async (req: Request) => {
  try {
    const url = new URL(req.url);
    const code = (url.searchParams.get("code") ?? "").trim();
    const groupIdParam = (url.searchParams.get("group_id") ?? "").trim();
    const inviterId = (url.searchParams.get("inviter_id") ?? "").trim();
    const email = (url.searchParams.get("email") ?? "").trim();
    const name = (url.searchParams.get("name") ?? "").trim();
    const action = (url.searchParams.get("action") ?? "accept").trim().toLowerCase();
    const forceDownload = url.searchParams.get("download") === "1";

    const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
    const defaultApkUrl = supabaseUrl
      ? `${supabaseUrl.replace(/\/+$/, "")}/storage/v1/object/public/app-releases/HisaabTrackerr.apk`
      : "https://github.com/TushirVaru/HisaabTrackerr/releases/latest";
    const downloadUrl = (Deno.env.get("APP_DOWNLOAD_URL") ?? defaultApkUrl).trim();
    if (!supabaseUrl || !serviceRoleKey) {
      return textResponse("Server Error", "Supabase credentials are not configured.", 500);
    }

    if (!code && !groupIdParam) {
      return textResponse("Invalid Invite", "Missing group invite code.", 400);
    }

    const supabase = createClient(supabaseUrl, serviceRoleKey);

    // Resolve group by group_id or invite_code
    let group: { id: string; name: string; invite_code: string } | null = null;
    if (groupIdParam) {
      const { data } = await supabase
        .from("split_groups")
        .select("id, name, invite_code")
        .eq("id", groupIdParam)
        .maybeSingle();
      group = data;
    }
    if (!group && code) {
      const { data } = await supabase
        .from("split_groups")
        .select("id, name, invite_code")
        .ilike("invite_code", code)
        .maybeSingle();
      group = data;
    }

    if (!group) {
      return textResponse("Group Not Found", "This group invitation is no longer valid.", 404);
    }

    // Handle Decline: log event and do nothing else
    if (action === "decline" || action === "reject") {
      try {
        await supabase.from("split_activity").insert({
          group_id: group.id,
          actor: inviterId || null,
          actor_name: name || email || "Invited user",
          type: "group_invite_declined",
          entity_id: group.id,
          payload: {
            email,
            name,
            invite_code: group.invite_code,
            declined_at: new Date().toISOString(),
          },
        });
      } catch (_) {}

      return textResponse(
        "Invitation Declined",
        `You declined the invitation to join "${group.name}". No changes were made.`,
      );
    }

    // Handle Accept: check if invited email already belongs to a registered user
    let joiningUserId: string | null = null;
    let joiningDisplayName = name || email || "Member";

    if (email && email.includes("@")) {
      const { data: prof } = await supabase
        .from("profiles")
        .select("id, display_name, username")
        .ilike("email", email)
        .maybeSingle();
      if (prof?.id) {
        joiningUserId = prof.id;
        joiningDisplayName = prof.display_name || prof.username || joiningDisplayName;
      }
    }

    if (joiningUserId) {
      // Check if already a member
      const { data: existingMember } = await supabase
        .from("split_group_members")
        .select("id")
        .eq("group_id", group.id)
        .eq("user_id", joiningUserId)
        .maybeSingle();

      if (!existingMember) {
        await supabase.from("split_group_members").insert({
          group_id: group.id,
          user_id: joiningUserId,
          invited_email: email || null,
          role: "member",
        });
      }

      // Mutual friendship mesh: connect joiningUserId with ALL existing members of this group + inviter
      const { data: members } = await supabase
        .from("split_group_members")
        .select("user_id")
        .eq("group_id", group.id);

      const peerIds = new Set<string>();
      for (const m of members ?? []) {
        if (m.user_id && m.user_id !== joiningUserId) peerIds.add(m.user_id);
      }
      if (inviterId && inviterId !== joiningUserId) {
        peerIds.add(inviterId);
      }

      for (const peerId of peerIds) {
        const { data: existingFriend } = await supabase
          .from("split_friends")
          .select("id, status")
          .or(
            `and(user_id.eq.${joiningUserId},friend_id.eq.${peerId}),and(user_id.eq.${peerId},friend_id.eq.${joiningUserId})`,
          )
          .limit(1)
          .maybeSingle();

        if (existingFriend) {
          if (existingFriend.status !== "accepted") {
            await supabase
              .from("split_friends")
              .update({ status: "accepted" })
              .eq("id", existingFriend.id);
          }
        } else {
          const { data: peerProf } = await supabase
            .from("profiles")
            .select("display_name, email")
            .eq("id", peerId)
            .maybeSingle();

          await supabase.from("split_friends").insert({
            user_id: joiningUserId,
            friend_id: peerId,
            friend_name: peerProf?.display_name || "Group Member",
            contact_info: peerProf?.email || "",
            status: "accepted",
          });
        }
      }

      try {
        await supabase.from("split_activity").insert({
          group_id: group.id,
          actor: joiningUserId,
          actor_name: joiningDisplayName,
          type: "joined_via_invite",
          entity_id: group.id,
          payload: { invite_code: group.invite_code },
        });
      } catch (_) {}

      if (forceDownload) {
        return Response.redirect(downloadUrl, 302);
      }

      return buildAppOrDownloadRedirect(req, group.invite_code, downloadUrl);
    }

    // User does NOT have an account/app yet: record pending invite placeholder
    if (email) {
      const { data: existingPlaceholder } = await supabase
        .from("split_group_members")
        .select("id")
        .eq("group_id", group.id)
        .ilike("invited_email", email)
        .maybeSingle();

      if (!existingPlaceholder) {
        await supabase.from("split_group_members").insert({
          group_id: group.id,
          placeholder_name: joiningDisplayName,
          invited_email: email,
          role: "member",
        });
      }
    }

    if (forceDownload) {
      return Response.redirect(downloadUrl, 302);
    }

    // Let Android check if com.example.hisaabtrackerr is installed; if not, fall back to downloadUrl
    return buildAppOrDownloadRedirect(req, group.invite_code, downloadUrl);
  } catch (err) {
    return textResponse("Error", String(err), 500);
  }
});
