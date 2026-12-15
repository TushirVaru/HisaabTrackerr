import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/env.dart';

/// Service for dispatching transactional email notifications via Supabase.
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

  /// Sends a friend request email with Accept / Decline deep links in the background.
  Future<bool> sendFriendAddedEmail({
    required String toEmail,
    required String friendName,
    required String senderName,
    String? requestId,
  }) async {
    final cleanEmail = toEmail.trim();
    if (cleanEmail.isEmpty || !cleanEmail.contains('@')) return false;

    final subject = '$senderName sent you a friend request on HisaabTrackerr';
    final acceptLink = requestId != null && requestId.isNotEmpty
        ? 'hisaabtrackerr://split/friend-request?id=$requestId&action=accept'
        : 'hisaabtrackerr://split';
    final rejectLink = requestId != null && requestId.isNotEmpty
        ? 'hisaabtrackerr://split/friend-request?id=$requestId&action=reject'
        : 'hisaabtrackerr://split';

    final bodyText = '''
Hi $friendName,

$senderName wants to add you as a friend on HisaabTrackerr to split bills and track shared expenses.

Accept Request:
$acceptLink

Decline Request:
$rejectLink

Or open HisaabTrackerr -> Split -> Friends to accept or decline in-app.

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
    .btn-accept { display: inline-block; background-color: #10B981; color: #0B0E14; font-weight: 700; padding: 12px 22px; border-radius: 8px; text-decoration: none; font-size: 14px; margin: 6px; }
    .btn-decline { display: inline-block; background-color: #1E293B; color: #F87171; border: 1px solid #EF4444; font-weight: 700; padding: 12px 22px; border-radius: 8px; text-decoration: none; font-size: 14px; margin: 6px; }
    .footer { font-size: 11px; color: #64748B; margin-top: 24px; text-align: center; }
  </style>
</head>
<body>
  <div class="card">
    <div class="brand">HISAABTRACKERR</div>
    <div class="title">New Friend Request</div>
    <div class="text">
      Hi <strong>$friendName</strong>,<br><br>
      <strong>$senderName</strong> sent you a friend request on HisaabTrackerr. Accept to start splitting bills and tracking shared expenses together.
    </div>
    <div style="text-align: center;">
      <a href="$acceptLink" class="btn-accept">Accept Request</a>
      <a href="$rejectLink" class="btn-decline">Decline</a>
    </div>
    <div class="footer">
      Sent automatically via HisaabTrackerr. Ignore or tap Decline if you were not expecting this request.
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

  /// Sends a group invitation email in the background without opening the user's mail app
  Future<bool> sendInviteEmail({
    required String toEmail,
    required String groupName,
    required String inviteCode,
    String? friendName,
    String? senderName,
  }) async {
    final cleanEmail = toEmail.trim();
    if (cleanEmail.isEmpty || !cleanEmail.contains('@')) return false;

    final fromDisplay = senderName?.trim().isNotEmpty == true ? senderName!.trim() : 'Your friend';
    final greeting = friendName?.trim().isNotEmpty == true ? 'Hi ${friendName!.trim()},' : 'Hi,';
    final subject = '$fromDisplay invited you to join "$groupName" on HisaabTrackerr';

    final inviteLink = 'hisaabtrackerr://split/join?code=$inviteCode';

    final bodyText = '''
$greeting

$fromDisplay has invited you to join the group "$groupName" on HisaabTrackerr to track shared expenses and settle balances.

Group Invite Code: $inviteCode
Direct Join Link: $inviteLink

Open the HisaabTrackerr app to join and start splitting expenses effortlessly.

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
    .code-box { background: #0B0E14; border: 1px solid #00F5D4; border-radius: 8px; padding: 16px; text-align: center; margin: 24px 0; }
    .code-label { font-size: 11px; color: #94A3B8; text-transform: uppercase; letter-spacing: 1px; margin-bottom: 6px; }
    .code { font-size: 24px; font-weight: 800; color: #00F5D4; letter-spacing: 3px; font-family: monospace; }
    .btn { display: inline-block; background-color: #00F5D4; color: #0B0E14; font-weight: 700; padding: 12px 24px; border-radius: 8px; text-decoration: none; font-size: 14px; margin-top: 10px; }
    .footer { font-size: 11px; color: #64748B; margin-top: 24px; text-align: center; }
  </style>
</head>
<body>
  <div class="card">
    <div class="brand">HISAABTRACKERR</div>
    <div class="title">You've been invited to join "$groupName"</div>
    <div class="text">
      $greeting<br><br>
      <strong>$fromDisplay</strong> has invited you to join their expense group <strong>"$groupName"</strong> on HisaabTrackerr.
    </div>
    <div class="code-box">
      <div class="code-label">Group Invite Code</div>
      <div class="code">$inviteCode</div>
    </div>
    <div style="text-align: center;">
      <a href="$inviteLink" class="btn">Open App to Join Group</a>
    </div>
    <div class="footer">
      Sent automatically via HisaabTrackerr. No action needed if you were not expecting this invite.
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

  /// Internal dispatcher: records in Supabase `split_email_queue` and sends via REST API if configured
  Future<bool> _dispatchEmail({
    required String toEmail,
    String? recipientName,
    required String subject,
    required String bodyText,
    required String bodyHtml,
    required String eventType,
  }) async {
    final client = _client;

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
        debugPrint('[EmailService] External email API status code: ${response.statusCode}');
        final ok = response.statusCode >= 200 && response.statusCode < 300;
        _lastDispatchDeliveredExternally = ok;
        return ok;
      } catch (e) {
        debugPrint('[EmailService] Warning: Direct API dispatch error: $e');
        return false;
      }
    }

    return true;
  }
}
