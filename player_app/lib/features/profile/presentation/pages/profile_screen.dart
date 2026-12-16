import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/spacing_constants.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/helpers/dialog_helper.dart';
import '../../../../core/helpers/snack_bar_helper.dart';
import '../../../../core/keys.dart';
import '../../../../core/l10n/l10n_extension.dart';
import '../../../../core/l10n/locale_cubit.dart';
import '../../../../core/monitoring/analytics_consent_cubit.dart';
import '../../../../core/monitoring/monitoring_service.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_loading_indicator.dart';
import '../../../../core/widgets/error_state_widget.dart';
import '../../../notifications/data/notifications_repository.dart';
import '../cubit/profile_cubit/profile_cubit.dart';
import '../widgets/avatar_block.dart';
import '../../../../core/widgets/loading_button.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _nickname = TextEditingController();
  final _phone = TextEditingController();
  bool _filled = false;

  @override
  void initState() {
    super.initState();
    context.read<ProfileCubit>().load();
    AppAnalytics.event('profile_viewed');
  }

  @override
  void dispose() {
    _name.dispose();
    _nickname.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _logout() async {
    final l10n = context.l10n;
    final cubit = context.read<ProfileCubit>();
    final ok = await getIt<DialogHelper>().showConfirmDialog(
      title: l10n.logout,
      message: l10n.logoutConfirm,
      confirmLabel: l10n.logout,
      cancelLabel: l10n.cancel,
      destructive: true,
    );
    if (ok) await cubit.logout();
  }

  /// Deletes the account. The confirmation names what goes, because the row is the last
  /// thing on the screen and it cannot be undone.
  Future<void> _deleteAccount() async {
    final l10n = context.l10n;
    final cubit = context.read<ProfileCubit>();
    final ok = await getIt<DialogHelper>().showConfirmDialog(
      title: l10n.deleteAccountConfirmTitle,
      message: l10n.deleteAccountConfirmMessage,
      confirmLabel: l10n.deleteAccountConfirmAction,
      cancelLabel: l10n.cancel,
      destructive: true,
    );
    if (ok) await cubit.deleteAccount();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final locale = context.watch<LocaleCubit>().state.languageCode;
    return BlocConsumer<ProfileCubit, ProfileState>(
      listener: (context, state) {
        if (state.status == ProfileStatus.loggedOut) context.go(AppRoutes.login);
        if (state.status == ProfileStatus.saved) getIt<SnackBarHelper>().showSuccess(l10n.profileSaved);
        if (state.message != null && state.status == ProfileStatus.loaded) getIt<SnackBarHelper>().showError(state.message!);
        final p = state.profile;
        if (p != null && !_filled) {
          _name.text = p.fullName;
          _nickname.text = p.nickname ?? '';
          _phone.text = p.phone;
          _filled = true;
        }
      },
      builder: (context, state) {
        final p = state.profile;
        return Scaffold(
          appBar: AppBar(title: Text(l10n.tabProfile)),
          body: SafeArea(
            child: state.status == ProfileStatus.loading
                ? const AppLoadingIndicator()
                : p == null
                    ? ErrorStateWidget(message: state.message ?? '', onRetry: context.read<ProfileCubit>().load)
                    : Form(
                        key: _formKey,
                        child: ListView(
                          padding: EdgeInsetsDirectional.all(AppSpacing.s16),
                          children: [
                            Center(
                              child: PlayerAvatarBlock(
                                initials: _initials(p.fullName, p.email),
                                initialAvatarUrl: p.avatarUrl,
                              ),
                            ),
                            SizedBox(height: AppSpacing.v12),
                            Text(p.email, style: AppTextStyles.bodyMedium, textAlign: TextAlign.center),
                            SizedBox(height: AppSpacing.v16),
                            TextFormField(
                              key: ProfileKeys.fullNameField,
                              controller: _name,
                              decoration: InputDecoration(labelText: l10n.fullName),
                              validator: (v) => (v == null || v.trim().isEmpty) ? l10n.errorRequired : null,
                            ),
                            SizedBox(height: AppSpacing.v12),
                            TextFormField(
                              key: ProfileKeys.nicknameField,
                              controller: _nickname,
                              decoration: InputDecoration(labelText: l10n.nickname, helperText: l10n.nicknameHint),
                              validator: (v) => (v != null && v.trim().isNotEmpty && (v.trim().length < 3 || v.trim().length > 20))
                                  ? l10n.errorNickname
                                  : null,
                            ),
                            SizedBox(height: AppSpacing.v12),
                            TextFormField(
                              key: ProfileKeys.phoneField,
                              controller: _phone,
                              keyboardType: TextInputType.phone,
                              textDirection: TextDirection.ltr,
                              decoration: InputDecoration(labelText: l10n.phone),
                              validator: (v) => (v == null || v.trim().length < 8) ? l10n.errorPhone : null,
                            ),
                            SizedBox(height: AppSpacing.v16),
                            LoadingButton(
                              key: ProfileKeys.saveButton,
                              loading: state.status == ProfileStatus.saving,
                              label: l10n.save,
                              onPressed: () {
                                if (_formKey.currentState!.validate()) {
                                  context.read<ProfileCubit>().save(
                                        fullName: _name.text.trim(),
                                        phone: _phone.text.trim(),
                                        nickname: _nickname.text.trim(),
                                        language: locale,
                                      );
                                }
                              },
                            ),
                            SizedBox(height: AppSpacing.v16),
                            Card(
                              child: ListTile(
                                key: ProfileKeys.notificationsTile,
                                leading: const Icon(LucideIcons.bell, color: AppColors.primary),
                                title: Text(l10n.notificationsTitle, style: AppTextStyles.bodyLarge),
                                trailing: const _UnreadBadge(),
                                onTap: () => context.push(AppRoutes.notifications),
                              ),
                            ),
                            SizedBox(height: AppSpacing.v8),
                            Card(
                              child: BlocProvider.value(
                                value: getIt<AnalyticsConsentCubit>(),
                                child: BlocBuilder<AnalyticsConsentCubit, AnalyticsConsent>(
                                  builder: (context, consent) => SwitchListTile(
                                    key: ProfileKeys.analyticsSwitch,
                                    title: Text(l10n.analyticsToggleTitle, style: AppTextStyles.bodyLarge),
                                    subtitle: Text(l10n.analyticsToggleSubtitle, style: AppTextStyles.bodyMedium),
                                    value: consent == AnalyticsConsent.accepted,
                                    onChanged: (v) => context.read<AnalyticsConsentCubit>().setConsent(v),
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(height: AppSpacing.v8),
                            Card(
                              child: ListTile(
                                key: ProfileKeys.privacyTile,
                                leading: const Icon(LucideIcons.info, color: AppColors.primary),
                                title: Text(l10n.privacyTitle, style: AppTextStyles.bodyLarge),
                                trailing: const Icon(LucideIcons.chevronRightDir, size: 18),
                                onTap: () => context.push(AppRoutes.privacy),
                              ),
                            ),
                            SizedBox(height: AppSpacing.v24),
                            Text(l10n.language, style: AppTextStyles.labelLarge),
                            SizedBox(height: AppSpacing.v8),
                            SegmentedButton<String>(
                              key: ProfileKeys.languageSelector,
                              segments: [
                                ButtonSegment(value: 'ar', label: Text(l10n.languageArabic)),
                                ButtonSegment(value: 'en', label: Text(l10n.languageEnglish)),
                              ],
                              selected: {locale},
                              onSelectionChanged: (s) async {
                                await context.read<LocaleCubit>().change(s.first);
                                if (context.mounted) await context.read<ProfileCubit>().saveLanguage(s.first);
                              },
                            ),
                            SizedBox(height: AppSpacing.v32),
                            OutlinedButton.icon(
                              key: ProfileKeys.logoutButton,
                              onPressed: _logout,
                              icon: const Icon(LucideIcons.logOutDir, color: AppColors.error),
                              label: Text(l10n.logout, style: AppTextStyles.labelLarge.copyWith(color: AppColors.error)),
                            ),
                            SizedBox(height: AppSpacing.v16),
                            Card(
                              child: ListTile(
                                key: ProfileKeys.deleteAccountTile,
                                leading: const Icon(LucideIcons.trash2, color: AppColors.error),
                                title: Text(l10n.deleteAccountTitle, style: AppTextStyles.bodyLarge.copyWith(color: AppColors.error)),
                                subtitle: Text(l10n.deleteAccountSubtitle, style: AppTextStyles.bodyMedium),
                                trailing: const Icon(LucideIcons.chevronRightDir, size: 18),
                                onTap: _deleteAccount,
                              ),
                            ),
                          ],
                        ),
                      ),
          ),
        );
      },
    );
  }
}

class _UnreadBadge extends StatelessWidget {
  const _UnreadBadge();

  @override
  Widget build(BuildContext context) => FutureBuilder<int>(
        future: getIt<NotificationsRepository>().unreadCount().then((r) => r.fold((_) => 0, (n) => n)),
        builder: (_, snap) {
          final n = snap.data ?? 0;
          if (n == 0) return const Icon(LucideIcons.chevronRightDir, size: 18);
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(12)),
            child: Text('$n', style: AppTextStyles.labelSmall.copyWith(color: AppColors.onPrimary)),
          );
        },
      );
}

String _initials(String name, String email) {
  final src = name.trim().isNotEmpty ? name.trim() : email.trim();
  if (src.isEmpty) return '?';
  final parts = src.split(RegExp(r'[\s@.]+')).where((e) => e.isNotEmpty).toList();
  final first = parts.first.characters.first;
  return (parts.length > 1 ? first + parts[1].characters.first : first).toUpperCase();
}
