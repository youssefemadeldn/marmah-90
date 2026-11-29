class HoldArgs {
  final String bookingId;
  final DateTime holdExpiresAt;
  final DateTime startsAt;
  final DateTime endsAt;
  final double price;
  const HoldArgs({
    required this.bookingId,
    required this.holdExpiresAt,
    required this.startsAt,
    required this.endsAt,
    required this.price,
  });
}
