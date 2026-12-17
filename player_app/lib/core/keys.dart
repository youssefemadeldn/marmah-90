import 'package:flutter/widgets.dart' show Key, ValueKey;

/// Stable widget keys for the player app: one class per screen, one source of
/// truth for the whole app.
///
/// Naming is `<screen>.<element>`, for example `login.emailField` or
/// `hold.confirmButton`. User-goal tests find elements by these keys and never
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
  static const Key forgotPasswordButton = Key('login.forgotPasswordButton');
  static const Key signInButton = Key('login.signInButton');
  static const Key createAccountButton = Key('login.createAccountButton');

  static const List<Key> all = [
    emailField,
    passwordField,
    passwordVisibilityToggle,
    forgotPasswordButton,
    signInButton,
    createAccountButton,
  ];
}

class RegisterKeys {
  static const Key fullNameField = Key('register.fullNameField');
  static const Key nicknameField = Key('register.nicknameField');
  static const Key phoneField = Key('register.phoneField');
  static const Key emailField = Key('register.emailField');
  static const Key passwordField = Key('register.passwordField');
  static const Key submitButton = Key('register.submitButton');

  static const List<Key> all = [
    fullNameField,
    nicknameField,
    phoneField,
    emailField,
    passwordField,
    submitButton,
  ];
}

/// Home (the slot list for one day).
/// The marketplace: the club list a player lands on, and one key per club card.
class ClubsKeys {
  static const Key list = Key('clubs.list');

  /// One per club card: `clubs.clubCard.<club id>`.
  static ValueKey<String> clubCard(String clubId) => ValueKey('clubs.clubCard.$clubId');

  /// The club's cover on its card. Only drawn when the club has one.
  static const Key coverImage = Key('clubs.coverImage');
}

class HomeKeys {
  static const Key holdBanner = Key('home.holdBanner');
  static const Key holdBannerResumeButton = Key('home.holdBannerResumeButton');
  static const Key dateStrip = Key('home.dateStrip');
  static const Key slotList = Key('home.slotList');

  /// One per day card in the strip: `home.dayTab.2026-12-06`.
  static ValueKey<String> dayTab(DateTime date) =>
      ValueKey('home.dayTab.${isoDate(date)}');

  /// One per slot card in the list: `home.slotCard.<slot id>`.
  static ValueKey<String> slotCard(String slotId) =>
      ValueKey('home.slotCard.$slotId');

  static const List<Key> all = [
    holdBanner,
    holdBannerResumeButton,
    dateStrip,
    slotList,
  ];
}

/// The bottom navigation shell that hosts home, my bookings and profile.
class ShellKeys {
  static const Key navBar = Key('shell.navBar');
  static const Key homeTab = Key('shell.homeTab');
  static const Key myBookingsTab = Key('shell.myBookingsTab');
  static const Key profileTab = Key('shell.profileTab');

  static const List<Key> all = [navBar, homeTab, myBookingsTab, profileTab];
}

/// The slot details sheet that opens from a slot card.
/// The board card's other-player photo, next to the nickname it already draws.
class BoardKeys {
  static const Key playerAvatar = Key('board.playerAvatar');

  /// The same picture as a long-press target: holding it offers to report it.
  static const Key playerAvatarReport = Key('board.playerAvatarReport');

  static const List<Key> all = [playerAvatar, playerAvatarReport];
}

/// The report sheet a long-press on another player's photo opens.
class ReportKeys {
  static const Key sheet = Key('report.sheet');
  static const Key note = Key('report.note');
  static const Key submit = Key('report.submit');
  static const Key cancel = Key('report.cancel');

  /// One per reason: `report.reason.NotThem`, `report.reason.Inappropriate`, `report.reason.Other`.
  static ValueKey<String> reason(String reason) => ValueKey('report.reason.$reason');

  static const List<Key> all = [sheet, note, submit, cancel];
}

class SlotSheetKeys {
  static const Key bookButton = Key('slotSheet.bookButton');

  static const List<Key> all = [bookButton];
}

/// The hold / confirm booking screen.
class HoldKeys {
  static const Key countdown = Key('hold.countdown');
  static const Key confirmButton = Key('hold.confirmButton');
  static const Key releaseButton = Key('hold.releaseButton');

