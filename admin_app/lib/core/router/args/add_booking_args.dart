class AddBookingArgs {
  final String slotId;
  final DateTime startsAt;
  final DateTime endsAt;
  final double price;
  const AddBookingArgs({required this.slotId, required this.startsAt, required this.endsAt, required this.price});
}
