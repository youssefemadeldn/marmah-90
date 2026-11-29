import 'dart:ui';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../constants/app_constants.dart';
import '../network/locale_holder.dart';
import '../storage/secure_storage_helper.dart';

@lazySingleton
class LocaleCubit extends Cubit<Locale> {
  final SecureStorageHelper _storage;
  LocaleCubit(this._storage) : super(const Locale('en'));

  Future<void> load() async {
    final saved = await _storage.getString(kLocaleKey);
    final code = saved ?? _fromDevice();
    _apply(code);
  }

  Future<void> change(String code) async {
    if (code != 'ar' && code != 'en') return;
    await _storage.saveString(kLocaleKey, code);
    _apply(code);
  }

  String _fromDevice() => PlatformDispatcher.instance.locale.languageCode == 'ar' ? 'ar' : 'en';

  void _apply(String code) {
    LocaleHolder.code = code;
    emit(Locale(code));
  }
}
