import 'package:flutter/foundation.dart';

import 'failure.dart';
import 'locale_holder.dart';

String _t(String en, String ar) => LocaleHolder.isArabic ? ar : en;

String failureToMessage(Failure failure) => switch (failure) {
      ValidationFailure(:final message) => message,
      UnauthorizedFailure(:final message) => message ?? _t('Please sign in again.', 'من فضلك سجّل الدخول مرة أخرى.'),
      ForbiddenFailure(:final errorCode) => errorCode == 'NOT_CLUB_ADMIN'
          ? _t('This app is for club admins. A player signs in on the player app.',
              'هذا التطبيق لمديري النوادي. اللاعب يسجّل الدخول من تطبيق اللاعب.')
          : _t('This app is for club admins.', 'هذا التطبيق لمديري النوادي.'),
      NetworkFailure() => _t('No connection. Check your internet and try again.', 'لا يوجد اتصال. تأكد من الإنترنت وحاول مرة أخرى.'),
      CacheFailure() => _t('Could not read saved data.', 'تعذّر قراءة البيانات المحفوظة.'),
      ServerFailure(:final statusCode, :final message) =>
        statusCode >= 500 && kReleaseMode ? _generic() : (message.isEmpty ? _generic() : message),
      UnexpectedFailure(:final message) => kReleaseMode ? _generic() : message,
      _ => _generic(),
    };

String _generic() => _t('Something went wrong. Please try again.', 'حدث خطأ ما. حاول مرة أخرى.');
