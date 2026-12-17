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
  static const Key registerClub = Key('login.registerClub');

  static const List<Key> all = [
    emailField,
    passwordField,
    passwordVisibilityToggle,
    signInButton,
    registerClub,
  ];
}

/// Register Your Club: the application form an applicant fills before they have an account.
///
/// These are not in `all` for the same reason as the shell keys: the guard test pumps one screen at
/// a time and this one posts to the backend, so the walk is the guard that keeps them honest.
class RegisterClubKeys {
  static const Key clubName = Key('registerClub.clubName');
  static const Key phone = Key('registerClub.phone');
  static const Key address = Key('registerClub.address');
  static const Key city = Key('registerClub.city');
  static const Key contactName = Key('registerClub.contactName');
  static const Key contactEmail = Key('registerClub.contactEmail');
  static const Key note = Key('registerClub.note');
  static const Key submit = Key('registerClub.submit');
  static const Key backToSignIn = Key('registerClub.backToSignIn');
}

/// The bottom navigation shell: the five tabs a walk uses to reach a section.
///
/// These are not in `all`, because the guard test pumps one screen at a time and
/// the shell only exists inside a live router. A walk that cannot find one of
/// them fails loudly at the step that tried to open the tab, which is the guard.
class ShellKeys {
  static const Key navBar = Key('shell.navBar');
  static const Key scheduleTab = Key('shell.scheduleTab');
  static const Key bookingsTab = Key('shell.bookingsTab');
  static const Key usersTab = Key('shell.usersTab');
  static const Key settingsTab = Key('shell.settingsTab');
  static const Key accountTab = Key('shell.accountTab');
}

/// The schedule board.
class ScheduleKeys {
  static const Key generateButton = Key('schedule.generateButton');
  static const Key addSlotFab = Key('schedule.addSlotFab');
  static const Key calendarButton = Key('schedule.calendarButton');

  /// One per day card in the date strip: `schedule.dayTab.2026-12-06`.
  static ValueKey<String> dayTab(DateTime date) =>
      ValueKey('schedule.dayTab.${isoDate(date)}');

  /// The card itself: `schedule.slotCard.<slot id>`.
  ///
  /// Separate from the menu on purpose. A finished slot has no actions, so its
  /// card carries no menu; a walk that counted menus called a board full of
  /// finished slots empty (run 48091770032, G-ADMIN-02).
  static ValueKey<String> slotCard(String slotId) =>
      ValueKey('schedule.slotCard.$slotId');

  /// The per-slot action menu: `schedule.slotMenu.<slot id>`.
  static ValueKey<String> slotMenu(String slotId) =>
      ValueKey('schedule.slotMenu.$slotId');

  /// One item inside that menu: `schedule.slotMenuItem.<slot id>.<action>`,
  /// for example `schedule.slotMenuItem.slot-1.editPrice`.
  static ValueKey<String> slotMenuItem(String slotId, String action) =>
      ValueKey('schedule.slotMenuItem.$slotId.$action');

  static const List<Key> all = [generateButton, addSlotFab, calendarButton];
}

/// The slot editor. Create and edit share one screen; edit adds the closed
/// switch and Delete.
class SlotEditorKeys {
  static const Key startTimeTile = Key('slotEditor.startTimeTile');
  static const Key endTimeTile = Key('slotEditor.endTimeTile');
  static const Key priceField = Key('slotEditor.priceField');
  static const Key saveButton = Key('slotEditor.saveButton');

  /// Edit mode only.
  static const Key closedSwitch = Key('slotEditor.closedSwitch');
  static const Key deleteButton = Key('slotEditor.deleteButton');

  static const List<Key> all = [
    startTimeTile,
    endTimeTile,
    priceField,
    saveButton,
  ];
  static const List<Key> editOnly = [closedSwitch, deleteButton];
}

/// Generate slots / bulk price.
class GeneratePricesKeys {
  static const Key modeSelector = Key('generatePrices.modeSelector');
  static const Key fromDateTile = Key('generatePrices.fromDateTile');
  static const Key toDateTile = Key('generatePrices.toDateTile');
  static const Key fromTimeTile = Key('generatePrices.fromTimeTile');
  static const Key toTimeTile = Key('generatePrices.toTimeTile');
  static const Key submitButton = Key('generatePrices.submitButton');

  /// Bulk-price mode only.
  static const Key priceField = Key('generatePrices.priceField');

  /// One per weekday chip, numbered by `DateTime.weekday` (1 = Monday):
  /// `generatePrices.weekdayChip.1`.
  static ValueKey<String> weekdayChip(int weekday) =>
      ValueKey('generatePrices.weekdayChip.$weekday');

