import 'package:equatable/equatable.dart';

enum BookingStatus {
  held,
  confirmed,
  cancelled,
  expired;

  static BookingStatus parse(String v) =>
      BookingStatus.values.firstWhere((s) => s.name == v.toLowerCase(), orElse: () => BookingStatus.expired);
}

class Booking extends Equatable {
  final String id;
  final DateTime startsAt;
  final DateTime endsAt;
  final BookingStatus status;
  final double price;
  final DateTime? holdExpiresAt;
  final DateTime? confirmedAt;
  final DateTime? canCancelUntil;
  final String? cancelledBy;
  final String? cancelReason;

  const Booking({
    required this.id,
    required this.startsAt,
    required this.endsAt,
    required this.status,
    required this.price,
    this.holdExpiresAt,
    this.confirmedAt,
    this.canCancelUntil,
    this.cancelledBy,
    this.cancelReason,
  });

  bool get cancelledByAdmin => status == BookingStatus.cancelled && cancelledBy != null && cancelledBy!.toLowerCase() == 'admin';

  /// True while the player is still allowed to cancel on their own.
  bool canCancel(DateTime now) =>
      (status == BookingStatus.confirmed || status == BookingStatus.held) && canCancelUntil != null && now.isBefore(canCancelUntil!);

  @override
  List<Object?> get props => [id, startsAt, endsAt, status, price, holdExpiresAt, confirmedAt, canCancelUntil, cancelledBy, cancelReason];
}
