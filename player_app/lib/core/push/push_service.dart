import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:app_settings/app_settings.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:go_router/go_router.dart';
import 'package:injectable/injectable.dart';

import '../di/injection_container.dart';
import '../network/api_manager.dart';
import '../monitoring/monitoring_service.dart';
import '../router/app_routes.dart';
import '../storage/secure_storage_helper.dart';

const _kPushTokenKey = 'push_token';
const _kPushPromptedKey = 'push_prompted';

/// What the player sees in the diagnostics line.
enum PushPermission { unavailable, notAsked, granted, denied }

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

  /// Business dates (yyyy-MM-dd) whose slots changed on the server. Apps refetch, nothing pops.
  final _slotsChanged = StreamController<String>.broadcast();
  Stream<String> get slotsChanged => _slotsChanged.stream;

  /// The business date part of a topic, which is what a poke carries and what screens compare.
  static String dayOf(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  /// The slots_changed topic for one club and day. Phase C scoped the topic to the club, so a
  /// change at one club no longer wakes every other club's players.
  static String topicFor(String clubId, DateTime date) => 'slots-$clubId-${dayOf(date)}';

  /// Topics this app currently holds, so a move to another club drops the old ones instead of
  /// collecting them for the life of the install.
  final Set<String> _topics = {};

  /// Subscribe to the slots_changed topic for each visible day at [clubId]. Topics need no
  /// permission on Android.
  Future<void> subscribeToSlotDays(String clubId, List<DateTime> dates) async {
    if (!_ready) return;
    final wanted = dates.map((d) => topicFor(clubId, d)).toSet();
    for (final stale in _topics.difference(wanted).toList()) {
      try {
        await FirebaseMessaging.instance.unsubscribeFromTopic(stale);
        _topics.remove(stale);
      } catch (e) {
        debugPrint('Topic unsubscribe failed: $e');
      }
    }
    for (final topic in wanted.difference(_topics)) {
      try {
        await FirebaseMessaging.instance.subscribeToTopic(topic);
        _topics.add(topic);
      } catch (e) {
        debugPrint('Topic subscribe failed: $e');
      }
    }
  }

  void _handleSlotsChanged(RemoteMessage m) {
    final date = m.data['date'];
    if (m.data['type'] == 'slots_changed' && date is String) _slotsChanged.add(date);
  }

  Future<void> init() async {
    try {
      if (Firebase.apps.isEmpty) await Firebase.initializeApp();
      _ready = true;
    } catch (e) {
      debugPrint('Firebase not configured, push disabled: $e');
      return;
    }
    await _initLocal();
    FirebaseMessaging.onMessage.listen((m) {
      _showLocal(m);
      _handleSlotsChanged(m);
    });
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
    AppAnalytics.event('notification_received');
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
    AppAnalytics.event('notification_opened', {'target': id is String ? 'booking' : 'inbox'});
    _go(id is String ? id : null);
  }

  Future<PushPermission> permission() async {
    if (!_ready) return PushPermission.unavailable;
    final s = await FirebaseMessaging.instance.getNotificationSettings();
    return switch (s.authorizationStatus) {
      AuthorizationStatus.authorized || AuthorizationStatus.provisional => PushPermission.granted,
      AuthorizationStatus.denied => PushPermission.denied,
      _ => PushPermission.notAsked,
    };
  }

  /// True once the backend accepted this phone's token.
  Future<bool> isRegistered() async => (await _storage.getString(_kPushTokenKey)) != null;

  Future<bool> wasPrompted() async => (await _storage.getString(_kPushPromptedKey)) != null;
  Future<void> markPrompted() => _storage.saveString(_kPushPromptedKey, '1');

  /// Asks the system for notification permission (Android 13+ shows its dialog) and registers the token.
  Future<PushPermission> requestAndRegister() async {
    if (!_ready) return PushPermission.unavailable;
    try {
      await _local.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
    } catch (e) {
      debugPrint('Local notification permission request failed: $e');
    }
    await FirebaseMessaging.instance.requestPermission();
    final status = await permission();
    if (status == PushPermission.granted) await _syncToken();
    return status;
  }

  /// Opens the system notification settings for this app (used after a denial).
  Future<void> openSystemSettings() => AppSettings.openAppSettings(type: AppSettingsType.notification);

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
    if (result.isRight()) {
      await _storage.saveString(_kPushTokenKey, token);
    } else {
      debugPrint('Device token registration failed');
      AppCrash.log('Device token registration failed');
    }
  }

  /// Call before logout, while the access token is still valid.
  Future<void> unregister() async {
    final token = await _storage.getString(_kPushTokenKey);
    if (token == null) return;
    await _api.delete<bool>(path: '/me/devices/${Uri.encodeComponent(token)}', fromJson: (_) => true);
    await _storage.deleteKey(_kPushTokenKey);
  }
}
