import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

function renderHtml(title: string, message: string, _isSuccess: boolean): Response {
  const text = `${title}\n\n${message}\n\nYou can close this tab and return to HisaabTrackerr.`;
  return new Response(text, {
    status: 200,
    headers: { "Content-Type": "text/plain; charset=utf-8" },
  });
}

/** Handles 1-click accept/decline actions from friend request emails. */
serve(async (req: Request) => {
  try {
    const url = new URL(req.url);
    const requestId = (url.searchParams.get("id") ?? "").trim();
    const action = (url.searchParams.get("action") ?? "").trim().toLowerCase();

    if (!requestId || (action !== "accept" && action !== "reject" && action !== "decline")) {
      return renderHtml(
        "Invalid Link",
        "This friend request link is missing parameters or invalid.",
        false,
      );
    }

    const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
    if (!supabaseUrl || !serviceRoleKey) {
      return renderHtml(
        "Server Configuration Error",
        "Supabase environment variables are not configured.",
        false,
      );
    }

    const supabase = createClient(supabaseUrl, serviceRoleKey);

    const { data: row, error: fetchError } = await supabase
      .from("split_friends")
      .select("id, user_id, friend_id, friend_name, contact_info, status")
      .eq("id", requestId)
      .maybeSingle();

    if (fetchError || !row) {
      return renderHtml(
        "Request Not Found",
        "This friend request may have already been cancelled or removed.",
        false,
      );
    }

    if (action === "accept") {
      // If the recipient's email matches an existing profile, link friend_id automatically
      let resolvedFriendId = row.friend_id;
      if (!resolvedFriendId && row.contact_info && row.contact_info.includes("@")) {
        const { data: prof } = await supabase
          .from("profiles")
          .select("id")
          .ilike("email", row.contact_info.trim())
          .maybeSingle();
        if (prof?.id) resolvedFriendId = prof.id;
      }

      const { error: updateErr } = await supabase
        .from("split_friends")
        .update({
          status: "accepted",
          ...(resolvedFriendId ? { friend_id: resolvedFriendId } : {}),
        })
        .eq("id", requestId);

      if (updateErr) {
        return renderHtml("Error", updateErr.message, false);
      }

      // Notify the requester in-app
      if (row.user_id) {
        try {
          await supabase.from("notifications").insert({
            user_id: row.user_id,
            module: "split",
            title: "Friend Request Accepted",
            body: `${row.friend_name || row.contact_info || "Your friend"} accepted your friend request on Split`,
            is_read: false,
          });
        } catch (_) {}
      }

      return renderHtml(
        "Friend Request Accepted",
        "You are now connected on HisaabTrackerr Split! You can return to the app to view shared expenses.",
        true,
      );
    } else {
      const { error: delErr } = await supabase
        .from("split_friends")
        .delete()
        .eq("id", requestId);

      if (delErr) {
        return renderHtml("Error", delErr.message, false);
      }

      return renderHtml(
        "Friend Request Declined",
        "The friend request has been declined and removed.",
        false,
      );
    }
  } catch (err) {
    return renderHtml("Error", String(err), false);
  }
});
