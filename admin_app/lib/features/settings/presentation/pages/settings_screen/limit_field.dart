import 'package:material_ui/material_ui.dart';

import '../../../../../core/constants/spacing_constants.dart';
import '../../../../../core/theme/app_text_styles.dart';

class LimitField extends StatelessWidget {
  final String label;
  final bool enabled;
  final TextEditingController controller;
  final ValueChanged<bool> onToggle;
  const LimitField({super.key, required this.label, required this.enabled, required this.controller, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsetsDirectional.symmetric(vertical: AppSpacing.v8),
      child: Row(
      children: [
        Switch(value: enabled, onChanged: onToggle),
        SizedBox(width: AppSpacing.s8),
        Expanded(child: Text(label, style: AppTextStyles.bodyLarge)),
        SizedBox(width: AppSpacing.s12),
        SizedBox(
          width: 80,
          child: TextFormField(
            controller: controller,
            enabled: enabled,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
          ),
        ),
      ],
    ));
  }
}
