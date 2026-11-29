import '../../domain/entities/slot_batch_result.dart';

class BatchResponse {
  final int created;
  final int skipped;
  final int updated;
  const BatchResponse({this.created = 0, this.skipped = 0, this.updated = 0});

  factory BatchResponse.fromJson(Map<String, dynamic> json) => BatchResponse(
        created: json['created'] as int? ?? 0,
        skipped: json['skipped'] as int? ?? 0,
        updated: json['updated'] as int? ?? 0,
      );

  SlotBatchResult toEntity() => SlotBatchResult(changed: created + updated, skipped: skipped);
}
