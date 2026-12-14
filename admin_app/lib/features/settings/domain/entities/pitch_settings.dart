import 'package:equatable/equatable.dart';

class PitchSettings extends Equatable {
  final String openTime;
  final String closeTime;
  final int slotMinutes;
  final double defaultPrice;
  final int holdMinutes;
  final String contactPhone;
  final int reminderMinutesBefore;
  final int playerCancelMinutes;
  final int? bookingWindowDays;
  final int? maxActiveHolds;
  final int? maxUpcoming;

  const PitchSettings({
    required this.openTime,
    required this.closeTime,
    required this.slotMinutes,
    required this.defaultPrice,
    required this.holdMinutes,
    required this.contactPhone,
    required this.reminderMinutesBefore,
    required this.playerCancelMinutes,
    this.bookingWindowDays,
    this.maxActiveHolds,
    this.maxUpcoming,
  });

  @override
  List<Object?> get props => [
        openTime, closeTime, slotMinutes, defaultPrice, holdMinutes, contactPhone,
        reminderMinutesBefore, playerCancelMinutes, bookingWindowDays, maxActiveHolds, maxUpcoming,
      ];
}
