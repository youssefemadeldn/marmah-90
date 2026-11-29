class CreateSlotRequest {
  final DateTime startsAt;
  final DateTime endsAt;
  final double price;
  const CreateSlotRequest({required this.startsAt, required this.endsAt, required this.price});

  Map<String, dynamic> toJson() => {
        'startsAt': startsAt.toUtc().toIso8601String(),
        'endsAt': endsAt.toUtc().toIso8601String(),
        'price': price,
      };
}

class UpdateSlotRequest {
  final DateTime? startsAt;
  final DateTime? endsAt;
  final double? price;
  final bool? isClosed;
  const UpdateSlotRequest({this.startsAt, this.endsAt, this.price, this.isClosed});

  Map<String, dynamic> toJson() => {
        if (startsAt != null) 'startsAt': startsAt!.toUtc().toIso8601String(),
        if (endsAt != null) 'endsAt': endsAt!.toUtc().toIso8601String(),
        if (price != null) 'price': price,
        if (isClosed != null) 'isClosed': isClosed,
      };
}

class GenerateSlotsRequest {
  final String fromDate;
  final String toDate;
  const GenerateSlotsRequest({required this.fromDate, required this.toDate});

  Map<String, dynamic> toJson() => {'fromDate': fromDate, 'toDate': toDate};
}

class BulkPriceRequest {
  final String fromDate;
  final String toDate;
  final double price;
  final List<String>? weekdays;
  final String? fromTime;
  final String? toTime;
  const BulkPriceRequest({required this.fromDate, required this.toDate, required this.price, this.weekdays, this.fromTime, this.toTime});

  Map<String, dynamic> toJson() => {
        'fromDate': fromDate,
        'toDate': toDate,
        'price': price,
        if (weekdays != null && weekdays!.isNotEmpty) 'weekdays': weekdays,
        if (fromTime != null) 'fromTime': fromTime,
        if (toTime != null) 'toTime': toTime,
      };
}
