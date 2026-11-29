import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

/// Marmah 90 brand lockup (kit direction 03). The Arabic lockup is used in Arabic.
class BrandLogo extends StatelessWidget {
  final double width;
  const BrandLogo({super.key, this.width = 180});

  @override
  Widget build(BuildContext context) {
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    return Image.asset(
      'assets/brand/lockup-stacked-${ar ? 'arabic' : 'latin'}-dark.png',
      width: width.w,
      fit: BoxFit.contain,
      semanticLabel: 'Marmah 90',
    );
  }
}

class BrandMark extends StatelessWidget {
  final double size;
  const BrandMark({super.key, this.size = 96});

  @override
  Widget build(BuildContext context) =>
      Image.asset('assets/brand/icon.png', width: size.w, height: size.w, semanticLabel: 'Marmah 90');
}
