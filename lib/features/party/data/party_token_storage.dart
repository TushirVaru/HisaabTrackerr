import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Non-sensitive metadata for the signed-in PartyTracker API user.
class PartySessionUser {
  final String id;
  final String username;
  final String displayName;
  final String role;
  final int? slot;
  final bool emailVerified;
  final bool mustChangeCredentials;

  const PartySessionUser({
    required this.id,
    required this.username,
    required this.displayName,
    required this.role,
    this.slot,
    this.emailVerified = false,
    this.mustChangeCredentials = false,
  });

  factory PartySessionUser.fromJson(Map<String, dynamic> json) {
    return PartySessionUser(
      id: (json['id'] ?? '').toString(),
      username: (json['username'] ?? '').toString(),
      displayName: (json['displayName'] ?? json['display_name'] ?? json['username'] ?? '').toString(),
      role: (json['role'] ?? 'member').toString(),
      slot: (json['slot'] as num?)?.toInt(),
      emailVerified: json['emailVerified'] == true || json['email_verified'] == true,
      mustChangeCredentials: json['mustChangeCredentials'] == true || json['must_change_credentials'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'username': username,
        'displayName': displayName,
        'role': role,
        'slot': slot,
        'emailVerified': emailVerified,
        'mustChangeCredentials': mustChangeCredentials,
      };
}

/// Storage interface for the PartyTracker JWT so tests can run without native channels.
abstract class PartyTokenStorage {
  Future<String?> readToken();
  Future<PartySessionUser?> readUser();
  Future<void> saveSession({required String token, required PartySessionUser user});
  Future<void> clear();
}

/// OS-encrypted token storage backed by Android Keystore / EncryptedSharedPreferences.
class SecurePartyTokenStorage implements PartyTokenStorage {
  static const _tokenKey = 'partytracker_api_jwt';
  static const _userKey = 'partytracker_api_user';

  final FlutterSecureStorage _storage;

  const SecurePartyTokenStorage([
    this._storage = const FlutterSecureStorage(
      aOptions: AndroidOptions(encryptedSharedPreferences: true),
    ),
  ]);

  @override
  Future<String?> readToken() => _storage.read(key: _tokenKey);

  @override
  Future<PartySessionUser?> readUser() async {
    final raw = await _storage.read(key: _userKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final map = jsonDecode(raw);
      if (map is Map<String, dynamic>) {
        return PartySessionUser.fromJson(map);
      }
    } catch (_) {}
    return null;
  }

  @override
  Future<void> saveSession({required String token, required PartySessionUser user}) async {
    await _storage.write(key: _tokenKey, value: token);
    await _storage.write(key: _userKey, value: jsonEncode(user.toJson()));
  }

  @override
  Future<void> clear() async {
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _userKey);
  }
}
