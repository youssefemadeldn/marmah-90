import 'package:url_launcher/url_launcher.dart';

class LaunchHelper {
  const LaunchHelper._();

  static Future<bool> call(String phone) => launchUrl(Uri(scheme: 'tel', path: phone));

  static const String privacyPolicyUrl = 'https://youssefemadeldn.github.io/marmah90-privacy-policy/';

  static Future<bool> openPrivacyPolicy() =>
      launchUrl(Uri.parse(privacyPolicyUrl), mode: LaunchMode.externalApplication);
}
