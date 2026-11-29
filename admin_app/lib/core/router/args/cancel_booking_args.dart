class CancelBookingArgs {
  final String bookingId;
  final String customerName;
  final String customerPhone;
  final DateTime startsAt;
  final DateTime endsAt;
  final double price;
  const CancelBookingArgs({
    required this.bookingId,
    required this.customerName,
    required this.customerPhone,
    required this.startsAt,
    required this.endsAt,
    required this.price,
  });
}
