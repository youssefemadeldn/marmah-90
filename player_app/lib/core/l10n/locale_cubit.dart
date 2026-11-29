import 'dart:ui';


import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../constants/app_constants.dart';
import '../network/locale_holder.dart';
import '../storage/secure_storage_helper.dart';

@lazySingleton
class LocaleCubit extends Cubit<Locale> {
  final SecureStorageHelper _storage;
  LocaleCubit(this._storage) : super(const Locale('ar'));

  Future<void> load() async {
    final saved = await _storage.getString(kLocaleKey);
    final code = saved ?? 'ar';
    _apply(code);
  }

  Future<void> change(String code) async {
    if (code != 'ar' && code != 'en') return;
    await _storage.saveString(kLocaleKey, code);
    _apply(code);
  }


  void _apply(String code) {
    LocaleHolder.code = code;
    emit(Locale(code));
  }
}
