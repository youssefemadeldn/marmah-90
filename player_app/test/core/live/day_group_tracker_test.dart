import 'package:flutter_test/flutter_test.dart';
import 'package:player_app/core/live/day_group_tracker.dart';

/// The rule the hub enforces from the client's side: one day group per connection, because the
/// server refuses an eleventh and the refusal used to be silent (run 49247668288, G-PLAYER-34:
/// "Too many day groups (max 10)" on every day past the tenth).
void main() {
  const club = 'club-1';

  test('the first day is joined and nothing is left', () {
    final tracker = DayGroupTracker();
    final plan = tracker.next(club, '2026-12-24');

    expect(plan.leaveDate, isNull);
    expect(plan.joinDate, '2026-12-24');
  });

  test('asking for the day already held sends nothing', () {
    final tracker = DayGroupTracker()..held(club, '2026-12-24');
    final plan = tracker.next(club, '2026-12-24');

    expect(plan.joinDate, isNull);
    expect(plan.leaveDate, isNull);
  });

  test('changing the day leaves the old group and joins the new one', () {
    final tracker = DayGroupTracker()..held(club, '2026-12-24');
    final plan = tracker.next(club, '2026-12-25');

    expect(plan.leaveClubId, club);
    expect(plan.leaveDate, '2026-12-24');
    expect(plan.joinDate, '2026-12-25');
  });

  test('changing club on the same date leaves the old club\'s group', () {
    final tracker = DayGroupTracker()..held(club, '2026-12-24');
    final plan = tracker.next('club-2', '2026-12-24');

    expect(plan.leaveClubId, club);
    expect(plan.leaveDate, '2026-12-24');
    expect(plan.joinDate, '2026-12-24');
  });

  test('a tracker that has been cleared holds nothing', () {
    final tracker = DayGroupTracker()..held(club, '2026-12-24');
    tracker.cleared();
    final plan = tracker.next(club, '2026-12-24');

    expect(tracker.date, isNull);
    expect(plan.leaveDate, isNull);
    expect(plan.joinDate, '2026-12-24');
  });
}
