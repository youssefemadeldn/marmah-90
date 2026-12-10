import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:injectable/injectable.dart';
import 'package:material_ui/material_ui.dart';

import '../keys.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

@lazySingleton
class DialogHelper {
  final GlobalKey<NavigatorState> _navigatorKey;
  DialogHelper(this._navigatorKey);

  BuildContext? get _context => _navigatorKey.currentContext;

  Future<void> showAppDialog({required String title, required String message, required String okLabel}) async {
    final context = _context;
    if (context == null) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title, style: AppTextStyles.titleLarge),
        content: Text(message, style: AppTextStyles.bodyMedium),
        actions: [
          TextButton(key: DialogKeys.okButton, onPressed: () => Navigator.of(ctx).pop(), child: Text(okLabel)),
        ],
      ),
    );
  }

  Future<bool> showConfirmDialog({
    required String title,
    required String message,
    required String confirmLabel,
    required String cancelLabel,
    bool destructive = false,
  }) async {
    final context = _context;
    if (context == null) return false;
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title, style: AppTextStyles.titleLarge),
        content: Text(message, style: AppTextStyles.bodyMedium),
        actions: [
          TextButton(
            key: DialogKeys.cancelButton,
            onPressed: () => Navigator.of(ctx).pop(false),
            style: TextButton.styleFrom(foregroundColor: AppColors.textSecondary),
            child: Text(cancelLabel),
          ),
          TextButton(
            key: DialogKeys.confirmButton,
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: destructive ? AppColors.error : AppColors.primary),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  void showLoadingDialog() {
    final context = _context;
    if (context == null) return;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: Center(
          child: Card(child: Padding(padding: EdgeInsets.all(24.r), child: const CircularProgressIndicator())),
        ),
      ),
    );
  }

  void hideDialog() {
    final context = _context;
    if (context != null && Navigator.of(context, rootNavigator: true).canPop()) {
      Navigator.of(context, rootNavigator: true).pop();
    }
  }
}
