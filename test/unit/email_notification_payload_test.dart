import 'package:flutter_test/flutter_test.dart';
import 'package:unified_app/core/services/email_notification_service.dart';

void main() {
  group('EmailNotificationService.buildSendEmailPayload', () {
    test('uses recipientMemberId + groupId and omits to for registered group members', () {
      final payload = EmailNotificationService.buildSendEmailPayload(
        toEmail: 'should-be-ignored@example.com',
        recipientMemberId: 'mem-123',
        groupId: 'grp-456',
        subject: 'New Expense in Trip: Dinner (₹500.00)',
        bodyText: 'Dinner added',
        bodyHtml: '<p>Dinner added</p>',
        eventType: 'expense_added',
      );

      expect(payload['recipientMemberId'], 'mem-123');
      expect(payload['groupId'], 'grp-456');
      expect(payload.containsKey('to'), isFalse);
      expect(payload['eventType'], 'expense_added');
    });

    test('uses single to address when no recipientMemberId is provided', () {
      final payload = EmailNotificationService.buildSendEmailPayload(
        toEmail: 'friend@example.com',
        recipientName: 'Alex',
        subject: 'Friend request',
        bodyText: 'Hi Alex',
        bodyHtml: '<p>Hi Alex</p>',
        eventType: 'friend_request',
      );

      expect(payload['to'], 'friend@example.com');
      expect(payload.containsKey('recipientMemberId'), isFalse);
      expect(payload.containsKey('groupId'), isFalse);
    });
  });
}
