import '../../domain/entities/pitch_settings.dart';

class SettingsModel {
  const SettingsModel._();

  static PitchSettings fromJson(Map<String, dynamic> json) => PitchSettings(
        name: json['name'] as String,
        nameAr: (json['nameAr'] as String?) ?? '',
        openTime: json['openTime'] as String,
        closeTime: json['closeTime'] as String,
        slotMinutes: json['slotMinutes'] as int,
        defaultPrice: (json['defaultPrice'] as num).toDouble(),
        holdMinutes: json['holdMinutes'] as int,
        contactPhone: json['contactPhone'] as String,
        reminderMinutesBefore: json['reminderMinutesBefore'] as int,
        playerCancelMinutes: json['playerCancelMinutes'] as int,
        bookingWindowDays: json['bookingWindowDays'] as int?,
        maxActiveHolds: json['maxActiveHoldsPerPlayer'] as int?,
        maxUpcoming: json['maxUpcomingBookingsPerPlayer'] as int?,
      );
}
