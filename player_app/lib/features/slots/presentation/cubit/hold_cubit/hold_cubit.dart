import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../../../core/network/failure_messages.dart' as core;
import '../../../../../core/monitoring/monitoring_service.dart';
import '../../../domain/repositories/slots_repository.dart';
import 'hold_state.dart';

@injectable
class HoldCubit extends Cubit<HoldState> {
  final SlotsRepository _repository;
  HoldCubit(this._repository) : super(const HoldInitial());

  Future<void> hold(String slotId) async {
    emit(const HoldLoading());
    final result = await _repository.hold(slotId);
    result.fold(
      (failure) => emit(HoldError(core.failureToMessage(failure), errorCode: failure.errorCode)),
      (booking) {
        AppAnalytics.event('hold_started', {
          'price_egp': booking.price,
          'lead_time_hours': booking.startsAt.difference(DateTime.now()).inHours,
        });
        emit(HoldSuccess(booking));
      },
    );
  }
}
