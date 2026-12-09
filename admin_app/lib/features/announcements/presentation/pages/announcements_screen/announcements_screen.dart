import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/constants/spacing_constants.dart';
import '../../../../../core/di/injection_container.dart';
import '../../../../../core/helpers/dialog_helper.dart';
import '../../../../../core/helpers/format_helper.dart';
import '../../../../../core/helpers/snack_bar_helper.dart';
import '../../../../../core/keys.dart';
import '../../../../../core/l10n/l10n_extension.dart';
import '../../../../../core/router/app_routes.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_text_styles.dart';
import '../../../../../core/widgets/app_loading_indicator.dart';
import '../../../../../core/widgets/error_state_widget.dart';
import '../../../domain/entities/announcement.dart';
import '../../cubit/announcements_list_cubit/announcements_list_cubit.dart';
import '../../cubit/announcements_list_cubit/announcements_list_state.dart';
import '../template_labels.dart';

class AnnouncementsScreen extends StatefulWidget {
  const AnnouncementsScreen({super.key});

  @override
  State<AnnouncementsScreen> createState() => _AnnouncementsScreenState();
}

class _AnnouncementsScreenState extends State<AnnouncementsScreen> {
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    context.read<AnnouncementsListCubit>().load();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 300) {
        context.read<AnnouncementsListCubit>().loadMore();
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _compose([AnnouncementTemplate? template]) async {
    await context.push(AppRoutes.announcementCompose, extra: template);
    if (mounted) context.read<AnnouncementsListCubit>().load();
  }

  Future<void> _cancel(Announcement a) async {
    final l10n = context.l10n;
    final cubit = context.read<AnnouncementsListCubit>();
    final ok = await getIt<DialogHelper>().showConfirmDialog(
      title: l10n.annCancel,
      message: l10n.annCancelConfirm,
      confirmLabel: l10n.annCancel,
      cancelLabel: l10n.cancel,
      destructive: true,
    );
    if (!ok) return;
    final error = await cubit.cancel(a.id);
    if (error != null) getIt<SnackBarHelper>().showError(error);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final list = context.read<AnnouncementsListCubit>();
    return Scaffold(
      appBar: AppBar(title: Text(l10n.announcementsTitle)),
      floatingActionButton: FloatingActionButton.extended(
        key: AnnouncementsKeys.newAnnouncementFab,
        onPressed: () => _compose(),
        icon: const Icon(LucideIcons.megaphone),
        label: Text(l10n.newAnnouncement),
      ),
      body: SafeArea(
        child: BlocBuilder<AnnouncementsListCubit, AnnouncementsListState>(
          builder: (context, state) => switch (state) {
            AnnouncementsListInitial() || AnnouncementsListLoading() => const AppLoadingIndicator(),
            AnnouncementsListError(:final message) => ErrorStateWidget(message: message, onRetry: list.load),
            AnnouncementsListLoaded(:final items) when items.isEmpty => _EmptyState(onPick: _compose),
            AnnouncementsListLoaded(:final items, :final loadingMore) => RefreshIndicator(
                key: AnnouncementsKeys.refreshIndicator,
                onRefresh: list.load,
                child: ListView.separated(
                  controller: _scroll,
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsetsDirectional.fromSTEB(AppSpacing.s16, AppSpacing.s16, AppSpacing.s16, 96),
                  itemCount: items.length + (loadingMore ? 1 : 0),
                  separatorBuilder: (_, _) => SizedBox(height: AppSpacing.v8),
                  itemBuilder: (_, i) => i >= items.length
                      ? const AppLoadingIndicator()
                      : _AnnouncementCard(item: items[i], onCancel: () => _cancel(items[i])),
                ),
              ),
          },
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final void Function(AnnouncementTemplate) onPick;
  const _EmptyState({required this.onPick});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ListView(
      padding: EdgeInsetsDirectional.all(AppSpacing.s16),
      children: [
        SizedBox(height: AppSpacing.v16),
        const Icon(LucideIcons.megaphone, size: 56, color: AppColors.textHint),
        SizedBox(height: AppSpacing.v12),
        Text(l10n.announcementsEmpty, style: AppTextStyles.titleMedium, textAlign: TextAlign.center),
        SizedBox(height: AppSpacing.v8),
        Text(l10n.announcementsIntro, style: AppTextStyles.bodyMedium, textAlign: TextAlign.center),
        SizedBox(height: AppSpacing.v24),
        Text(l10n.announcementsExamples, style: AppTextStyles.labelLarge),
        SizedBox(height: AppSpacing.v4),
        Text(l10n.announcementsExamplesHint, style: AppTextStyles.bodySmall),
        SizedBox(height: AppSpacing.v8),
        TemplateList(key: AnnouncementsKeys.templateList, onPick: onPick),
      ],
    );
  }
}

class TemplateList extends StatelessWidget {
  final void Function(AnnouncementTemplate) onPick;
  const TemplateList({super.key, required this.onPick});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final (i, t) in announcementTemplates.indexed)
          Card(
            key: AnnouncementsKeys.templateCard(i),
            child: ListTile(
              onTap: () => onPick(t),
              leading: Icon(typeIcon(t.type), color: AppColors.primary),
              title: Text(t.titleAr, style: AppTextStyles.labelLarge),
              subtitle: Text(t.titleEn, style: AppTextStyles.bodySmall, textDirection: TextDirection.ltr),
              trailing: const Icon(LucideIcons.chevronRightDir, size: 18),
            ),
          ),
      ],
    );
  }
}

class _AnnouncementCard extends StatelessWidget {
  final Announcement item;
  final VoidCallback onCancel;
  const _AnnouncementCard({required this.item, required this.onCancel});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final arabic = Directionality.of(context) == TextDirection.rtl;
    final when = FormatHelper.pitchTime(item.sentAt ?? item.scheduledFor);
    final scheduled = item.status == 'Scheduled';
    return Card(
      child: Padding(
        padding: EdgeInsetsDirectional.all(AppSpacing.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(typeIcon(item.type), size: 18, color: AppColors.primary),
                SizedBox(width: AppSpacing.s8),
                Expanded(
                  child: Text(item.displayTitle(arabic), style: AppTextStyles.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
                Text(statusLabel(l10n, item.status), style: AppTextStyles.labelSmall.copyWith(color: statusColor(item.status))),
              ],
            ),
            SizedBox(height: AppSpacing.v4),
            Text(item.displayBody(arabic), style: AppTextStyles.bodyMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
            SizedBox(height: AppSpacing.v8),
            Text('${FormatHelper.day(FormatHelper.pitchDateOf(when))} ${FormatHelper.time(l10n, when)}', style: AppTextStyles.bodySmall),
            if (!scheduled) ...[
              SizedBox(height: AppSpacing.v8),
              Row(
                children: [
                  _Count(label: l10n.annRecipients, value: item.recipientCount, color: AppColors.textPrimary),
                  _Count(label: l10n.annDelivered, value: item.deliveredCount, color: AppColors.primary),
                  _Count(label: l10n.annFailed, value: item.failedCount, color: item.failedCount > 0 ? AppColors.error : AppColors.textSecondary),
                ],
              ),
            ],
            if (scheduled)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  key: AnnouncementsKeys.cancelButton(item.id),
                  onPressed: onCancel,
                  style: TextButton.styleFrom(foregroundColor: AppColors.error),
                  child: Text(l10n.annCancel),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Count extends StatelessWidget {
  final String label;
  final int value;
  final Color color;
  const _Count({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$value', style: AppTextStyles.titleMedium.copyWith(color: color)),
            Text(label, style: AppTextStyles.bodySmall),
          ],
        ),
      );
}
