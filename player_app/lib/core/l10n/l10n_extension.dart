import 'package:material_ui/material_ui.dart';

import '../../l10n/app_strings.dart';

extension L10nContext on BuildContext {
  /// Reading the locale registers a rebuild when the language changes.
  AppStrings get l10n {
    Localizations.localeOf(this);
    return const AppStrings();
  }
}
