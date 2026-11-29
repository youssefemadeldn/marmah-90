import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/spacing_constants.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/helpers/format_helper.dart';
import '../../../../core/helpers/snack_bar_helper.dart';
import '../../../../core/l10n/l10n_extension.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_loading_indicator.dart';
import '../../../../core/widgets/empty_state_widget.dart';
import '../../../../core/widgets/error_state_widget.dart';
import '../../domain/notification_models.dart';
import '../cubit/notifications_cubit.dart';

IconData _icon(String type) => switch (type) {
      'Offer' => LucideIcons.tag,
      'ScheduleChange' => LucideIcons.calendarClock,
      _ => LucideIcons.megaphone,
    };

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    context.read<NotificationsCubit>().load();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 300) context.read<NotificationsCubit>().loadMore();
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _toggle(NotificationSettings next) async {
    final error = await context.read<NotificationsCubit>().saveSettings(next);
    if (error != null) getIt<SnackBarHelper>().showError(error);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final cubit = context.read<NotificationsCubit>();
    return BlocBuilder<NotificationsCubit, NotificationsState>(
      builder: (context, state) {
        final s = state.settings;
        return Scaffold(
          appBar: AppBar(
            title: Text(l10n.notificationsTitle),
            actions: [
              if (state.unread > 0) TextButton(onPressed: cubit.markAllRead, child: Text(l10n.notificationsMarkAll)),
            ],
          ),
          body: SafeArea(
            child: switch (state.status) {
              NotificationsStatus.loading => const AppLoadingIndicator(),
              NotificationsStatus.error => ErrorStateWidget(message: state.message ?? '', onRetry: cubit.load),
              NotificationsStatus.loaded => RefreshIndicator(
                  onRefresh: cubit.load,
                  child: ListView(
                    controller: _scroll,
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsetsDirectional.all(AppSpacing.s16),
                    children: [
                      if (s != null) ...[
                        Text(l10n.notificationsSettings, style: AppTextStyles.labelLarge),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          secondary: const Icon(LucideIcons.megaphone),
                          title: Text(l10n.notifTypeAnnouncements),
                          value: s.announcements,
                          onChanged: (v) => _toggle(s.copyWith(announcements: v)),
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          secondary: const Icon(LucideIcons.tag),
                          title: Text(l10n.notifTypeOffers),
                          value: s.offers,
                          onChanged: (v) => _toggle(s.copyWith(offers: v)),
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          secondary: const Icon(LucideIcons.calendarClock),
                          title: Text(l10n.notifTypeScheduleChanges),
                          value: s.scheduleChanges,
                          onChanged: (v) => _toggle(s.copyWith(scheduleChanges: v)),
                        ),
                        Text(l10n.notificationsSettingsHint, style: AppTextStyles.bodySmall),
                        SizedBox(height: AppSpacing.v16),
                      ],
                      if (state.items.isEmpty)
                        SizedBox(height: 280, child: EmptyStateWidget(icon: LucideIcons.bell, title: l10n.notificationsEmpty))
                      else
                        for (final item in state.items) _Tile(item: item, onTap: () => cubit.open(item)),
                    ],
                  ),
                ),
            },
          ),
        );
      },
    );
  }
}

class _Tile extends StatelessWidget {
  final InboxItem item;
  final VoidCallback onTap;
  const _Tile({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final when = FormatHelper.pitchTime(item.createdAt);
    return Card(
      child: ListTile(
        onTap: onTap,
        leading: Icon(_icon(item.type), color: item.isRead ? AppColors.textSecondary : AppColors.primary),
        title: Text(item.title, style: item.isRead ? AppTextStyles.bodyLarge : AppTextStyles.titleMedium),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(item.body, style: AppTextStyles.bodyMedium),
            SizedBox(height: AppSpacing.v4),
            Text('${FormatHelper.day(FormatHelper.pitchDateOf(when))} ${FormatHelper.time(l10n, when)}', style: AppTextStyles.bodySmall),
          ],
        ),
        trailing: item.isRead ? null : const Icon(LucideIcons.circle, size: 10, color: AppColors.primary),
      ),
    );
  }
}
