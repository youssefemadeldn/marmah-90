import 'dart:convert';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/app_info.dart';
import '../../../../core/constants/spacing_constants.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/helpers/dialog_helper.dart';
import '../../../../core/keys.dart';
import '../../../../core/helpers/launch_helper.dart';
import '../../../../core/l10n/l10n_extension.dart';
import '../../../../core/l10n/locale_cubit.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/storage/secure_storage_helper.dart';
import '../../../club/domain/entities/club_summary.dart';
import '../../../club/presentation/widgets/club_logo_block.dart';
import '../../../club/presentation/widgets/club_pictures_block.dart';
import '../../../bookings/domain/repositories/bookings_repository.dart';
import '../../../settings/domain/entities/pitch_settings.dart';
import '../../../settings/domain/repositories/settings_repository.dart';
import '../../../users/domain/repositories/users_repository.dart';
import '../widgets/avatar_block.dart';
import '../cubit/session_cubit/session_cubit.dart';
import '../cubit/session_cubit/session_state.dart';

import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Reads the signed-in admin from the access token claims (no extra request).
({String name, String email}) _identityFromToken(String? token) {
  try {
    final payload = token!.split('.')[1];
    final map = jsonDecode(
      utf8.decode(base64Url.decode(base64Url.normalize(payload))),
    ) as Map<String, dynamic>;
    String pick(List<String> keys) {
      for (final k in keys) {
        final v = map[k];
        if (v is String && v.isNotEmpty) return v;
      }
      return '';
    }

    return (
      name: pick([
        'unique_name',
        'name',
        'http://schemas.xmlsoap.org/ws/2005/05/identity/claims/name',
      ]),
      email: pick([
        'email',
        'http://schemas.xmlsoap.org/ws/2005/05/identity/claims/emailaddress',
      ]),
    );
  } catch (_) {
    return (name: '', email: '');
  }
}

