import 'package:flutter/widgets.dart';

/// The order of the shell's destinations, which is also the order of its branches
/// in app_router.dart.
const int homeBranch = 0;
const int myBookingsBranch = 1;
const int profileBranch = 2;

/// Which shell tab is on screen, for the tabs that stay built while another tab is
/// showing.
///
/// The shell is a StatefulShellRoute.indexedStack, so every branch keeps its state:
/// a tab that loads its list once never loads it again, and switching away and back
/// shows the list as it was. That is how a player confirmed a booking, was sent to
/// My bookings, and read "no bookings yet" (G-PLAYER-07, run 48065302616). A tab
/// reads this to reload when it is shown again.
class ShellVisibility extends InheritedWidget {
  final int index;

  const ShellVisibility({super.key, required this.index, required super.child});

  /// The branch the shell is showing, or null when there is no shell above, which
  /// is the case for the screens outside it (hold, booking details, privacy).
  static int? indexOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ShellVisibility>()?.index;

  @override
  bool updateShouldNotify(ShellVisibility oldWidget) => oldWidget.index != index;
}
