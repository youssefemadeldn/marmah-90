import 'dart:convert';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/club/data/club_api.dart';
import '../../features/club/domain/entities/club_summary.dart';
import '../di/injection_container.dart';
import '../keys.dart';
import '../media/club_logo_controller.dart';
import '../l10n/l10n_extension.dart';
import '../network/api_manager.dart';
import '../storage/secure_storage_helper.dart';
import 'club_header.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// The five tabs, under the club's own header. The club comes from storage on the first frame, so
/// the header is right before any network call, and is re-read from /admin/club whenever the app
/// comes back to the foreground, so a club renamed on another device shows up without a sign-in.
class MainShell extends StatefulWidget {
  final StatefulNavigationShell shell;
  const MainShell({super.key, required this.shell});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  ClubSummary? _club;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadStoredClub();
    _refreshFromServer();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshFromServer();
  }

  Future<void> _loadStoredClub() async {
    final raw = await getIt<SecureStorageHelper>().getClub();
    if (raw == null || !mounted) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) setState(() => _club = ClubSummary.fromJson(decoded));
    } catch (_) {
      // A stored club that no longer parses is not worth a crash; the server call below replaces it.
    }
  }

  Future<void> _refreshFromServer() async {
    final result = await ClubApi(getIt<ApiManager>()).getOwn();
    await result.fold(
      (_) async {},
      (club) async {
        await getIt<SecureStorageHelper>().saveClub(jsonEncode(club.toJson()));
        if (mounted) setState(() => _club = club);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final shell = widget.shell;
    return Scaffold(
      body: Column(
        children: [
          AnimatedBuilder(
            animation: clubLogoController,
            builder: (_, _) => ClubHeader(club: _club, logoUrlOverride: clubLogoController.logoUrl),
          ),
          Expanded(child: shell),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: NavigationBar(
          key: ShellKeys.navBar,
          selectedIndex: shell.currentIndex,
          onDestinationSelected: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
          destinations: [
            NavigationDestination(key: ShellKeys.scheduleTab, icon: const Icon(LucideIcons.calendar), label: l10n.tabSchedule),
            NavigationDestination(key: ShellKeys.bookingsTab, icon: const Icon(LucideIcons.listChecks), label: l10n.tabBookings),
            NavigationDestination(key: ShellKeys.usersTab, icon: const Icon(LucideIcons.users), label: l10n.tabUsers),
            NavigationDestination(key: ShellKeys.settingsTab, icon: const Icon(LucideIcons.slidersHorizontal), label: l10n.tabSettings),
            NavigationDestination(key: ShellKeys.accountTab, icon: const Icon(LucideIcons.user), label: l10n.tabAccount),
          ],
        ),
      ),
    );
  }
}
