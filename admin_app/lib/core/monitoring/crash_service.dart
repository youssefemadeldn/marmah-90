import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:material_ui/material_ui.dart';

/// Crash reporting for the staff app. No analytics here: staff screens carry
/// customer data, so only technical crash details are collected.
class AppCrash {
  AppCrash._();

  static const String _env = String.fromEnvironment('ENVIRONMENT', defaultValue: 'dev');
  static const String _gitSha = String.fromEnvironment('GIT_SHA');
  static bool _ready = false;

  /// Safe when Firebase is not configured: stays a no-op.
  static Future<void> init() async {
    try {
      if (Firebase.apps.isEmpty) await Firebase.initializeApp();
      final c = FirebaseCrashlytics.instance;
      FlutterError.onError = c.recordFlutterFatalError;
      PlatformDispatcher.instance.onError = (error, stack) {
        c.recordError(error, stack, fatal: true);
        return true;
      };
      await c.setCustomKey('environment', _env);
      if (_gitSha.isNotEmpty) await c.setCustomKey('git_sha', _gitSha);
      _ready = true;
    } catch (e) {
      debugPrint('Crashlytics not configured: $e');
    }
  }

  static void nonFatal(Object error, [StackTrace? stack, String? reason]) {
    if (!_ready) return;
    try {
      unawaited(FirebaseCrashlytics.instance.recordError(error, stack, reason: reason).catchError((_) {}));
    } catch (_) {}
  }
}
