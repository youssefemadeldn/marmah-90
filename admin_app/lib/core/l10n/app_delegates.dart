import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

/// Delegates for every MaterialApp in this app. easy_localization only supplies the Flutter
/// framework material delegates, and material_ui reads its own MaterialLocalizations, so the
/// material_ui delegates must be added or Arabic breaks (grey screens). Guarded by
/// test/localization_guard_test.dart.
List<LocalizationsDelegate<dynamic>> appDelegates(BuildContext context) =>
    withMaterialDelegates(context.localizationDelegates);

List<LocalizationsDelegate<dynamic>> withMaterialDelegates(List<LocalizationsDelegate<dynamic>> base) => [
      ...base,
      ...GlobalMaterialLocalizations.delegates,
    ];