  static const List<Key> all = [countdown, confirmButton, releaseButton];
}

class MyBookingsKeys {
  static const Key upcomingTab = Key('myBookings.upcomingTab');
  static const Key pastTab = Key('myBookings.pastTab');
  static const Key resumeHoldButton = Key('myBookings.resumeHoldButton');

  /// One per booking card in the list: `myBookings.card.<booking id>`.
  static ValueKey<String> card(String bookingId) =>
      ValueKey('myBookings.card.$bookingId');

  static const List<Key> all = [upcomingTab, pastTab, resumeHoldButton];
}

/// The cancel / contact-the-admin block. It is the same widget on My bookings
/// and on Booking details, so its keys are named for the booking action, not
/// for the screen that shows it.
class BookingKeys {
  static const Key cancelButton = Key('booking.cancelButton');
  static const Key callAdminButton = Key('booking.callAdminButton');

  static const List<Key> all = [cancelButton, callAdminButton];
}

class ProfileKeys {
  static const Key fullNameField = Key('profile.fullNameField');
  static const Key nicknameField = Key('profile.nicknameField');
  static const Key phoneField = Key('profile.phoneField');
  static const Key saveButton = Key('profile.saveButton');
  static const Key notificationsTile = Key('profile.notificationsTile');
  static const Key analyticsSwitch = Key('profile.analyticsSwitch');
  static const Key privacyTile = Key('profile.privacyTile');
  static const Key languageSelector = Key('profile.languageSelector');
  static const Key logoutButton = Key('profile.logoutButton');
  static const Key deleteAccountTile = Key('profile.deleteAccountTile');
  static const Key avatarButton = Key('profile.avatarButton');
  static const Key avatarProgress = Key('profile.avatarProgress');

  static const List<Key> all = [
    fullNameField,
    nicknameField,
    phoneField,
    saveButton,
    notificationsTile,
    analyticsSwitch,
    privacyTile,
    languageSelector,
    logoutButton,
    deleteAccountTile,
    avatarButton,
  ];
}

/// The shared dialogs: the push prompt, the nickname prompt, the cancel
/// confirmation and the hold-released notice all come from DialogHelper.
class DialogKeys {
  static const Key confirmButton = Key('dialog.confirmButton');
  static const Key cancelButton = Key('dialog.cancelButton');
  static const Key okButton = Key('dialog.okButton');

  static const List<Key> all = [confirmButton, cancelButton, okButton];
}

/// The notifications inbox.
class NotificationsKeys {
  static const Key markAllReadButton = Key('notifications.markAllReadButton');
  static const Key refreshIndicator = Key('notifications.refreshIndicator');
  static const Key announcementsSwitch = Key(
    'notifications.announcementsSwitch',
  );
  static const Key offersSwitch = Key('notifications.offersSwitch');
  static const Key scheduleChangesSwitch = Key(
    'notifications.scheduleChangesSwitch',
  );

  /// The push diagnostics card shows one of these two, never both: Enable when
  /// the permission is denied or not asked yet, Send test when it is granted.
  static const Key enablePushButton = Key('notifications.enablePushButton');
  static const Key sendTestButton = Key('notifications.sendTestButton');

  /// One per notification in the list: `notifications.tile.<notification id>`.
  static ValueKey<String> tile(String notificationId) =>
      ValueKey('notifications.tile.$notificationId');

  static const List<Key> all = [
    markAllReadButton,
    refreshIndicator,
    announcementsSwitch,
    offersSwitch,
    scheduleChangesSwitch,
  ];
}

class ForgotPasswordKeys {
  static const Key emailField = Key('forgotPassword.emailField');
  static const Key submitButton = Key('forgotPassword.submitButton');

  static const List<Key> all = [emailField, submitButton];
}

/// The privacy policy has no tappable element, so the key names the screen
/// itself: a walk can assert it arrived.
class PrivacyKeys {
  static const Key screen = Key('privacy.screen');

  static const List<Key> all = [screen];
}

/// The brand intro has no tappable element either; the key names the screen.
class SplashKeys {
  static const Key screen = Key('splash.screen');

  static const List<Key> all = [screen];
}

/// `yyyy-MM-dd` for the keys that name a day.
String isoDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
