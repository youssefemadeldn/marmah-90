/// Which day group the live board is holding, and what it must do to hold another one.
///
/// The hub bounds a connection at ten day groups and refuses the rest, so the board holds
/// exactly the day it is showing: one group in, the previous one out. Joining the whole date
/// strip is what produced the refusals on 2026-12-14 (G-PLAYER-34), where days past the tenth
/// were silently no longer live.
class DayGroupTracker {
  String? _clubId;
  String? _date;

  /// The club whose day is held, or null when nothing is held.
  String? get clubId => _clubId;

  /// The day held as yyyy-MM-dd, or null when nothing is held.
  String? get date => _date;

  bool holds(String clubId, String date) => _clubId == clubId && _date == date;

  /// The change needed to watch [date] at [clubId]: the group to leave first, and the group to
  /// join. A null join means the board already holds that day and nothing should be sent.
  ({String? leaveClubId, String? leaveDate, String? joinDate}) next(String clubId, String date) {
    if (holds(clubId, date)) {
      return (leaveClubId: null, leaveDate: null, joinDate: null);
    }
    final leaving = _date != null;
    return (
      leaveClubId: leaving ? _clubId : null,
      leaveDate: leaving ? _date : null,
      joinDate: date,
    );
  }

  /// Record that [clubId] and [date] are held now.
  void held(String clubId, String date) {
    _clubId = clubId;
    _date = date;
  }

  /// Record that nothing is held.
  void cleared() {
    _clubId = null;
    _date = null;
  }
}
