import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

/// Primary button that shows a spinner and ignores taps while [loading].
class LoadingButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final bool loading;
  final String label;
  final ButtonStyle? style;
  const LoadingButton({super.key, required this.onPressed, required this.loading, required this.label, this.style});

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      style: style,
      onPressed: loading ? null : onPressed,
      child: loading
          ? const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.onPrimary),
            )
          : Text(label),
    );
  }
}
