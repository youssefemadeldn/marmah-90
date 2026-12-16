import 'package:flutter/foundation.dart';

/// The club's logo as the app currently knows it. The header draws from here, so a logo uploaded on
/// the account tab shows up in the header immediately instead of on the next app resume.
class ClubLogoController extends ChangeNotifier {
  String? _logoUrl;
  String? get logoUrl => _logoUrl;

  void set(String? url) {
    if (_logoUrl == url) return;
    _logoUrl = url;
    notifyListeners();
  }
}

/// The one instance the account tab writes to and the header listens to. A plain top-level instance
/// on purpose: it is app state, not a service, and it keeps the generated DI untouched.
final clubLogoController = ClubLogoController();
