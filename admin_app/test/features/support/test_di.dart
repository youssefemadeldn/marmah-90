import 'package:admin_app/core/di/injection_container.dart';
import 'package:admin_app/core/helpers/snack_bar_helper.dart';
import 'package:material_ui/material_ui.dart';

/// Screens report failures through the DI snack bar helper. A test registers
/// one with no navigator attached, so it stays silent instead of throwing.
void registerSilentSnackBar() {
  if (!getIt.isRegistered<SnackBarHelper>()) {
    getIt.registerSingleton<SnackBarHelper>(SnackBarHelper(GlobalKey<NavigatorState>()));
  }
}
