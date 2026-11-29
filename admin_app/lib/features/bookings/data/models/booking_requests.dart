class CreateBookingRequest {
  final String slotId;
  final String customerName;
  final String customerPhone;
  const CreateBookingRequest({required this.slotId, required this.customerName, required this.customerPhone});

  Map<String, dynamic> toJson() => {'slotId': slotId, 'customerName': customerName, 'customerPhone': customerPhone};
}

class CancelBookingRequest {
  final String? reason;
  const CancelBookingRequest({this.reason});

  Map<String, dynamic> toJson() => {if (reason != null && reason!.isNotEmpty) 'reason': reason};
}
