import 'package:url_launcher/url_launcher.dart';

class LaunchHelper {
  const LaunchHelper._();

  static Future<bool> call(String phone) => launchUrl(Uri(scheme: 'tel', path: phone));
}
