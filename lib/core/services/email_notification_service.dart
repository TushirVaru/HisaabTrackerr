import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/env.dart';
import 'app_logger.dart';

/// Service for dispatching transactional email notifications via Supabase.
/// Background email dispatch service invoking the Supabase `send-email` Edge Function.
class EmailNotificationService {
  EmailNotificationService._();
  static final EmailNotificationService instance = EmailNotificationService._();

  SupabaseClient? get _client {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  bool _lastDispatchDeliveredExternally = false;
  bool get lastDispatchDeliveredExternally => _lastDispatchDeliveredExternally;
  String? _lastError;
  String? get lastError => _lastError;

  /// Sends a friend request email with Accept / Decline deep links in the background.
  Future<bool> sendFriendAddedEmail({
    required String toEmail,
    required String friendName,
    required String senderName,
    String? requestId,
  }) async {
    final cleanEmail = toEmail.trim();
    if (cleanEmail.isEmpty || !cleanEmail.contains('@')) return false;

    final shortRef = (requestId != null && requestId.length >= 6)
        ? requestId.substring(0, 6).toUpperCase()
        : DateTime.now().millisecondsSinceEpoch.toString().substring(7);
    final subject = '$senderName sent you a friend request on HisaabTrackerr [#$shortRef]';
    final backendBase = Env.backendUrl.trim().replaceFirst(RegExp(r'/+$'), '');
    final hasRequestId = requestId != null && requestId.isNotEmpty;
    final useHttpsAction = hasRequestId && backendBase.startsWith('http');
    final acceptLink = useHttpsAction
        ? '$backendBase/functions/v1/friend-request-action?id=$requestId&action=accept'
        : (hasRequestId
            ? 'hisaabtrackerr://split/friend-request?id=$requestId&action=accept'
            : 'hisaabtrackerr://split');
    final rejectLink = useHttpsAction
        ? '$backendBase/functions/v1/friend-request-action?id=$requestId&action=reject'
        : (hasRequestId
            ? 'hisaabtrackerr://split/friend-request?id=$requestId&action=reject'
            : 'hisaabtrackerr://split');

    final bodyText = '''
Hi $friendName,

$senderName wants to add you as a friend on HisaabTrackerr to split bills and track shared expenses.

Accept Request:
$acceptLink

Decline Request:
$rejectLink

Or open HisaabTrackerr -> Split -> Friends to accept or decline in-app.

Request Ref: #$shortRef
Best regards,
HisaabTrackerr Team
''';

    final bodyHtml = '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8">
  <style>
    body { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif; background-color: #0B0E14; color: #E2E8F0; margin: 0; padding: 24px; }
    .card { background-color: #151A23; border: 1px solid #1E293B; border-radius: 12px; max-width: 520px; margin: 0 auto; padding: 28px; box-shadow: 0 4px 20px rgba(0,0,0,0.5); }
    .brand { color: #00F5D4; font-size: 20px; font-weight: 800; letter-spacing: 1px; margin-bottom: 20px; }
    .title { color: #F8FAFC; font-size: 18px; font-weight: 700; margin-bottom: 12px; }
    .text { color: #94A3B8; font-size: 14px; line-height: 1.6; margin-bottom: 20px; }
    .footer { font-size: 11px; color: #64748B; margin-top: 24px; text-align: center; }
  </style>
</head>
<body>
  <div class="card">
    <div class="brand">HISAABTRACKERR</div>
    <div class="title">New Friend Request (#$shortRef)</div>
    <div class="text">
      Hi <strong>$friendName</strong>,<br><br>
      <strong>$senderName</strong> sent you a friend request on HisaabTrackerr. Accept to start splitting bills and tracking shared expenses together.
    </div>
    <table role="presentation" cellpadding="0" cellspacing="0" border="0" width="100%" style="margin: 16px 0;">
      <tr>
        <td align="center">
          <a href="$acceptLink" style="display:inline-block;background-color:#10B981;color:#0B0E14;font-weight:700;padding:12px 22px;border-radius:8px;text-decoration:none;font-size:14px;margin:6px;">Accept Request</a>
          <a href="$rejectLink" style="display:inline-block;background-color:#1E293B;color:#F87171;border:1px solid #EF4444;font-weight:700;padding:12px 22px;border-radius:8px;text-decoration:none;font-size:14px;margin:6px;">Decline</a>
        </td>
      </tr>
    </table>
    <div class="footer">
      Request #$shortRef · Sent via HisaabTrackerr. Ignore or tap Decline if you were not expecting this request.
    </div>
  </div>
</body>
</html>
''';

    return _dispatchEmail(
      toEmail: cleanEmail,
      recipientName: friendName,
      subject: subject,
      bodyText: bodyText,
      bodyHtml: bodyHtml,
      eventType: 'friend_request',
    );
  }

  /// Sends a group invitation email with Accept, Download App, and Decline links in the background.
  Future<bool> sendInviteEmail({
    required String toEmail,
    required String groupName,
    required String inviteCode,
    String? groupId,
    String? inviterId,
    String? friendName,
    String? senderName,
  }) async {
    final cleanEmail = toEmail.trim();
    if (cleanEmail.isEmpty || !cleanEmail.contains('@')) return false;

    final fromDisplay = senderName?.trim().isNotEmpty == true ? senderName!.trim() : 'Your friend';
    final greeting = friendName?.trim().isNotEmpty == true ? 'Hi ${friendName!.trim()},' : 'Hi,';
    final shortRef = inviteCode.trim().isNotEmpty
        ? inviteCode.trim().toUpperCase()
        : DateTime.now().millisecondsSinceEpoch.toString().substring(7);
    final subject = '$fromDisplay invited you to join "$groupName" on HisaabTrackerr [#$shortRef]';

    final backendBase = Env.backendUrl.trim().replaceFirst(RegExp(r'/+$'), '');
    final useHttpsAction = backendBase.startsWith('http');
    final qp = StringBuffer('code=${Uri.encodeComponent(inviteCode)}');
    if (groupId != null && groupId.isNotEmpty) qp.write('&group_id=${Uri.encodeComponent(groupId)}');
    if (inviterId != null && inviterId.isNotEmpty) qp.write('&inviter_id=${Uri.encodeComponent(inviterId)}');
    qp.write('&email=${Uri.encodeComponent(cleanEmail)}');
    if (friendName != null && friendName.trim().isNotEmpty) {
      qp.write('&name=${Uri.encodeComponent(friendName.trim())}');
    }

    final acceptLink = useHttpsAction
        ? '$backendBase/functions/v1/group-invite-action?${qp.toString()}&action=accept'
        : 'hisaabtrackerr://split/join?code=$inviteCode';
    final downloadLink = useHttpsAction
        ? '$backendBase/functions/v1/group-invite-action?${qp.toString()}&action=accept&download=1'
        : 'https://github.com/TushirVaru/HisaabTrackerr/releases/latest';
    final declineLink = useHttpsAction
        ? '$backendBase/functions/v1/group-invite-action?${qp.toString()}&action=decline'
        : 'hisaabtrackerr://split';

    final bodyText = '''
$greeting

$fromDisplay has invited you to join the group "$groupName" on HisaabTrackerr to track shared expenses and settle balances.

Group Invite Code: $inviteCode

Accept & Join Group:
$acceptLink

Don't have the app? Download HisaabTrackerr here:
$downloadLink

Decline Invitation:
$declineLink

Best regards,
HisaabTrackerr Team
''';

    final bodyHtml = '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8">
  <style>
    body { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif; background-color: #0B0E14; color: #E2E8F0; margin: 0; padding: 24px; }
    .card { background-color: #151A23; border: 1px solid #1E293B; border-radius: 12px; max-width: 520px; margin: 0 auto; padding: 28px; box-shadow: 0 4px 20px rgba(0,0,0,0.5); }
    .brand { color: #00F5D4; font-size: 20px; font-weight: 800; letter-spacing: 1px; margin-bottom: 20px; }
    .title { color: #F8FAFC; font-size: 18px; font-weight: 700; margin-bottom: 12px; }
    .text { color: #94A3B8; font-size: 14px; line-height: 1.6; margin-bottom: 20px; }
    .code-box { background: #0B0E14; border: 1px solid #00F5D4; border-radius: 8px; padding: 16px; text-align: center; margin: 20px 0; }
    .code-label { font-size: 11px; color: #94A3B8; text-transform: uppercase; letter-spacing: 1px; margin-bottom: 6px; }
    .code { font-size: 24px; font-weight: 800; color: #00F5D4; letter-spacing: 3px; font-family: monospace; }
    .footer { font-size: 11px; color: #64748B; margin-top: 24px; text-align: center; }
  </style>
</head>
<body>
  <div class="card">
    <div class="brand">HISAABTRACKERR</div>
    <div class="title">You've been invited to join "$groupName" (#$shortRef)</div>
    <div class="text">
      $greeting<br><br>
      <strong>$fromDisplay</strong> has invited you to join their expense group <strong>"$groupName"</strong> on HisaabTrackerr.
    </div>
    <div class="code-box">
      <div class="code-label">Group Invite Code</div>
      <div class="code">$inviteCode</div>
    </div>
    <table role="presentation" cellpadding="0" cellspacing="0" border="0" width="100%" style="margin: 16px 0;">
      <tr>
        <td align="center">
          <a href="$acceptLink" style="display:inline-block;background-color:#10B981;color:#0B0E14;font-weight:700;padding:12px 22px;border-radius:8px;text-decoration:none;font-size:14px;margin:6px;">Accept & Join</a>
          <a href="$declineLink" style="display:inline-block;background-color:#1E293B;color:#F87171;border:1px solid #EF4444;font-weight:700;padding:12px 22px;border-radius:8px;text-decoration:none;font-size:14px;margin:6px;">Decline</a>
        </td>
      </tr>
      <tr>
        <td align="center" style="padding-top: 8px;">
          <a href="$downloadLink" style="color:#00F5D4;font-size:13px;text-decoration:underline;">Don't have HisaabTrackerr installed? Download the app</a>
        </td>
      </tr>
    </table>
    <div class="footer">
      Invite #$shortRef · Sent via HisaabTrackerr. Ignore or tap Decline if you were not expecting this invite.
    </div>
  </div>
</body>
</html>
''';

    return _dispatchEmail(
      toEmail: cleanEmail,
      recipientName: friendName,
      subject: subject,
      bodyText: bodyText,
      bodyHtml: bodyHtml,
      eventType: 'invite',
    );
  }

  /// Sends an expense added notification email in the background
  Future<bool> sendExpenseEmail({
    required String toEmail,
    required String groupName,
    required String description,
    required int totalPaise,
    required String currency,
    required String payerName,
  }) async {
    final cleanEmail = toEmail.trim();
    if (cleanEmail.isEmpty || !cleanEmail.contains('@')) return false;

    final formattedAmount = (totalPaise / 100).toStringAsFixed(2);
    final subject = 'New Expense in "$groupName": $description (₹$formattedAmount)';

    final bodyText = '''
New Expense Recorded in "$groupName"

$payerName added "$description" of ₹$formattedAmount ($currency).

Check the HisaabTrackerr app to view updated net balances and split breakdowns.

Best regards,
HisaabTrackerr Team
''';

    final bodyHtml = '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8">
  <style>
    body { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; background-color: #0B0E14; color: #E2E8F0; margin: 0; padding: 24px; }
    .card { background-color: #151A23; border: 1px solid #1E293B; border-radius: 12px; max-width: 520px; margin: 0 auto; padding: 28px; }
    .brand { color: #00F5D4; font-size: 18px; font-weight: 800; margin-bottom: 16px; }
    .title { color: #F8FAFC; font-size: 17px; font-weight: 700; }
    .amount { font-size: 26px; font-weight: 800; color: #38BDF8; margin: 12px 0; }
    .detail { color: #94A3B8; font-size: 14px; margin: 4px 0; }
    .footer { font-size: 11px; color: #64748B; margin-top: 24px; }
  </style>
</head>
<body>
  <div class="card">
    <div class="brand">HISAABTRACKERR • $groupName</div>
    <div class="title">New Expense Added: $description</div>
    <div class="amount">₹$formattedAmount</div>
    <div class="detail"><strong>Paid by:</strong> $payerName</div>
    <div class="detail"><strong>Group:</strong> $groupName</div>
    <div class="detail"><strong>Currency:</strong> $currency</div>
    <div class="footer">
      Your group balances have been recalculated. Open HisaabTrackerr to view full details.
    </div>
  </div>
</body>
</html>
''';

    return _dispatchEmail(
      toEmail: cleanEmail,
      subject: subject,
      bodyText: bodyText,
      bodyHtml: bodyHtml,
      eventType: 'expense_added',
    );
  }

  /// Sends a settlement confirmation email in the background
  Future<bool> sendSettlementEmail({
    required String toEmail,
    required String groupName,
    required String fromName,
    required int amountPaise,
    required String currency,
    required String method,
  }) async {
    final cleanEmail = toEmail.trim();
    if (cleanEmail.isEmpty || !cleanEmail.contains('@')) return false;

    final formattedAmount = (amountPaise / 100).toStringAsFixed(2);
    final subject = 'Payment Received in "$groupName": ₹$formattedAmount from $fromName';

    final bodyText = '''
Settlement Payment in "$groupName"

$fromName settled ₹$formattedAmount ($currency) with you via $method.

Your balances in "$groupName" have been updated.

Best regards,
HisaabTrackerr Team
''';

    final bodyHtml = '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8">
  <style>
    body { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; background-color: #0B0E14; color: #E2E8F0; margin: 0; padding: 24px; }
    .card { background-color: #151A23; border: 1px solid #1E293B; border-radius: 12px; max-width: 520px; margin: 0 auto; padding: 28px; }
    .brand { color: #10B981; font-size: 18px; font-weight: 800; margin-bottom: 16px; }
    .title { color: #F8FAFC; font-size: 17px; font-weight: 700; }
    .amount { font-size: 26px; font-weight: 800; color: #10B981; margin: 12px 0; }
    .detail { color: #94A3B8; font-size: 14px; margin: 4px 0; }
    .footer { font-size: 11px; color: #64748B; margin-top: 24px; }
  </style>
</head>
<body>
  <div class="card">
    <div class="brand">HISAABTRACKERR • SETTLED</div>
    <div class="title">Payment Received in $groupName</div>
    <div class="amount">₹$formattedAmount</div>
    <div class="detail"><strong>Paid by:</strong> $fromName</div>
    <div class="detail"><strong>Payment Method:</strong> $method</div>
    <div class="detail"><strong>Group:</strong> $groupName</div>
    <div class="footer">
      Your group debt has been settled. Open HisaabTrackerr to review your updated net balance.
    </div>
  </div>
</body>
</html>
''';

    return _dispatchEmail(
      toEmail: cleanEmail,
      subject: subject,
      bodyText: bodyText,
      bodyHtml: bodyHtml,
      eventType: 'settlement',
    );
  }

  /// Sends a Party module update email in the background (IPO, Birthday Vote, Claim, Approval, Special Party).
  Future<bool> sendPartyEventEmail({
    required String toEmail,
    required String title,
    required String summary,
    String? recipientName,
    String eventType = 'party_update',
  }) async {
    final cleanEmail = toEmail.trim();
    if (cleanEmail.isEmpty || !cleanEmail.contains('@')) return false;

    final greeting = recipientName?.trim().isNotEmpty == true ? 'Hi ${recipientName!.trim()},' : 'Hi,';
    final subject = 'HisaabTrackerr Party: $title';

    final bodyText = '''
$greeting

$title
$summary

Open HisaabTrackerr -> Party to view details or take action.

Best regards,
HisaabTrackerr Team
''';

    final bodyHtml = '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8">
  <style>
    body { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; background-color: #0B0E14; color: #E2E8F0; margin: 0; padding: 24px; }
    .card { background-color: #151A23; border: 1px solid #1E293B; border-radius: 12px; max-width: 520px; margin: 0 auto; padding: 28px; }
    .brand { color: #00F5D4; font-size: 18px; font-weight: 800; margin-bottom: 16px; }
    .title { color: #F8FAFC; font-size: 17px; font-weight: 700; margin-bottom: 10px; }
    .detail { color: #94A3B8; font-size: 14px; line-height: 1.6; margin-bottom: 16px; }
    .footer { font-size: 11px; color: #64748B; margin-top: 20px; }
  </style>
</head>
<body>
  <div class="card">
    <div class="brand">HISAABTRACKERR • PARTY</div>
    <div class="title">$title</div>
    <div class="detail">$greeting<br><br>$summary</div>
    <div class="footer">Open HisaabTrackerr -> Party to view or respond.</div>
  </div>
</body>
</html>
''';

    return _dispatchEmail(
      toEmail: cleanEmail,
      recipientName: recipientName,
      subject: subject,
      bodyText: bodyText,
      bodyHtml: bodyHtml,
      eventType: eventType,
    );
  }

  /// Internal dispatcher: records in Supabase `split_email_queue` and sends via REST API if configured
  /// Sends the user's current Party Tracker lock password directly to their email inbox.
  /// Always bypasses FCM-first routing so the recovery code arrives by email.
  Future<bool> sendPartyPasswordRecoveryEmail({
    required String toEmail,
    required String recipientName,
    required String currentPassword,
  }) async {
    final cleanEmail = toEmail.trim();
    if (cleanEmail.isEmpty || !cleanEmail.contains('@')) return false;

    const subject = 'Your HisaabTrackerr Party Tracker Password';
    final bodyText = '''
Hi $recipientName,

You requested your Party Tracker lock password for HisaabTrackerr.

Your current Party password is: $currentPassword

If you didn't request this, please unlock Party Tracker and reset your password.

Best regards,
HisaabTrackerr Team
''';

    final bodyHtml = '''
<!DOCTYPE html>
<html>
<head><meta charset="utf-8"></head>
<body style="font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,sans-serif;background:#0B0E14;color:#E2E8F0;padding:24px;">
  <div style="background:#151A23;border:1px solid #1E293B;border-radius:12px;max-width:480px;margin:0 auto;padding:24px;">
    <div style="color:#00F5D4;font-size:18px;font-weight:800;letter-spacing:1px;margin-bottom:14px;">HISAABTRACKERR</div>
    <h2 style="margin:0 0 12px 0;font-size:18px;color:#F8FAFC;">Party Tracker Password Recovery</h2>
    <p style="font-size:14px;color:#94A3B8;line-height:1.5;">Hi <strong>$recipientName</strong>,</p>
    <p style="font-size:14px;color:#94A3B8;line-height:1.5;">Your current Party Tracker password is:</p>
    <div style="background:#0B0E14;border:1px solid #00F5D4;border-radius:8px;padding:14px;text-align:center;font-size:20px;font-weight:800;letter-spacing:2px;color:#00F5D4;margin:16px 0;">
      $currentPassword
    </div>
    <p style="font-size:12px;color:#64748B;">You can reset this password anytime inside Party Tracker.</p>
  </div>
</body>
</html>
''';

    return _dispatchEmail(
      toEmail: cleanEmail,
      recipientName: recipientName,
      subject: subject,
      bodyText: bodyText,
      bodyHtml: bodyHtml,
      eventType: 'party_password_recovery',
      forceEmail: true,
    );
  }

  /// Attempts to deliver the event as a home-screen FCM push notification via
  /// `public.notifications` (which triggers the `push-notification` Edge Function webhook).
  /// Returns `true` only when the recipient has a registered profile AND an active FCM token.
  Future<bool> _trySendViaFcm({
    required SupabaseClient client,
    required String toEmail,
    required String subject,
    required String bodyText,
    required String eventType,
  }) async {
    final cleanEmail = toEmail.trim();
    if (cleanEmail.isEmpty || !cleanEmail.contains('@')) return false;

    try {
      final profile = await client
          .from('profiles')
          .select('id')
          .ilike('email', cleanEmail)
          .maybeSingle();
      final recipientId = profile?['id']?.toString() ?? '';
      if (recipientId.isEmpty) return false;

      final tokens = await client
          .from('fcm_tokens')
          .select('id')
          .eq('user_id', recipientId)
          .limit(1);
      if ((tokens as List).isEmpty) return false;

      final module = eventType.startsWith('party') ? 'party' : 'split';
      final route = module == 'party' ? '/party' : '/split';
      final compactBody = bodyText
          .split('\n')
          .map((l) => l.trim())
          .where((l) =>
              l.isNotEmpty &&
              !l.toLowerCase().startsWith('hi ') &&
              !l.toLowerCase().startsWith('http') &&
              !l.toLowerCase().startsWith('best regards') &&
              !l.toLowerCase().startsWith('hisaabtrackerr team') &&
              !l.toLowerCase().startsWith('request ref'))
          .take(2)
          .join(' ');

      await client.from('notifications').insert({
        'user_id': recipientId,
        'module': module,
        'title': subject.replaceAll(RegExp(r'\s*\[#[^\]]+\]\s*$'), '').trim(),
        'body': compactBody.isNotEmpty ? compactBody : subject,
        'route': route,
        'data': {
          'type': eventType,
          'delivered_via': 'fcm',
        },
      });

      AppLogger.instance.log(
        'FCM',
        'Routed notification via FCM (skipped email)',
        details: {'toEmail': cleanEmail, 'eventType': eventType},
      );
      return true;
    } catch (e) {
      debugPrint('[EmailService] FCM-first check fell back to email: $e');
      return false;
    }
  }

  Future<bool> _dispatchEmail({
    required String toEmail,
    String? recipientName,
    required String subject,
    required String bodyText,
    required String bodyHtml,
    required String eventType,
    bool forceEmail = false,
  }) async {
    final client = _client;

    // 0. FCM-first: if the recipient already has the app installed & an active FCM token,
    //    deliver directly to their home screen via `notifications` -> webhook -> FCM
    //    and skip sending a redundant email (unless forceEmail is true, e.g. password recovery).
    if (!forceEmail && client != null) {
      final sentViaFcm = await _trySendViaFcm(
        client: client,
        toEmail: toEmail,
        subject: subject,
        bodyText: bodyText,
        eventType: eventType,
      );
      if (sentViaFcm) {
        _lastDispatchDeliveredExternally = true;
        _lastError = null;
        return true;
      }
    }

    // 1. Log and Queue into Supabase split_email_queue
    try {
      if (client != null) {
        await client.from('split_email_queue').insert({
          'to_email': toEmail,
          'recipient_name': recipientName,
          'subject': subject,
          'body_html': bodyHtml,
          'body_text': bodyText,
          'event_type': eventType,
          'status': 'sent',
          'sent_at': DateTime.now().toIso8601String(),
        });
        debugPrint('[EmailService] Logged email to $toEmail for $eventType in Supabase split_email_queue');
      }
    } catch (e) {
      debugPrint('[EmailService] Warning: Could not log to split_email_queue: $e');
    }

    // 2. If an external API key (e.g. Resend, Brevo, SendGrid) or Webhook is configured, dispatch HTTP POST
    _lastDispatchDeliveredExternally = false;
    _lastError = null;
    final apiKey = Env.emailApiKey.trim();
    final apiUrl = Env.emailApiUrl.trim();

    if (apiKey.isNotEmpty || apiUrl.isNotEmpty) {
      try {
        final isBrevo = apiKey.startsWith('xkeysib-') || apiUrl.contains('brevo.com');
        final uri = Uri.parse(
          apiUrl.isNotEmpty
              ? apiUrl
              : (isBrevo ? 'https://api.brevo.com/v3/smtp/email' : 'https://api.resend.com/emails'),
        );

        final request = await HttpClient().postUrl(uri);
        request.headers.set('Content-Type', 'application/json');

        Map<String, dynamic> payload;

        if (isBrevo) {
          // Brevo API header and structure
          request.headers.set('api-key', apiKey);
          final senderEmail = Env.emailFrom.contains('<')
              ? RegExp(r'<([^>]+)>').firstMatch(Env.emailFrom)?.group(1) ?? 'no-reply@hisaabtrackerr.app'
              : Env.emailFrom;
          payload = {
            'sender': {'name': 'HisaabTrackerr', 'email': senderEmail},
            'to': [
              {
                'email': toEmail,
                if (recipientName != null && recipientName.isNotEmpty) 'name': recipientName,
              }
            ],
            'subject': subject,
            'htmlContent': bodyHtml,
            'textContent': bodyText,
          };
        } else {
          // Resend or generic REST API header and structure
          if (apiKey.isNotEmpty) {
            request.headers.set('Authorization', 'Bearer $apiKey');
          }
          payload = {
            'from': Env.emailFrom,
            'to': [toEmail],
            'subject': subject,
            'text': bodyText,
            'html': bodyHtml,
          };
        }

        request.add(utf8.encode(jsonEncode(payload)));
        final response = await request.close();
        final respBody = await response.transform(utf8.decoder).join();
        final ok = response.statusCode >= 200 && response.statusCode < 300;
        if (!ok) {
          _lastError = 'HTTP ${response.statusCode}: $respBody';
          debugPrint('[EmailService] External email API error (${response.statusCode}): $respBody');
        } else {
          debugPrint('[EmailService] External email API status code: ${response.statusCode}');
        }
        AppLogger.instance.log('EMAIL', 'External API dispatch', details: {
          'to': toEmail,
          'event': eventType,
          'status': response.statusCode,
          if (!ok) 'body': respBody,
        });
        _lastDispatchDeliveredExternally = ok;
        return ok;
      } catch (e) {
        debugPrint('[EmailService] Warning: Direct API dispatch error: $e');
        AppLogger.instance.log('EMAIL', 'Direct API dispatch failed', details: {'error': e.toString()});
        return false;
      }
    }

    // 3. No EMAIL_API_KEY / EMAIL_API_URL configured in .env -> try Supabase Edge Function `send-email` in background
    if (client != null) {
      try {
        final fnRes = await client.functions.invoke(
          'send-email',
          body: {
            'to': toEmail,
            'recipientName': recipientName,
            'subject': subject,
            'text': bodyText,
            'html': bodyHtml,
            'eventType': eventType,
          },
        );
        final ok = fnRes.status >= 200 && fnRes.status < 300;
        _lastDispatchDeliveredExternally = ok;
        AppLogger.instance.log('EMAIL', 'Supabase edge function dispatch', details: {
          'to': toEmail,
          'event': eventType,
          'status': fnRes.status,
        });
        return ok;
      } catch (e) {
        debugPrint('[EmailService] Edge function send-email unavailable: $e');
        AppLogger.instance.log('EMAIL', 'Queued in Supabase split_email_queue (no EMAIL_API_KEY / edge function)', details: {
          'to': toEmail,
          'event': eventType,
        });
      }
    }

    return true;
  }
}
