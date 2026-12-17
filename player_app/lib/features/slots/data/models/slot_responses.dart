import '../../../../core/helpers/format_helper.dart';
import '../../domain/entities/held_booking.dart';
import '../../domain/entities/pitch_calendar.dart';
import '../../domain/entities/slot.dart';

class SlotResponse {
  const SlotResponse._();

  static Slot fromJson(Map<String, dynamic> json) => Slot(
        id: json['id'] as String,
        startsAt: DateTime.parse(json['startsAt'] as String),
        endsAt: DateTime.parse(json['endsAt'] as String),
        price: (json['price'] as num).toDouble(),
        status: SlotStatus.parse(json['status'] as String),
        bookedByName: json['bookedByName'] as String?,
        bookedByAvatarUrl: json['bookedByAvatarUrl'] as String?,
        bookedByAvatarAssetId: json['bookedByAvatarAssetId'] as String?,
      );
}

class DayResponse {
  const DayResponse._();

  static DayAvailability fromJson(Map<String, dynamic> json) =>
      DayAvailability(FormatHelper.parseDate(json['date'] as String), json['availableCount'] as int);
}

class PitchCalendarResponse {
  const PitchCalendarResponse._();

  static PitchCalendar fromJson(Map<String, dynamic> json) => PitchCalendar(
        today: FormatHelper.parseDate(json['todayBusinessDate'] as String),
        windowDays: json['bookingWindowDays'] as int?,
      );
}

class HeldBookingResponse {
  const HeldBookingResponse._();

  static HeldBooking fromJson(Map<String, dynamic> json) {
    final slot = json['slot'] as Map<String, dynamic>;
    return HeldBooking(
      id: json['id'] as String,
      holdExpiresAt: DateTime.parse(json['holdExpiresAt'] as String),
      startsAt: DateTime.parse(slot['startsAt'] as String),
      endsAt: DateTime.parse(slot['endsAt'] as String),
      price: (json['price'] as num).toDouble(),
    );
  }
}
