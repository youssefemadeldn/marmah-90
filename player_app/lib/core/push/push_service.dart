import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:go_router/go_router.dart';
import 'package:injectable/injectable.dart';

import '../di/injection_container.dart';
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

  final _local = FlutterLocalNotificationsPlugin();
  static const _channel = AndroidNotificationDetails(
    'marmah_updates',
    'Marmah 90',
    importance: Importance.high,
    priority: Priority.high,
  );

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
    await _initLocal();
    FirebaseMessaging.onMessage.listen(_showLocal);
    FirebaseMessaging.onMessageOpenedApp.listen(_open);
    final initial = await FirebaseMessaging.instance.getInitialMessage();
    if (initial != null) _open(initial);
    FirebaseMessaging.instance.onTokenRefresh.listen(_register);
  }

  Future<void> _initLocal() async {
    try {
      await _local.initialize(
        settings: const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher'), iOS: DarwinInitializationSettings()),
        onDidReceiveNotificationResponse: (r) => _go(r.payload),
      );
    } catch (e) {
      debugPrint('Local notifications unavailable: $e');
    }
  }

  /// Shows a system notification while the app is open (FCM does not on its own).
  Future<void> _showLocal(RemoteMessage m) async {
    final n = m.notification;
    if (n == null) return;
    final id = m.data['bookingId'];
    try {
      await _local.show(
        id: m.hashCode,
        title: n.title,
        body: n.body,
        notificationDetails: const NotificationDetails(android: _channel, iOS: DarwinNotificationDetails()),
        payload: id is String ? id : '',
      );
    } catch (e) {
      debugPrint('Local notification failed: $e');
    }
  }

  void _go(String? bookingId) {
    final router = getIt<GoRouter>();
    if (bookingId != null && bookingId.isNotEmpty) {
      router.push(AppRoutes.bookingDetailsPath(bookingId));
    } else {
      router.push(AppRoutes.notifications);
    }
  }

  void _open(RemoteMessage message) {
    final id = message.data['bookingId'];
    _go(id is String ? id : null);
  }

  /// Asks for permission (first time only) and registers the device token.
  Future<void> requestAndRegister() async {
    if (!_ready) return;
    try {
      await _local.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
    } catch (_) {}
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
