import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../keys.dart';
import '../l10n/l10n_extension.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'shell_visibility.dart';

class MainShell extends StatelessWidget {
  final StatefulNavigationShell shell;
  const MainShell({super.key, required this.shell});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      // Published so a tab that stays built can tell when it is shown again.
      body: ShellVisibility(index: shell.currentIndex, child: shell),
      bottomNavigationBar: SafeArea(
        top: false,
        child: NavigationBar(
          key: ShellKeys.navBar,
          selectedIndex: shell.currentIndex,
          onDestinationSelected: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
          destinations: [
            NavigationDestination(key: ShellKeys.homeTab, icon: const Icon(LucideIcons.goal), label: l10n.tabHome),
            NavigationDestination(key: ShellKeys.myBookingsTab, icon: const Icon(LucideIcons.calendarDays), label: l10n.tabMyBookings),
            NavigationDestination(key: ShellKeys.profileTab, icon: const Icon(LucideIcons.user), label: l10n.tabProfile),
          ],
        ),
      ),
    );
  }
}
