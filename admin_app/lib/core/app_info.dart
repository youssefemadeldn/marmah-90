import 'package:package_info_plus/package_info_plus.dart';

/// The version the running build reports, read from the platform bundle.
///
/// The version lives in pubspec.yaml and nowhere else: a hardcoded one goes stale
/// without anything failing (this screen said 0.1.7 while the app was on 1.0.1).
/// test/no_hardcoded_version_test.dart fails the build if a version string comes back.
Future<String> loadAppVersion() async {
  try {
    final info = await PackageInfo.fromPlatform();
    return info.version;
  } catch (_) {
    // No platform channel, as in unit and widget tests: leave the row bare rather
    // than inventing a version.
    return '';
  }
}
