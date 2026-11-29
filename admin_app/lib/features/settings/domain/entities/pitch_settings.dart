import 'package:equatable/equatable.dart';

class PitchSettings extends Equatable {
  final String name;
  final String nameAr;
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
    required this.name,
    required this.nameAr,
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
        name, nameAr, openTime, closeTime, slotMinutes, defaultPrice, holdMinutes, contactPhone,
        reminderMinutesBefore, playerCancelMinutes, bookingWindowDays, maxActiveHolds, maxUpcoming,
      ];
}
