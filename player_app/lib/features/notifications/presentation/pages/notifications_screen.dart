import 'dart:io';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/spacing_constants.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/helpers/format_helper.dart';
import '../../../../core/helpers/snack_bar_helper.dart';
import '../../../../core/keys.dart';
import '../../../../core/l10n/l10n_extension.dart';
import '../../../../core/monitoring/monitoring_service.dart';
import '../../../../core/push/push_service.dart';
import '../../data/notifications_repository.dart';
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
    AppAnalytics.event('inbox_opened');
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
              if (state.unread > 0)
                TextButton(
                  key: NotificationsKeys.markAllReadButton,
                  onPressed: cubit.markAllRead,
                  child: Text(l10n.notificationsMarkAll),
                ),
            ],
          ),
          body: SafeArea(
            child: switch (state.status) {
              NotificationsStatus.loading => const AppLoadingIndicator(),
              NotificationsStatus.error => ErrorStateWidget(message: state.message ?? '', onRetry: cubit.load),
              NotificationsStatus.loaded => RefreshIndicator(
                  key: NotificationsKeys.refreshIndicator,
                  onRefresh: cubit.load,
                  child: ListView(
                    controller: _scroll,
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsetsDirectional.all(AppSpacing.s16),
                    children: [
                      // Push is not configured on iOS in this build, so the card
                      // would only offer a send-test button that fails and an
                      // "unavailable" reading. Android keeps it: push works there.
                      if (!Platform.isIOS) ...[
                        const _Diagnostics(),
                        SizedBox(height: AppSpacing.v16),
                      ],
                      if (s != null) ...[
                        Text(l10n.notificationsSettings, style: AppTextStyles.labelLarge),
                        SwitchListTile(
                          key: NotificationsKeys.announcementsSwitch,
                          contentPadding: EdgeInsets.zero,
                          secondary: const Icon(LucideIcons.megaphone),
                          title: Text(l10n.notifTypeAnnouncements),
                          value: s.announcements,
                          onChanged: (v) => _toggle(s.copyWith(announcements: v)),
                        ),
                        SwitchListTile(
                          key: NotificationsKeys.offersSwitch,
                          contentPadding: EdgeInsets.zero,
                          secondary: const Icon(LucideIcons.tag),
                          title: Text(l10n.notifTypeOffers),
                          value: s.offers,
                          onChanged: (v) => _toggle(s.copyWith(offers: v)),
                        ),
                        SwitchListTile(
                          key: NotificationsKeys.scheduleChangesSwitch,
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
                        for (final item in state.items)
                          _Tile(
                            key: NotificationsKeys.tile(item.id),
                            item: item,
                            onTap: () => cubit.open(item),
                          ),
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
  const _Tile({super.key, required this.item, required this.onTap});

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

class _Diagnostics extends StatefulWidget {
  const _Diagnostics();

  @override
  State<_Diagnostics> createState() => _DiagnosticsState();
}

class _DiagnosticsState extends State<_Diagnostics> with WidgetsBindingObserver {
  PushPermission? _permission;
  bool _registered = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Coming back from the system settings: re-check and register if it is now allowed.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh(register: true);
  }

  Future<void> _refresh({bool register = false}) async {
    final push = getIt<PushService>();
    final p = await push.permission();
    if (register && p == PushPermission.granted) await push.syncIfGranted();
    final r = await push.isRegistered();
    if (!mounted) return;
    setState(() {
      _permission = p;
      _registered = r;
    });
  }

  Future<void> _enable() async {
    final push = getIt<PushService>();
    setState(() => _busy = true);
    if (_permission == PushPermission.denied) {
      await push.openSystemSettings();
    } else {
      await push.requestAndRegister();
    }
    await _refresh();
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _test() async {
    final l10n = context.l10n;
    final snack = getIt<SnackBarHelper>();
    setState(() => _busy = true);
    final result = await getIt<NotificationsRepository>().sendTest();
    if (!mounted) return;
    setState(() => _busy = false);
    result.fold(
      (_) => snack.showError(l10n.pushTestError),
      (r) {
        if (r.$1 == 0) {
          snack.showWarning(l10n.pushTestNoDevice);
        } else if (r.$2 == 0) {
          snack.showError(l10n.pushTestFailed);
        } else {
          snack.showSuccess(l10n.pushTestSent);
        }
      },
    );
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = _permission;
    if (p == null) return const SizedBox.shrink();
    final permissionText = switch (p) {
      PushPermission.granted => l10n.pushStatusAllowed,
      PushPermission.denied => l10n.pushStatusBlocked,
      PushPermission.notAsked => l10n.pushStatusNotAsked,
      PushPermission.unavailable => l10n.pushStatusUnavailable,
    };
    final ok = p == PushPermission.granted && _registered;
    return Card(
      child: Padding(
        padding: EdgeInsetsDirectional.all(AppSpacing.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(ok ? LucideIcons.circleCheck : LucideIcons.triangleAlert, color: ok ? AppColors.primary : AppColors.warning, size: 20),
                SizedBox(width: AppSpacing.s8),
                Expanded(child: Text(l10n.pushDiagnostics, style: AppTextStyles.titleMedium)),
              ],
            ),
            SizedBox(height: AppSpacing.v8),
            Text('${l10n.pushPermissionLabel}: $permissionText', style: AppTextStyles.bodyMedium),
            Text('${l10n.pushRegisteredLabel}: ${_registered ? l10n.yes : l10n.no}', style: AppTextStyles.bodyMedium),
            if (p == PushPermission.notAsked || p == PushPermission.denied) ...[
              SizedBox(height: AppSpacing.v8),
              ElevatedButton(
                key: NotificationsKeys.enablePushButton,
                onPressed: _busy ? null : _enable,
                child: Text(p == PushPermission.denied ? l10n.pushOpenSettings : l10n.pushEnable),
              ),
            ],
            if (p == PushPermission.granted) ...[
              SizedBox(height: AppSpacing.v8),
              OutlinedButton.icon(
                key: NotificationsKeys.sendTestButton,
                onPressed: _busy ? null : _test,
                icon: const Icon(LucideIcons.sendDir),
                label: Text(l10n.pushSendTest),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
