import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_strings.dart';
import '../constants/spacing_constants.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class ErrorStateWidget extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;
  const ErrorStateWidget({super.key, required this.message, this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(AppSpacing.s24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.circleAlert, size: 64.w, color: AppColors.error),
            SizedBox(height: AppSpacing.v16),
            Text(message, style: AppTextStyles.bodyMedium, textAlign: TextAlign.center),
            if (onRetry != null) ...[
              SizedBox(height: AppSpacing.v24),
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(LucideIcons.refreshCw),
                label: Text(const AppStrings().retry),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
