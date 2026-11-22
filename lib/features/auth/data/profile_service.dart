import 'package:supabase_flutter/supabase_flutter.dart';

/// Profile data model
class Profile {
  final String id;
  final String username;
  final String? displayName;
  final String? avatarUrl;
  final bool mustChangeCredentials;
  final DateTime createdAt;
  final DateTime? updatedAt;

  const Profile({
    required this.id,
    required this.username,
    this.displayName,
    this.avatarUrl,
    this.mustChangeCredentials = false,
    required this.createdAt,
    this.updatedAt,
  });

  factory Profile.fromMap(Map<String, dynamic> map) {
    return Profile(
      id: map['id'] as String,
      username: (map['username'] ?? '') as String,
      displayName: map['display_name'] as String?,
      avatarUrl: map['avatar_url'] as String?,
      mustChangeCredentials: map['must_change_credentials'] as bool? ?? false,
      createdAt: map['created_at'] != null
          ? DateTime.parse(map['created_at'] as String)
          : DateTime.now(),
      updatedAt: map['updated_at'] != null
          ? DateTime.parse(map['updated_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'username': username,
      'display_name': displayName,
      'avatar_url': avatarUrl,
      'must_change_credentials': mustChangeCredentials,
    };
  }

  Profile copyWith({
    String? id,
    String? username,
    String? displayName,
    String? avatarUrl,
    bool? mustChangeCredentials,
  }) {
    return Profile(
      id: id ?? this.id,
      username: username ?? this.username,
      displayName: displayName ?? this.displayName,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      mustChangeCredentials: mustChangeCredentials ?? this.mustChangeCredentials,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}

/// Profile service for managing user profiles
class ProfileService {
  final SupabaseClient _client;

  ProfileService(this._client);

  /// Get current user's profile
  Future<Profile?> getCurrentProfile() async {
    final user = _client.auth.currentUser;
    if (user == null) return null;
    return getProfile(user.id);
  }

  /// Get profile by user ID
  Future<Profile?> getProfile(String userId) async {
    final response = await _client
        .from('profiles')
        .select()
        .eq('id', userId)
        .maybeSingle();

    if (response == null) return null;
    return Profile.fromMap(response);
  }

  /// Get profile by ID (alias)
  Future<Profile?> getProfileById(String userId) => getProfile(userId);

  /// Get profile by username
  Future<Profile?> getProfileByUsername(String username) async {
    final response = await _client
        .from('profiles')
        .select()
        .eq('username', username)
        .maybeSingle();

    if (response == null) return null;
    return Profile.fromMap(response);
  }

  /// Update current user's profile
  Future<Profile> updateProfile({
    String? username,
    String? displayName,
    String? avatarUrl,
    bool? mustChangeCredentials,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) throw Exception('Not authenticated');

    final updates = <String, dynamic>{
      'updated_at': DateTime.now().toIso8601String(),
    };

    if (displayName != null) updates['display_name'] = displayName;
    if (username != null) updates['username'] = username;
    if (avatarUrl != null) updates['avatar_url'] = avatarUrl;
    if (mustChangeCredentials != null) updates['must_change_credentials'] = mustChangeCredentials;

    final response = await _client
        .from('profiles')
        .update(updates)
        .eq('id', user.id)
        .select()
        .single();

    return Profile.fromMap(response);
  }

  /// Check if username is available
  Future<bool> isUsernameAvailable(String username) async {
    final response = await _client
        .from('profiles')
        .select('id')
        .eq('username', username)
        .maybeSingle();

    return response == null;
  }

  /// Search profiles by username or display name
  Future<List<Profile>> searchProfiles(String query) async {
    final response = await _client
        .from('profiles')
        .select()
        .or('username.ilike.%$query%,display_name.ilike.%$query%')
        .limit(20);

    return response.map((m) => Profile.fromMap(m)).toList();
  }
}
