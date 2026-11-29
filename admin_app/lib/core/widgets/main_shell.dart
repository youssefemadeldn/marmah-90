import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/l10n_extension.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class MainShell extends StatelessWidget {
  final StatefulNavigationShell shell;
  const MainShell({super.key, required this.shell});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      body: shell,
      bottomNavigationBar: SafeArea(
        top: false,
        child: NavigationBar(
          selectedIndex: shell.currentIndex,
          onDestinationSelected: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
          destinations: [
            NavigationDestination(icon: const Icon(LucideIcons.calendar), label: l10n.tabSchedule),
            NavigationDestination(icon: const Icon(LucideIcons.listChecks), label: l10n.tabBookings),
            NavigationDestination(icon: const Icon(LucideIcons.users), label: l10n.tabUsers),
            NavigationDestination(icon: const Icon(LucideIcons.slidersHorizontal), label: l10n.tabSettings),
            NavigationDestination(icon: const Icon(LucideIcons.user), label: l10n.tabAccount),
          ],
        ),
      ),
    );
  }
}
