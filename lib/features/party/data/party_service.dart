import 'package:supabase_flutter/supabase_flutter.dart';
import '../domain/entities/party_models.dart';

class PartyService {
  final SupabaseClient _client;

  PartyService(this._client);

  /// Check if current user is a party member
  Future<PartyMember?> getMemberInfo(String userId) async {
    final response = await _client
        .from('party.members')
        .select('*, profiles(username, display_name)')
        .eq('user_id', userId)
        .maybeSingle();

    if (response == null) return null;

    final profiles = response['profiles'] as Map<String, dynamic>;
    return PartyMember(
      userId: response['user_id'],
      slot: response['slot'],
      role: response['role'],
      username: profiles['username'],
      displayName: profiles['display_name'],
    );
  }

  /// Get all party members
  Future<List<PartyMember>> getMembers() async {
    final response = await _client
        .from('party.members')
        .select('*, profiles(username, display_name)');

    return (response as List).map((json) {
      final profiles = json['profiles'] as Map<String, dynamic>;
      return PartyMember(
        userId: json['user_id'],
        slot: json['slot'],
        role: json['role'],
        username: profiles['username'],
        displayName: profiles['display_name'],
      );
    }).toList();
  }

  /// Get pending birthday entries
  Future<List<PartyPerson>> getPendingPersons() async {
    final response = await _client
        .from('party.persons')
        .select()
        .eq('status', 'pending');

    return (response as List).map((json) => PartyPerson.fromJson(json)).toList();
  }

  /// Get open IPOs
  Future<List<PartyIPO>> getOpenIPOs() async {
    final response = await _client
        .from('party.ipos')
        .select()
        .eq('status', 'open');

    return (response as List).map((json) => PartyIPO.fromJson(json)).toList();
  }

  /// Get user obligations
  Future<List<PartyObligation>> getObligations(String userId) async {
    final response = await _client
        .from('party.obligations')
        .select()
        .or('from_user.eq.$userId,to_user.eq.$userId');

    return (response as List).map((json) => PartyObligation.fromJson(json)).toList();
  }

  /// Vote on a birthday entry
  Future<void> voteOnPerson(String personId, String vote) async {
    await _client.from('party.votes').insert({
      'person_id': personId,
      'voter_id': _client.auth.currentUser!.id,
      'vote': vote,
    });
  }

  /// Claim an obligation as given
  Future<void> markObligationGiven(String obligationId) async {
    await _client
        .from('party.obligations')
        .update({'status': 'given'})
        .eq('id', obligationId);
  }
}
