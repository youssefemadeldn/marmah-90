import 'package:equatable/equatable.dart';

enum HoldPhase { holding, confirming, cancelling, confirmed, cancelled, expired }

class HoldFlowState extends Equatable {
  final HoldPhase phase;
  final Duration remaining;
  final String? errorMessage;
  final String? errorCode;
  const HoldFlowState({required this.phase, required this.remaining, this.errorMessage, this.errorCode});

  bool get busy => phase == HoldPhase.confirming || phase == HoldPhase.cancelling;
  bool get finished => phase == HoldPhase.confirmed || phase == HoldPhase.cancelled || phase == HoldPhase.expired;

  HoldFlowState copyWith({HoldPhase? phase, Duration? remaining, String? errorMessage, String? errorCode, bool clearError = false}) =>
      HoldFlowState(
        phase: phase ?? this.phase,
        remaining: remaining ?? this.remaining,
        errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
        errorCode: clearError ? null : (errorCode ?? this.errorCode),
      );

  @override
  List<Object?> get props => [phase, remaining, errorMessage, errorCode];
}
