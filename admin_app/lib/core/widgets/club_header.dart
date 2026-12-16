import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/club/domain/entities/club_summary.dart';
import '../helpers/media_helper.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import 'brand_logo.dart';

/// The club-branded header above the five tabs. Phase C made the club the venue identity, so the
/// admin app shows the signed-in admin's own club, name and logo, instead of the fixed mark.
/// When the club has no logo yet the app's own tile stands in, which is what a new club sees.
class ClubHeader extends StatelessWidget {
  final ClubSummary? club;

  /// The logo as the app currently knows it. Set right after an upload so the header shows the new
  /// picture without waiting for the next server refresh.
  final String? logoUrlOverride;

  const ClubHeader({super.key, this.club, this.logoUrlOverride});

  @override
  Widget build(BuildContext context) {
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final logo = absoluteMediaUrl(logoUrlOverride ?? club?.logoUrl);
    final hasLogo = logo != null && logo.trim().isNotEmpty;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.divider, width: 1)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsetsDirectional.symmetric(horizontal: 16.w, vertical: 10.h),
          child: Row(
            children: [
              if (hasLogo)
                ClipRRect(
                  borderRadius: BorderRadius.circular(8.r),
                  child: Image.network(
                    logo,
                    width: 32.w,
                    height: 32.w,
                    fit: BoxFit.cover,
                    semanticLabel: club?.displayName(arabic),
                    errorBuilder: (_, _, _) => const BrandTile(size: 32, scaled: false),
                  ),
                )
              else
                const BrandTile(size: 32, scaled: false),
              SizedBox(width: 10.w),
              Expanded(
                child: Text(
                  club?.displayName(arabic) ?? '',
                  style: AppTextStyles.titleMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
