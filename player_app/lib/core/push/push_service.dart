import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:injectable/injectable.dart';

import '../di/injection_container.dart';
import '../helpers/snack_bar_helper.dart';
import '../network/api_manager.dart';
import '../router/app_routes.dart';
import '../storage/secure_storage_helper.dart';

const _kPushTokenKey = 'push_token';

/// Wraps Firebase Cloud Messaging. Every call is a no-op when Firebase is not
/// configured (no google-services.json / GoogleService-Info.plist yet).
@lazySingleton
class PushService {
  final ApiManager _api;
  final SecureStorageHelper _storage;
  PushService(this._api, this._storage);

  bool _ready = false;
  bool get isReady => _ready;

  Future<void> init() async {
    try {
      await Firebase.initializeApp();
      _ready = true;
    } catch (e) {
      debugPrint('Firebase not configured, push disabled: $e');
      return;
    }
    FirebaseMessaging.onMessage.listen((m) {
      final body = m.notification?.body;
      if (body != null) getIt<SnackBarHelper>().showInfo(body);
    });
    FirebaseMessaging.onMessageOpenedApp.listen(_open);
    final initial = await FirebaseMessaging.instance.getInitialMessage();
    if (initial != null) _open(initial);
    FirebaseMessaging.instance.onTokenRefresh.listen(_register);
  }

  void _open(RemoteMessage message) {
    final id = message.data['bookingId'];
    if (id is String && id.isNotEmpty) getIt<GoRouter>().push(AppRoutes.bookingDetailsPath(id));
  }

  /// Asks for permission (first time only) and registers the device token.
  Future<void> requestAndRegister() async {
    if (!_ready) return;
    final settings = await FirebaseMessaging.instance.requestPermission();
    if (settings.authorizationStatus == AuthorizationStatus.denied) return;
    await _syncToken();
  }

  /// Re-registers the token on launch if the user already allowed push.
  Future<void> syncIfGranted() async {
    if (!_ready) return;
    final settings = await FirebaseMessaging.instance.getNotificationSettings();
    if (settings.authorizationStatus == AuthorizationStatus.authorized || settings.authorizationStatus == AuthorizationStatus.provisional) {
      await _syncToken();
    }
  }

  Future<void> _syncToken() async {
    final token = await FirebaseMessaging.instance.getToken();
    if (token != null) await _register(token);
  }

  Future<void> _register(String token) async {
    final platform = defaultTargetPlatform == TargetPlatform.iOS ? 'iOS' : 'Android';
    final result = await _api.post<bool>(path: '/me/devices', body: {'fcmToken': token, 'platform': platform}, fromJson: (_) => true);
    if (result.isRight()) await _storage.saveString(_kPushTokenKey, token);
  }

  /// Call before logout, while the access token is still valid.
  Future<void> unregister() async {
    final token = await _storage.getString(_kPushTokenKey);
    if (token == null) return;
    await _api.delete<bool>(path: '/me/devices/${Uri.encodeComponent(token)}', fromJson: (_) => true);
    await _storage.deleteKey(_kPushTokenKey);
  }
}
