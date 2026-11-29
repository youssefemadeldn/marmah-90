import 'package:equatable/equatable.dart';

class SlotBatchResult extends Equatable {
  final int changed;
  final int skipped;
  const SlotBatchResult({required this.changed, this.skipped = 0});

  @override
  List<Object?> get props => [changed, skipped];
}
