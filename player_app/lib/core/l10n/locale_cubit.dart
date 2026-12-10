import 'dart:ui';


import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../constants/app_constants.dart';
import '../monitoring/monitoring_service.dart';
import '../network/locale_holder.dart';
import '../storage/secure_storage_helper.dart';

@lazySingleton
class LocaleCubit extends Cubit<Locale> {
  final SecureStorageHelper _storage;
  LocaleCubit(this._storage) : super(const Locale('ar'));

  /// The locale to fall back to when nothing is saved yet. Arabic unless the
  /// build asks otherwise: the store walk builds pass
  /// --dart-define=START_LOCALE=en so their screenshots come out in English. A
  /// locale the person chose in the app is saved under [kLocaleKey] and always
  /// wins over this.
  static const String _startLocale =
      String.fromEnvironment('START_LOCALE', defaultValue: 'ar');

  Future<void> load() async {
    final saved = await _storage.getString(kLocaleKey);
    final code = saved ?? (_startLocale == 'en' ? 'en' : 'ar');
    _apply(code);
  }

  Future<void> change(String code) async {
    if (code != 'ar' && code != 'en') return;
    await _storage.saveString(kLocaleKey, code);
    _apply(code);
    AppAnalytics.event('language_changed', {'to': code});
  }


  void _apply(String code) {
    LocaleHolder.code = code;
    emit(Locale(code));
  }
}
