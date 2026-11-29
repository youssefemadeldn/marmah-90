import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:injectable/injectable.dart';
import 'package:material_ui/material_ui.dart';

import '../storage/secure_storage_helper.dart';

/// Secure-storage key holding the analytics consent choice: 'yes' or 'no'.
/// Absent means the player has not been asked yet.
const String kAnalyticsConsentKey = 'analytics_consent';

/// Crash reporting (always on, necessary to run the app reliably) and
/// analytics (opt-in only) in one place. Everything is fire-and-forget:
/// monitoring must never break the app, so every call is wrapped.
@lazySingleton
class MonitoringService {
  MonitoringService(this._storage);

  final SecureStorageHelper _storage;

  static const String _env =
      String.fromEnvironment('ENVIRONMENT', defaultValue: 'dev');
  static const String _gitSha = String.fromEnvironment('GIT_SHA');

  bool _firebaseReady = false;
  bool _crashReady = false;
  bool _analyticsEnabled = false;

  /// Call once from main() before runApp. Safe when Firebase is not
  /// configured (missing google-services.json): everything stays a no-op.
  Future<void> init() async {
    try {
      if (Firebase.apps.isEmpty) await Firebase.initializeApp();
      _firebaseReady = true;
    } catch (e) {
      debugPrint('Firebase not configured, monitoring disabled: $e');
      return;
    }
    try {
      final crashlytics = FirebaseCrashlytics.instance;
      FlutterError.onError = crashlytics.recordFlutterFatalError;
      PlatformDispatcher.instance.onError = (error, stack) {
        crashlytics.recordError(error, stack, fatal: true);
        return true;
      };
      await crashlytics.setCustomKey('environment', _env);
      if (_gitSha.isNotEmpty) {
        await crashlytics.setCustomKey('git_sha', _gitSha);
      }
      _crashReady = true;
    } catch (e) {
      debugPrint('Crashlytics unavailable: $e');
    }
    try {
      final consent = await _storage.getString(kAnalyticsConsentKey);
      _analyticsEnabled = consent == 'yes';
      await FirebaseAnalytics.instance
          .setAnalyticsCollectionEnabled(_analyticsEnabled);
    } catch (e) {
      debugPrint('Analytics unavailable: $e');
    }
  }

  /// The stored analytics choice, or null when the player was never asked.
  Future<bool?> analyticsConsent() async {
    final value = await _storage.getString(kAnalyticsConsentKey);
    if (value == null) return null;
    return value == 'yes';
  }

  Future<void> setAnalyticsConsent(bool allowed) async {
    try {
      await _storage.saveString(kAnalyticsConsentKey, allowed ? 'yes' : 'no');
    } catch (_) {}
    _analyticsEnabled = allowed && _firebaseReady;
    if (_firebaseReady) {
      try {
        await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(allowed);
      } catch (_) {}
    }
  }

  void _event(String name, [Map<String, Object>? params]) {
    if (!_analyticsEnabled) return;
    unawaited(FirebaseAnalytics.instance
        .logEvent(name: name, parameters: params)
        .catchError((_) {}));
  }

  void _screen(String name) {
    if (!_analyticsEnabled) return;
    unawaited(FirebaseAnalytics.instance.logEvent(name: 'screen_view',
        parameters: {
          'firebase_screen': name,
          'firebase_screen_class': name,
        }).catchError((_) {}));
  }

  void _nonFatal(Object error, StackTrace? stack, String? reason) {
    if (!_crashReady) return;
    unawaited(FirebaseCrashlytics.instance
        .recordError(error, stack, reason: reason)
        .catchError((_) {}));
  }

  void _log(String message) {
    if (!_crashReady) return;
    try {
      FirebaseCrashlytics.instance.log(message);
    } catch (_) {}
  }
}

/// Static facade so cubits and helpers can report events without DI wiring.
/// No-ops until registered in main() and until the player opts in.
class AppAnalytics {
  AppAnalytics._();

  static MonitoringService? _service;

  static void register(MonitoringService service) => _service = service;

  static NavigatorObserver get observer => _AnalyticsRouteObserver();

  static void event(String name, [Map<String, Object>? params]) {
    try {
      _service?._event(name, params);
    } catch (_) {}
  }
}

/// Static facade for non-fatal error reporting. Crashlytics does not require
/// analytics consent, so this is active as soon as it is registered in main().
class AppCrash {
  AppCrash._();

  static MonitoringService? _service;

  static void register(MonitoringService service) => _service = service;

  static void nonFatal(Object error, [StackTrace? stack, String? reason]) {
    try {
      _service?._nonFatal(error, stack, reason);
    } catch (_) {}
  }

  static void log(String message) {
    try {
      _service?._log(message);
    } catch (_) {}
  }
}

class _AnalyticsRouteObserver extends NavigatorObserver {
  _AnalyticsRouteObserver();

  void _report(Route<dynamic>? route) {
    final name = route?.settings.name;
    if (name == null || name.isEmpty) return;
    AppAnalytics._service?._screen(name);
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _report(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      _report(newRoute);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _report(previousRoute);
}
