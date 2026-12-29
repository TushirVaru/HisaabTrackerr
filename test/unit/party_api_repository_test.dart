import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:unified_app/features/party/data/party_api_client.dart';
import 'package:unified_app/features/party/data/party_api_repository.dart';

void main() {
  group('PartyApiRepository money conversion', () {
    test('converts whole rupees to paise and back', () {
      expect(PartyApiRepository.rupeesToPaise(50), 5000);
      expect(PartyApiRepository.rupeesToPaise(100000), 10000000);
      expect(PartyApiRepository.rupeesToPaise('250'), 25000);
      expect(PartyApiRepository.paiseToRupees(5000), 50);
    });
  });

  group('PartyApiRepository server contract mapping', () {
    test('createIPO sends expectedAllotmentDate (camelCase)', () async {
      Map<String, dynamic>? sentBody;
      String? sentAuth;
      final client = PartyApiClient(
        baseUrl: 'https://example.netlify.app/api',
        readToken: () async => 'jwt-123',
        httpClient: MockClient((req) async {
          sentAuth = req.headers['Authorization'];
          sentBody = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response(jsonEncode({'success': true}), 200);
        }),
      );
      final repo = PartyApiRepository(client);

      await repo.createIPO(
        name: 'Acme IPO',
        type: 'mainboard',
        expectedAllotmentDate: DateTime(2026, 12, 30),
        applied: true,
      );

      expect(sentAuth, 'Bearer jwt-123');
      expect(sentBody?['expectedAllotmentDate'], '2026-12-30');
      expect(sentBody?.containsKey('expected_allotment_date'), isFalse);
      expect(sentBody?['name'], 'Acme IPO');
      expect(sentBody?['type'], 'mainboard');
      expect(sentBody?['applied'], isTrue);
    });

    test('mapAuditLogFromApi reads server entity and reason fields', () {
      final log = PartyApiRepository.mapAuditLogFromApi({
        'id': 'log-1',
        'actor': {
          'id': 'u-1',
          'username': 'tushir',
          'display_name': 'Tushir',
          'slot': 1,
          'role': 'member',
        },
        'action': 'create_ipo',
        'entity': 'ipo',
        'reason': 'Created IPO "Acme"',
        'created_at': '2026-12-29T00:00:00Z',
      });

      expect(log.entityType, 'ipo');
      expect(log.reason, 'Created IPO "Acme"');
      expect(log.actorId, 'u-1');
      expect(log.actorName, 'Tushir');
    });

    test('mapObligationFromApi converts rupees to paise and keys claim by obligationId', () {
      final ob = PartyApiRepository.mapObligationFromApi({
        'id': 'ob-99',
        'from_user': 'u-1',
        'to_user': 'u-2',
        'from': {'id': 'u-1', 'display_name': 'Tushir', 'username': 'tushir', 'slot': 1},
        'to': {'id': 'u-2', 'display_name': 'Darshan', 'username': 'darshan', 'slot': 2},
        'amount': 500,
        'kind': 'ipo',
        'ref_id': 'ipo-1',
        'status': 'pending',
        'claim': {
          'obligation_id': 'ob-99',
          'claimed_by': 'u-1',
          'claimed_by_name': 'Tushir',
          'claimed_at': '2026-12-29T00:00:00Z',
        },
        'approvals': [
          {'approver_id': 'u-2', 'approver_name': 'Darshan', 'approver_slot': 2},
        ],
        'created_at': '2026-12-28T00:00:00Z',
      });

      expect(ob.amount, 50000);
      expect(ob.fromName, 'Tushir');
      expect(ob.toName, 'Darshan');
      expect(ob.activeClaim, isNotNull);
      expect(ob.activeClaim!.id, 'ob-99');
      expect(ob.activeClaim!.approvals, ['u-2']);
    });

    test('mapPersonFromApi reads server voter_slot votes and detects already voted', () {
      final person = PartyApiRepository.mapPersonFromApi({
        'id': 'p-1',
        'name': 'Alex',
        'birth_day': 15,
        'birth_month': 8,
        'owner_slot': 1,
        'status': 'pending',
        'votes': [
          {'voter_slot': 2, 'vote': 'yes', 'voted_at': '2026-12-29T00:00:00Z'},
          {'voter_slot': 3, 'vote': 'no', 'voted_at': '2026-12-29T00:01:00Z'},
        ],
      });

      expect(person.votes, {'2': 'yes', '3': 'no'});
      // Current user on slot 2 has already voted; slot 1 is owner (not in votes).
      expect(person.votes.containsKey('2'), isTrue);
      expect(person.votes.containsKey('3'), isTrue);
      expect(person.votes.containsKey('1'), isFalse);
    });

    test('votePerson surfaces server already-voted 400 error', () async {
      final client = PartyApiClient(
        baseUrl: 'https://party-tracker.netlify.app/api',
        readToken: () async => 'jwt',
        httpClient: MockClient((_) async => http.Response(
              jsonEncode({'error': 'You have already voted'}),
              400,
            )),
      );
      await expectLater(
        () => PartyApiRepository(client).votePerson(personId: 'p-1', vote: 'yes'),
        throwsA(
          isA<PartyApiException>()
              .having((e) => e.statusCode, 'statusCode', 400)
              .having((e) => e.message, 'message', 'You have already voted'),
        ),
      );
    });

    test('fetchRulesConfig converts rupees to paise once', () async {
      final client = PartyApiClient(
        baseUrl: 'https://example.netlify.app/api',
        readToken: () async => 'jwt',
        httpClient: MockClient((_) async => http.Response(
              jsonEncode({
                'config': {
                  'mainboard_amount': 50,
                  'sme_threshold': 100000,
                  'sme_amount_below': 50,
                  'sme_amount_above': 100,
                  'birthday_amount': 100,
                  'special_party_amount': 200,
                }
              }),
              200,
            )),
      );
      final rules = await PartyApiRepository(client).fetchRulesConfig();
      expect(rules.mainboardAmount, 5000);
      expect(rules.smeThreshold, 10000000);
      expect(rules.smeAmountAbove, 10000);
      expect(rules.birthdayAmount, 10000);
      expect(rules.specialPartyAmount, 20000);
    });

    test('401 clears session via onUnauthorized callback', () async {
      var cleared = false;
      final client = PartyApiClient(
        baseUrl: 'https://example.netlify.app/api',
        readToken: () async => 'expired-jwt',
        onUnauthorized: () async {
          cleared = true;
        },
        httpClient: MockClient((_) async => http.Response(jsonEncode({'error': 'Unauthorized'}), 401)),
      );
      await expectLater(
        () => client.get('/obligations'),
        throwsA(isA<PartyApiException>().having((e) => e.isUnauthorized, 'isUnauthorized', isTrue)),
      );
      expect(cleared, isTrue);
    });

    test('empty baseUrl throws clear PartyApiException', () async {
      final client = PartyApiClient(
        baseUrl: '',
        readToken: () async => null,
        httpClient: MockClient((_) async => http.Response('{}', 200)),
      );
      await expectLater(
        () => client.get('/obligations'),
        throwsA(isA<PartyApiException>()),
      );
    });
  });
}
