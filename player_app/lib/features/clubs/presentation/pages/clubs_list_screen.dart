import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/spacing_constants.dart';
import '../../../../core/helpers/media_helper.dart';
import '../../../../core/keys.dart';
import '../../../../core/l10n/l10n_extension.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_loading_indicator.dart';
import '../../../../core/widgets/empty_state_widget.dart';
import '../../../../core/widgets/error_state_widget.dart';
import '../../domain/entities/club_card.dart';
import '../cubit/clubs_list_cubit/clubs_list_cubit.dart';
import '../cubit/clubs_list_cubit/clubs_list_state.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// The marketplace: every club taking bookings, as the first thing the player sees. Picking one
/// opens that club's board, and everything after that is the club's own.
class ClubsListScreen extends StatefulWidget {
  const ClubsListScreen({super.key});

  @override
  State<ClubsListScreen> createState() => _ClubsListScreenState();
}

class _ClubsListScreenState extends State<ClubsListScreen> {
  @override
  void initState() {
    super.initState();
    context.read<ClubsListCubit>().load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    return Scaffold(
      appBar: AppBar(title: Text(l10n.clubsTitle)),
      body: SafeArea(
        child: BlocBuilder<ClubsListCubit, ClubsListState>(
          builder: (context, state) {
            return switch (state) {
              ClubsListInitial() || ClubsListLoading() => const AppLoadingIndicator(),
              ClubsListError(:final message) => ErrorStateWidget(
                  message: message,
                  onRetry: () => context.read<ClubsListCubit>().load(),
                ),
              ClubsListLoaded(:final clubs) when clubs.isEmpty => EmptyStateWidget(
                  icon: LucideIcons.building2,
                  title: l10n.clubsEmpty,
                ),
              ClubsListLoaded(:final clubs) => ListView.separated(
                  key: ClubsKeys.list,
                      padding: EdgeInsetsDirectional.all(AppSpacing.s16),
                      itemCount: clubs.length,
                      separatorBuilder: (_, _) => SizedBox(height: AppSpacing.v12),
                      itemBuilder: (context, i) {
                        final club = clubs[i];
                        return _ClubTile(
                          club: club,
                          name: club.displayName(arabic),
                          onTap: () => context.push(AppRoutes.clubSlotsPath(club.id)),
                        );
                      },
                    ),
                };
              },
            ),
          ),
        );
      }
    }
    
    class _ClubTile extends StatelessWidget {
      final ClubCard club;
      final String name;
      final VoidCallback onTap;
      const _ClubTile({required this.club, required this.name, required this.onTap});
    
      @override
      Widget build(BuildContext context) {
        final logo = absoluteMediaUrl(club.logoUrl);
        final hasLogo = logo != null && logo.trim().isNotEmpty;
        final cover = absoluteMediaUrl(club.coverUrl);
        final hasCover = cover != null && cover.trim().isNotEmpty;
        return Card(
          key: ClubsKeys.clubCard(club.id),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // The cover sits above the card's row, and only when the club has one: a club with no
                // pictures looks exactly as it did before this phase.
                if (hasCover)
                  AspectRatio(
                    aspectRatio: 16 / 7,
                    child: Image.network(
                      cover,
                      key: ClubsKeys.coverImage,
                      fit: BoxFit.cover,
                      semanticLabel: name,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                Padding(
              padding: EdgeInsetsDirectional.all(AppSpacing.s16),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12.r),
                    child: hasLogo
                        ? Image.network(
                            logo,
                            width: 56.w,
                            height: 56.w,
                            fit: BoxFit.cover,
                            semanticLabel: name,
                            errorBuilder: (_, _, _) => const _LogoPlaceholder(),
                          )
                        : const _LogoPlaceholder(),
                  ),
                  SizedBox(width: AppSpacing.s16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name, style: AppTextStyles.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                        if (club.city != null && club.city!.trim().isNotEmpty) ...[
                          SizedBox(height: AppSpacing.v4),
                          Text(club.city!, style: AppTextStyles.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                        ],
                      ],
                    ),
                  ),
                  Icon(LucideIcons.chevronRight, color: AppColors.textSecondary, size: 20.r),
            ],
          ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LogoPlaceholder extends StatelessWidget {
  const _LogoPlaceholder();

  @override
  Widget build(BuildContext context) => Container(
        width: 56.w,
        height: 56.w,
        color: AppColors.surface,
        child: Icon(LucideIcons.building2, color: AppColors.textSecondary, size: 24.r),
      );
}
