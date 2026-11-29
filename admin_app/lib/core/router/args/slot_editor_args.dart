class SlotEditorArgs {
  final DateTime date;
  final String? slotId;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final double? price;
  final bool isClosed;
  const SlotEditorArgs({required this.date, this.slotId, this.startsAt, this.endsAt, this.price, this.isClosed = false});

  bool get isEdit => slotId != null;
}
