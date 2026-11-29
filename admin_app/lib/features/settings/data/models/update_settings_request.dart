import '../../domain/entities/pitch_settings.dart';

class UpdateSettingsRequest {
  final PitchSettings settings;
  const UpdateSettingsRequest(this.settings);

  Map<String, dynamic> toJson() => {
        'name': settings.name,
        'nameAr': settings.nameAr.isEmpty ? null : settings.nameAr,
        'openTime': settings.openTime,
        'closeTime': settings.closeTime,
        'slotMinutes': settings.slotMinutes,
        'defaultPrice': settings.defaultPrice,
        'holdMinutes': settings.holdMinutes,
        'contactPhone': settings.contactPhone,
        'reminderMinutesBefore': settings.reminderMinutesBefore,
        'playerCancelMinutes': settings.playerCancelMinutes,
        'bookingWindowDays': settings.bookingWindowDays,
        'maxActiveHoldsPerPlayer': settings.maxActiveHolds,
        'maxUpcomingBookingsPerPlayer': settings.maxUpcoming,
      };
}
