import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/l10n_extension.dart';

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
            NavigationDestination(icon: const Icon(Icons.calendar_today), label: l10n.tabSchedule),
            NavigationDestination(icon: const Icon(Icons.list_alt), label: l10n.tabBookings),
            NavigationDestination(icon: const Icon(Icons.people_outline), label: l10n.tabUsers),
            NavigationDestination(icon: const Icon(Icons.tune), label: l10n.tabSettings),
            NavigationDestination(icon: const Icon(Icons.person_outline), label: l10n.tabAccount),
          ],
        ),
      ),
    );
  }
}
