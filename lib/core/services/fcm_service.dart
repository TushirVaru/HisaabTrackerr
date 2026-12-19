import 'dart:async';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app_logger.dart';

/// Top-level background handler invoked by FCM when a push arrives while killed/backgrounded.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
  } catch (_) {}
}

/// Manages Firebase Cloud Messaging initialization, token sync with Supabase `fcm_tokens`,
/// and foreground display using the WhatsApp-style native Android notification channel.
class FcmService {
  FcmService._();
  static final FcmService instance = FcmService._();

  static const MethodChannel _nativeChannel =
      MethodChannel('com.example.unified_hub/native');

  bool _initialized = false;
  bool _isSyncingToken = false;
  String? _lastSyncedUserId;
  String? _lastSyncedToken;
  StreamSubscription<String>? _tokenRefreshSub;
  StreamSubscription<RemoteMessage>? _onMessageSub;

  Future<void> initialize() async {
    if (_initialized || !Platform.isAndroid) return;
    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      _onMessageSub = FirebaseMessaging.onMessage.listen((message) {
        final data = message.data;
        final notif = message.notification;
        final title = notif?.title ?? data['title']?.toString() ?? 'HisaabTrackerr';
        final body = notif?.body ?? data['body']?.toString() ?? '';
        final isChat = data['type']?.toString() == 'chat_message';
        final groupId = data['group_id']?.toString() ?? '';
        final notifId = isChat && groupId.isNotEmpty
            ? groupId.hashCode & 0x7fffffff
            : (message.messageId ?? DateTime.now().toIso8601String()).hashCode & 0x7fffffff;

        _nativeChannel.invokeMethod('showChatNotification', {
          'title': title,
          'body': body,
          'groupName': data['group_name']?.toString() ?? title,
          'senderName': data['sender_name']?.toString() ?? 'Member',
          'messageText': data['message_text']?.toString() ?? body,
          'isChat': isChat,
          'id': notifId,
        }).catchError((_) {});
      });

      _tokenRefreshSub = FirebaseMessaging.instance.onTokenRefresh.listen((token) {
        _upsertToken(token);
      });

      _initialized = true;
      AppLogger.instance.log('FCM', 'Firebase Messaging initialized');
    } catch (e) {
      AppLogger.instance.log('FCM', 'FCM initialization skipped/failed', details: {'error': e.toString()});
    }
  }

  /// Registers or refreshes the current device's FCM token in Supabase `public.fcm_tokens`.
  /// Skips redundant network calls when already synced for the active user.
  Future<void> syncTokenForCurrentUser({bool force = false}) async {
    if (!Platform.isAndroid || !_initialized || _isSyncingToken) return;
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) return;
    if (!force && _lastSyncedUserId == userId && _lastSyncedToken != null) return;

    _isSyncingToken = true;
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) {
        await _upsertToken(token);
      }
    } catch (e) {
      AppLogger.instance.log('FCM', 'Failed to fetch/sync FCM token', details: {'error': e.toString()});
    } finally {
      _isSyncingToken = false;
    }
  }

  Future<void> _upsertToken(String token) async {
    try {
      final client = Supabase.instance.client;
      final user = client.auth.currentUser;
      if (user == null) return;
      if (_lastSyncedUserId == user.id && _lastSyncedToken == token) return;

      await client.from('fcm_tokens').upsert(
        {
          'user_id': user.id,
          'token': token,
          'platform': 'android',
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        },
        onConflict: 'token',
      );
      _lastSyncedUserId = user.id;
      _lastSyncedToken = token;
      AppLogger.instance.log('FCM', 'FCM token synced with Supabase');
    } catch (e) {
      AppLogger.instance.log('FCM', 'Token upsert failed', details: {'error': e.toString()});
    }
  }

  Future<void> dispose() async {
    await _tokenRefreshSub?.cancel();
    await _onMessageSub?.cancel();
  }
}
