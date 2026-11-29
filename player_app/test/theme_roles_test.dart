import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:player_app/core/theme/app_colors.dart';
import 'package:player_app/core/theme/app_theme.dart';

void main() {
  testWidgets('no yellow in any ColorScheme role', (t) async {
    late ColorScheme s;
    await t.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, _) {
        s = AppTheme.darkTheme.colorScheme;
        return const SizedBox();
      },
    ));
    final roles = {
      'primary': s.primary, 'secondary': s.secondary, 'tertiary': s.tertiary,
      'primaryContainer': s.primaryContainer,
      'secondaryContainer': s.secondaryContainer,
      'tertiaryContainer': s.tertiaryContainer,
      'surfaceTint': s.surfaceTint,
    };
    roles.forEach((name, c) {
      final h = HSVColor.fromColor(c);
      final yellow = h.hue > 40 && h.hue < 70 && h.saturation > 0.4 && h.value > 0.4;
      expect(yellow, isFalse, reason: '$name is yellow');
    });
    expect(s.secondaryContainer, AppColors.primaryContainer);
  });
}
