import '../constants/api_constants.dart';

/// A club's logo is a file on the API's own host. The design calls the field an
/// absolute URL, and the API currently answers a path ("/media/clubs/x.png"), so
/// this resolves either shape against the API's origin. A path handed straight to
/// Image.network has no host and never loads, which is what left the logo blank in
/// the marketplace while the file itself was being served.
String? absoluteMediaUrl(String? raw) {
  if (raw == null) return null;
  final value = raw.trim();
  if (value.isEmpty) return null;

  final parsed = Uri.tryParse(value);
  if (parsed != null && parsed.hasScheme) return value;

  // The API's base carries /api/v1; media sits at the origin, not under it.
  final base = Uri.parse(ApiConstants.baseUrl);
  final origin = base.replace(path: '', query: null, fragment: null);
  final path = value.startsWith('/') ? value : '/$value';
  return origin.resolve(path).toString();
}
