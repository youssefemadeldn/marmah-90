import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import 'monitoring_service.dart';

enum AnalyticsConsent { unknown, accepted, declined }

@lazySingleton
class AnalyticsConsentCubit extends Cubit<AnalyticsConsent> {
  AnalyticsConsentCubit(this._monitoring) : super(AnalyticsConsent.unknown);

  final MonitoringService _monitoring;

  Future<void> load() async {
    final choice = await _monitoring.analyticsConsent();
    if (choice == null) {
      emit(AnalyticsConsent.unknown);
    } else {
      emit(choice ? AnalyticsConsent.accepted : AnalyticsConsent.declined);
    }
  }

  Future<void> setConsent(bool allow) async {
    await _monitoring.setAnalyticsConsent(allow);
    emit(allow ? AnalyticsConsent.accepted : AnalyticsConsent.declined);
  }
}
