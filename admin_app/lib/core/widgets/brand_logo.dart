import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

/// The Marmah 90 icon tile with a brand-green border, so the dark tile stays
/// visible on the dark screen background. The border belongs to the tile, not the "90".
class BrandTile extends StatelessWidget {
  final double size;
  final bool scaled;
  const BrandTile({super.key, required this.size, this.scaled = true});

  @override
  Widget build(BuildContext context) {
    final s = scaled ? size.w : size;
    return Container(
      width: s,
      height: s,
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(s * 0.209),
        border: Border.all(color: AppColors.primary, width: s * 0.025),
      ),
      child: Image.asset('assets/brand/icon.png', width: s, height: s, semanticLabel: 'Marmah 90'),
    );
  }
}

/// Marmah 90 brand lockup: bordered tile over the wordmark. The Arabic wordmark is used in Arabic.
class BrandLogo extends StatelessWidget {
  final double width;
  const BrandLogo({super.key, this.width = 180});

  @override
  Widget build(BuildContext context) {
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        BrandTile(size: width * 0.6),
        SizedBox(height: (width * 0.08).h),
        Image.asset(
          'assets/brand/wordmark-${ar ? 'arabic' : 'latin'}.png',
          width: (width * 0.62).w,
          fit: BoxFit.contain,
        ),
      ],
    );
  }
}

class BrandMark extends StatelessWidget {
  final double size;
  const BrandMark({super.key, this.size = 96});

  @override
  Widget build(BuildContext context) => BrandTile(size: size);
}