  static const List<Key> all = [
    modeSelector,
    fromDateTile,
    toDateTile,
    submitButton,
  ];

  /// Only in bulk-price mode: the price field and the optional time window.
  static const List<Key> priceModeOnly = [
    priceField,
    fromTimeTile,
    toTimeTile,
  ];
}

/// The edit-price bottom sheet that opens from a slot's action menu.
class PriceSheetKeys {
  static const Key priceField = Key('priceSheet.priceField');
  static const Key saveButton = Key('priceSheet.saveButton');

  static const List<Key> all = [priceField, saveButton];
}

/// The announcement list.
class AnnouncementsKeys {
  static const Key newAnnouncementFab = Key('announcements.newAnnouncementFab');
  static const Key refreshIndicator = Key('announcements.refreshIndicator');

  /// Shown only when the list is empty: the template picker that starts a new
  /// announcement.
  static const Key templateList = Key('announcements.templateList');
  static ValueKey<String> templateCard(int index) =>
      ValueKey('announcements.templateCard.$index');

  /// Cancel, on a scheduled announcement only:
  /// `announcements.cancelButton.<announcement id>`.
  static ValueKey<String> cancelButton(String announcementId) =>
      ValueKey('announcements.cancelButton.$announcementId');

  static const List<Key> all = [newAnnouncementFab, refreshIndicator];
  static const List<Key> emptyOnly = [templateList];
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

  /// The picture on a user card, or the initials that stand in for it, keyed per member rather than per
  /// row: `users.avatar.<user id>`, and inside it exactly one of `users.avatarPhoto.<user id>` or
  /// `users.avatarInitials.<user id>`. G-MEDIA-04's pass is "the photo, initials where there is none", so a
  /// walk has to be able to say which of the two it is looking at without matching widget types.
  static ValueKey<String> avatar(String userId) => ValueKey('users.avatar.$userId');
  static ValueKey<String> avatarPhoto(String userId) => ValueKey('users.avatarPhoto.$userId');
  static ValueKey<String> avatarInitials(String userId) => ValueKey('users.avatarInitials.$userId');
  static ValueKey<String> blockButton(String userId) =>
      ValueKey('users.blockButton.$userId');

  static const List<Key> all = [searchField];
}

class SettingsKeys {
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

/// The club's own pictures, on the account tab.
class ClubMediaKeys {
  static const Key logoUploadButton = Key('clubMedia.logoUploadButton');
  static const Key logoPickCamera = Key('clubMedia.logoPickCamera');
  static const Key logoPickLibrary = Key('clubMedia.logoPickLibrary');
  static const Key logoProgress = Key('clubMedia.logoProgress');
  static const Key logoRetry = Key('clubMedia.logoRetry');
  static const Key coverUploadButton = Key('clubMedia.coverUploadButton');
  /// The cover the block draws. Only present when the club has one, which is what the takedown
  /// walks assert on: drawn before, absent after.
  static const Key coverImage = Key('clubMedia.coverImage');
  static const Key coverRemoveButton = Key('clubMedia.coverRemoveButton');
  static const Key coverProgress = Key('clubMedia.coverProgress');
  static const Key galleryAddButton = Key('clubMedia.galleryAddButton');
  static const Key galleryCount = Key('clubMedia.galleryCount');
  static const Key galleryTile = Key('clubMedia.galleryTile');
  static const Key galleryRemoveButton = Key('clubMedia.galleryRemoveButton');

  static const List<Key> all = [
    logoUploadButton,
    logoPickCamera,
    logoPickLibrary,
    logoProgress,
    logoRetry,
    coverUploadButton,
    coverImage,
    coverRemoveButton,
    coverProgress,
    galleryAddButton,
    galleryCount,
    galleryTile,
    galleryRemoveButton,
  ];
}

class AccountKeys {
  static const Key announcementsTile = Key('account.announcementsTile');
  static const Key avatarUploadButton = Key('account.avatarUploadButton');
  static const Key avatarProgress = Key('account.avatarProgress');

  /// The two states of the account's circle: the photo, or the initials that stand in for it.
  static const Key avatarPhoto = Key('account.avatarPhoto');
  static const Key avatarInitials = Key('account.avatarInitials');
  static const Key languageSelector = Key('account.languageSelector');
  static const Key logoutButton = Key('account.logoutButton');

  static const List<Key> all = [
    announcementsTile,
    avatarUploadButton,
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