String _initials(String name, String email) {
  final src = name.trim().isNotEmpty ? name.trim() : email.trim();
  if (src.isEmpty) return '?';
  final parts = src
      .split(RegExp(r'[\s@.]+'))
      .where((e) => e.isNotEmpty)
      .toList();
  final first = parts.first.characters.first;
  return (parts.length > 1 ? first + parts[1].characters.first : first)
      .toUpperCase();
}

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  String _name = '';
  String _email = '';
  PitchSettings? _venue;
  ClubSummary? _club;
  String _today = '–';
  String _players = '–';
  String _version = '';

  @override
  void initState() {
    super.initState();
    _load();
    loadAppVersion().then((v) {
      if (mounted && v.isNotEmpty) setState(() => _version = v);
    });
  }

  Future<void> _load() async {
    final id = _identityFromToken(
      await getIt<SecureStorageHelper>().getToken(),
    );
    if (mounted) {
      setState(() {
        _name = id.name;
        _email = id.email;
      });
    }
    final storedClub = await getIt<SecureStorageHelper>().getClub();
    if (storedClub != null) {
      try {
        final decoded = jsonDecode(storedClub);
        if (decoded is Map<String, dynamic> && mounted) setState(() => _club = ClubSummary.fromJson(decoded));
      } catch (_) {
        // A stored club that no longer parses is replaced by the next /admin/club refresh.
      }
    }
    (await getIt<SettingsRepository>().get()).fold((_) {}, (v) {
      if (mounted) setState(() => _venue = v);
    });
    final today = await _count(
      (p) async => (await getIt<BookingsRepository>().list(
        date: DateTime.now(),
        status: 'Confirmed',
        page: p,
      )).map((r) => (r.items.length, r.hasMore)),
    );
    if (mounted && today != null) setState(() => _today = today);
    final players = await _count(
      (p) async =>
          (await getIt<UsersRepository>().list(page: p))
              .map((r) => (r.items.length, r.hasMore)),
    );
    if (mounted && players != null) setState(() => _players = players);
  }

  /// Sums page sizes. Capped at 10 pages, then shows "N+".
  Future<String?> _count(Future<dynamic> Function(int page) fetch) async {
    var total = 0;
    for (var page = 1; page <= 10; page++) {
      final r = await fetch(page);
      final ok = r.fold<(int, bool)?>((_) => null, (v) => v as (int, bool));
      if (ok == null) return null;
      total = total + (ok.$1 as int);
      if (!ok.$2) return '$total';
    }
    return '$total+';
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final l10n = context.l10n;
    final cubit = context.read<SessionCubit>();
    final ok = await getIt<DialogHelper>().showConfirmDialog(
      title: l10n.logout,
      message: l10n.logoutConfirm,
      confirmLabel: l10n.logout,
      cancelLabel: l10n.cancel,
      destructive: true,
    );
    if (ok) await cubit.logout();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final locale = context.watch<LocaleCubit>().state.languageCode;
    return BlocListener<SessionCubit, SessionState>(
      listener: (context, state) {
        if (state is SessionEnded) context.go(AppRoutes.login);
      },
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.tabAccount)),
        body: SafeArea(
          child: ListView(
            padding: EdgeInsetsDirectional.all(AppSpacing.s16),
            children: [
              _Header(name: _name, email: _email, role: l10n.accountRole, avatar: AvatarBlock(initials: _initials(_name, _email))),
              SizedBox(height: AppSpacing.v16),
              ClubLogoBlock(initialLogoUrl: _club?.logoUrl),
              SizedBox(height: AppSpacing.v16),
              const ClubPicturesBlock(),
              SizedBox(height: AppSpacing.v16),
              if (_venue != null)
                _VenueCard(venue: _venue!, club: _club, ar: locale == 'ar'),
              SizedBox(height: AppSpacing.v16),
              Row(
                children: [
                  Expanded(
                    child: _Stat(
                      icon: LucideIcons.calendarCheck,
                      value: _today,
                      label: l10n.accountToday,
                    ),
                  ),
                  SizedBox(width: AppSpacing.s12),
                  Expanded(
                    child: _Stat(
                      icon: LucideIcons.users,
                      value: _players,
                      label: l10n.accountPlayers,
                    ),
                  ),
                ],
              ),
              SizedBox(height: AppSpacing.v16),
              Card(
                child: ListTile(
                  key: AccountKeys.announcementsTile,
                  leading: const Icon(LucideIcons.megaphone, color: AppColors.primary),
                  title: Text(l10n.announcementsTitle, style: AppTextStyles.bodyLarge),
                  trailing: const Icon(LucideIcons.chevronRightDir, size: 18),
                  onTap: () => context.push(AppRoutes.announcements),
                ),
              ),
              SizedBox(height: AppSpacing.v8),
              Card(
                child: ListTile(
                  leading: const Icon(LucideIcons.shieldCheck, color: AppColors.primary),
                  title: Text(l10n.privacyPolicy, style: AppTextStyles.bodyLarge),
                  trailing: const Icon(LucideIcons.externalLink, size: 18),
                  onTap: LaunchHelper.openPrivacyPolicy,
                ),
              ),
              SizedBox(height: AppSpacing.v24),
              Text(l10n.language, style: AppTextStyles.labelLarge),
              SizedBox(height: AppSpacing.v8),
              SegmentedButton<String>(
                key: AccountKeys.languageSelector,
                segments: [
                  ButtonSegment(value: 'ar', label: Text(l10n.languageArabic)),
                  ButtonSegment(value: 'en', label: Text(l10n.languageEnglish)),
                ],
                selected: {locale},
                onSelectionChanged: (s) =>
                    context.read<LocaleCubit>().change(s.first),
              ),
              SizedBox(height: AppSpacing.v16),
              _Row(
                icon: LucideIcons.info,
                title: l10n.accountAbout,
                trailing: _version.isEmpty
                    ? l10n.accountVersion
                    : '${l10n.accountVersion} $_version',
              ),
              SizedBox(height: AppSpacing.v32),
              OutlinedButton.icon(
                key: AccountKeys.logoutButton,
                onPressed: () => _confirmLogout(context),
                icon: const Icon(LucideIcons.logOutDir, color: AppColors.error),
                label: Text(
                  l10n.logout,
                  style: AppTextStyles.labelLarge.copyWith(
                    color: AppColors.error,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final String name;
  final String email;
  final String role;
  final Widget? avatar;
  const _Header({required this.name, required this.email, required this.role, this.avatar});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        avatar ??
            CircleAvatar(
              radius: 40.r,
              backgroundColor: AppColors.primaryContainer,
              child: Text(
                _initials(name, email),
                style: AppTextStyles.headlineMedium.copyWith(
                  color: AppColors.onPrimaryContainer,
                ),
              ),
            ),
        SizedBox(height: AppSpacing.v12),
        if (name.isNotEmpty) Text(name, style: AppTextStyles.headlineSmall),
        SizedBox(height: AppSpacing.v4),
        Container(
          padding: EdgeInsets.symmetric(
            horizontal: AppSpacing.s12,
            vertical: 4.h,
          ),
          decoration: BoxDecoration(
            color: AppColors.primaryContainer,
            borderRadius: BorderRadius.circular(20.r),
          ),
          child: Text(
            role,
            style: AppTextStyles.labelSmall.copyWith(
              color: AppColors.onPrimaryContainer,
            ),
          ),
        ),
        if (email.isNotEmpty) ...[
          SizedBox(height: AppSpacing.v8),
          Text(
            email,
            style: AppTextStyles.bodyMedium,
            textDirection: TextDirection.ltr,
          ),
        ],
      ],
    );
  }
}

class _Card extends StatelessWidget {
  final Widget child;
  const _Card({required this.child});

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: EdgeInsetsDirectional.all(AppSpacing.s16),
    decoration: BoxDecoration(
      color: AppColors.cardBackground,
      borderRadius: BorderRadius.circular(16.r),
    ),
    child: child,
  );
}

class _VenueCard extends StatelessWidget {
  final PitchSettings venue;
  final ClubSummary? club;
  final bool ar;
  const _VenueCard({required this.venue, this.club, required this.ar});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    // The club is the venue identity now: its name and logo, with the settings row supplying the
    // contact details.
    final name = club?.displayName(ar) ?? '';
    Widget line(
      IconData icon,
      String label,
      String value, {
      bool ltr = false,
    }) => Padding(
      padding: EdgeInsets.only(top: 8.h),
      child: Row(
        children: [
          Icon(icon, size: 18.r, color: AppColors.textSecondary),
          SizedBox(width: AppSpacing.s8),
          Text('$label: ', style: AppTextStyles.bodyMedium),
          Expanded(
            child: Text(
              value,
              style: AppTextStyles.bodyLarge,
              textDirection: ltr ? TextDirection.ltr : null,
            ),
          ),
        ],
      ),
    );
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (name.isNotEmpty)
            Row(
              children: [
                Icon(LucideIcons.mapPin, size: 20.r, color: AppColors.primary),
                SizedBox(width: AppSpacing.s8),
                Expanded(child: Text(name, style: AppTextStyles.titleMedium)),
              ],
            ),
          line(
            LucideIcons.phone,
            l10n.accountPhone,
            venue.contactPhone,
            ltr: true,
          ),
          line(
            LucideIcons.clock,
            l10n.accountHours,
            '${venue.openTime} - ${venue.closeTime}',
            ltr: true,
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  const _Stat({required this.icon, required this.value, required this.label});

  @override
  Widget build(BuildContext context) => _Card(
    child: Column(
      children: [
        Icon(icon, color: AppColors.primary, size: 22.r),
        SizedBox(height: AppSpacing.v8),
        Text(value, style: AppTextStyles.headlineMedium),
        Text(label, style: AppTextStyles.bodySmall),
      ],
    ),
  );
}

class _Row extends StatelessWidget {
  final IconData icon;
  final String title;
  final String trailing;
  const _Row({required this.icon, required this.title, required this.trailing});

  @override
  Widget build(BuildContext context) => _Card(
    child: Row(
      children: [
        Icon(icon, size: 20.r, color: AppColors.textSecondary),
        SizedBox(width: AppSpacing.s12),
        Expanded(child: Text(title, style: AppTextStyles.bodyLarge)),
        Text(trailing, style: AppTextStyles.bodyMedium),
      ],
    ),
  );
}
