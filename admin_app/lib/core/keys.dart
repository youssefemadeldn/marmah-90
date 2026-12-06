import 'package:flutter/widgets.dart' show Key, ValueKey;

/// Stable widget keys for the admin app: one class per screen, one source of
/// truth for the whole app.
///
/// Naming is `<screen>.<element>`, for example `login.emailField` or
/// `bookings.searchField`. User-goal tests find elements by these keys and never
/// by visible text, so copy, language and layout can change without breaking a
/// walk. Keys must stay unique within a screen: never reuse one key for two
/// widgets.
///
/// Keys are metadata only. They carry no text, no layout and no accessibility
/// meaning; a Semantics label stays separate and is never replaced by a key.
///
/// Each class lists its keys in `all` so the guard test
/// (`test/widget_keys_test.dart`) checks every one of them. A key that is
/// declared but no longer on its widget fails that test.
class LoginKeys {
  static const Key emailField = Key('login.emailField');
  static const Key passwordField = Key('login.passwordField');
  static const Key passwordVisibilityToggle = Key(
    'login.passwordVisibilityToggle',
  );
  static const Key signInButton = Key('login.signInButton');

  static const List<Key> all = [
    emailField,
    passwordField,
    passwordVisibilityToggle,
    signInButton,
  ];
}

/// The schedule board.
class ScheduleKeys {
  static const Key generateButton = Key('schedule.generateButton');
  static const Key addSlotFab = Key('schedule.addSlotFab');
  static const Key calendarButton = Key('schedule.calendarButton');

  /// One per day card in the date strip: `schedule.dayTab.2026-12-06`.
  static ValueKey<String> dayTab(DateTime date) =>
      ValueKey('schedule.dayTab.${isoDate(date)}');

  /// The per-slot action menu: `schedule.slotMenu.<slot id>`.
  static ValueKey<String> slotMenu(String slotId) =>
      ValueKey('schedule.slotMenu.$slotId');

  static const List<Key> all = [generateButton, addSlotFab, calendarButton];
}

class AddBookingKeys {
  static const Key customerNameField = Key('addBooking.customerNameField');
  static const Key customerPhoneField = Key('addBooking.customerPhoneField');
  static const Key submitButton = Key('addBooking.submitButton');

  static const List<Key> all = [
    customerNameField,
    customerPhoneField,
    submitButton,
  ];
}

class CancelBookingKeys {
  static const Key reasonField = Key('cancelBooking.reasonField');
  static const Key submitButton = Key('cancelBooking.submitButton');

  static const List<Key> all = [reasonField, submitButton];
}

class BookingsKeys {
  static const Key searchField = Key('bookings.searchField');
  static const Key dateChip = Key('bookings.dateChip');

  /// One per status chip: `bookings.statusChip.all`, `.Confirmed`, `.Held`,
  /// `.Cancelled`, `.Expired`.
  static ValueKey<String> statusChip(String status) =>
      ValueKey('bookings.statusChip.$status');

  /// The cancel action on one booking card: `bookings.cancelButton.<booking id>`.
  static ValueKey<String> cancelButton(String bookingId) =>
      ValueKey('bookings.cancelButton.$bookingId');

  static const List<Key> all = [searchField, dateChip];
}

class UsersKeys {
  static const Key searchField = Key('users.searchField');

  /// One per user card: `users.callButton.<user id>`, `users.blockButton.<user id>`.
  static ValueKey<String> callButton(String userId) =>
      ValueKey('users.callButton.$userId');
  static ValueKey<String> blockButton(String userId) =>
      ValueKey('users.blockButton.$userId');

  static const List<Key> all = [searchField];
}

class SettingsKeys {
  static const Key pitchNameField = Key('settings.pitchNameField');
  static const Key pitchNameArField = Key('settings.pitchNameArField');
  static const Key contactPhoneField = Key('settings.contactPhoneField');
  static const Key openingTimeTile = Key('settings.openingTimeTile');
  static const Key closingTimeTile = Key('settings.closingTimeTile');
  static const Key slotMinutesField = Key('settings.slotMinutesField');
  static const Key defaultPriceField = Key('settings.defaultPriceField');
  static const Key holdMinutesField = Key('settings.holdMinutesField');
  static const Key playerCancelMinutesField = Key(
    'settings.playerCancelMinutesField',
  );
  static const Key reminderMinutesField = Key('settings.reminderMinutesField');
  static const Key windowDaysSwitch = Key('settings.windowDaysSwitch');
  static const Key windowDaysField = Key('settings.windowDaysField');
  static const Key activeHoldsSwitch = Key('settings.activeHoldsSwitch');
  static const Key activeHoldsField = Key('settings.activeHoldsField');
  static const Key upcomingSwitch = Key('settings.upcomingSwitch');
  static const Key upcomingField = Key('settings.upcomingField');
  static const Key saveButton = Key('settings.saveButton');

  static const List<Key> all = [
    pitchNameField,
    pitchNameArField,
    contactPhoneField,
    openingTimeTile,
    closingTimeTile,
    slotMinutesField,
    defaultPriceField,
    holdMinutesField,
    playerCancelMinutesField,
    reminderMinutesField,
    windowDaysSwitch,
    windowDaysField,
    activeHoldsSwitch,
    activeHoldsField,
    upcomingSwitch,
    upcomingField,
    saveButton,
  ];
}

class AccountKeys {
  static const Key announcementsTile = Key('account.announcementsTile');
  static const Key languageSelector = Key('account.languageSelector');
  static const Key logoutButton = Key('account.logoutButton');

  static const List<Key> all = [
    announcementsTile,
    languageSelector,
    logoutButton,
  ];
}

/// The announcement composer.
class ComposeKeys {
  /// One per type chip: `compose.typeChip.Announcement`, `.Offer`, `.ScheduleChange`.
  static ValueKey<String> typeChip(String type) =>
      ValueKey('compose.typeChip.$type');

  /// One per audience chip: `compose.audienceChip.AllPlayers`, `.BookedThisWeek`.
  static ValueKey<String> audienceChip(String audience) =>
      ValueKey('compose.audienceChip.$audience');

  static const Key titleArField = Key('compose.titleArField');
  static const Key bodyArField = Key('compose.bodyArField');
  static const Key titleEnField = Key('compose.titleEnField');
  static const Key bodyEnField = Key('compose.bodyEnField');
  static const Key scheduleSwitch = Key('compose.scheduleSwitch');
  static const Key submitButton = Key('compose.submitButton');

  static const List<Key> all = [
    titleArField,
    bodyArField,
    titleEnField,
    bodyEnField,
    scheduleSwitch,
    submitButton,
  ];
}

/// The shared dialogs: logout confirmation, cancel confirmation, block user.
class DialogKeys {
  static const Key confirmButton = Key('dialog.confirmButton');
  static const Key cancelButton = Key('dialog.cancelButton');
  static const Key okButton = Key('dialog.okButton');

  static const List<Key> all = [confirmButton, cancelButton, okButton];
}

/// `yyyy-MM-dd` for the keys that name a day.
String isoDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
