import 'package:equatable/equatable.dart';

enum SlotStatus {
  available,
  held,
  booked,
  inProgress,
  closedForBooking,
  closed,
  past;

  static SlotStatus parse(String value) => SlotStatus.values
      .firstWhere((s) => s.name.toLowerCase() == value.toLowerCase(), orElse: () => SlotStatus.closed);
}

class Slot extends Equatable {
  final String id;
  final DateTime startsAt;
  final DateTime endsAt;
  final double price;
  final SlotStatus status;
  final String? bookedByName;
  final String? bookedByAvatarUrl;

  /// The asset row behind the photo the card draws. Sent when a player reports the picture, so the
  /// report names the picture that was on the card and not whatever is on that slot later.
  final String? bookedByAvatarAssetId;
  const Slot({
    required this.id,
    required this.startsAt,
    required this.endsAt,
    required this.price,
    required this.status,
    this.bookedByName,
    this.bookedByAvatarUrl,
    this.bookedByAvatarAssetId,
  });

  /// Time-derived status between server refreshes: flips to inProgress / closedForBooking / past
  /// exactly at the slot boundaries without waiting for the next fetch. Booking changes
  /// (available <-> held <-> booked) still come from the server.
  SlotStatus displayStatus(DateTime now) {
    if (!now.isBefore(endsAt)) return SlotStatus.past;
    if (status == SlotStatus.closed) return SlotStatus.closed;
    if (!now.isBefore(startsAt)) {
      return (status == SlotStatus.booked || status == SlotStatus.inProgress)
          ? SlotStatus.inProgress
          : SlotStatus.closedForBooking;
    }
    return status;
  }

  @override
  List<Object?> get props =>
      [id, startsAt, endsAt, price, status, bookedByName, bookedByAvatarUrl, bookedByAvatarAssetId];
}
