import 'package:flutter/foundation.dart';

import 'failure.dart';
import 'locale_holder.dart';

String _t(String en, String ar) => LocaleHolder.isArabic ? ar : en;


/// The media refusals, in the app's own words. The API answers these in English and both apps are
/// Arabic-first, so without this an Arabic screen would show an English sentence. Only these codes take
/// the app's words; every other failure keeps the server's message, which is often the only place a
/// specific refusal is explained.
String? _mediaMessage(String? code) => switch (code) {
      'MEDIA_TOO_LARGE' => _t('That picture is too big for this spot. Choose a smaller one.',
          'الصورة أكبر من المسموح هنا. اختر صورة أصغر.'),
      'MEDIA_QUOTA_EXCEEDED' => _t('There is no room for another picture here. Remove one first.',
          'لا توجد مساحة لصورة أخرى. احذف صورة أولًا.'),
      'MEDIA_RATE_LIMITED' => _t('Too many uploads in the last hour. Try again later.',
          'رفعت صورًا كثيرة في الساعة الأخيرة. حاول لاحقًا.'),
      'MEDIA_UNSUPPORTED_TYPE' => _t('That file is not a picture. Choose a PNG, JPG or WebP image.',
          'هذا الملف ليس صورة. اختر صورة PNG أو JPG أو WebP.'),
      'MEDIA_KEY_NOT_OWNED' => _t('That upload does not belong to this account. Try again.',
          'هذا الرفع لا يخص هذا الحساب. حاول مرة أخرى.'),
      _ => null,
    };

String failureToMessage(Failure failure) {
  // The media codes first: they are the refusals a person can act on, and their words belong to the app.
  final media = _mediaMessage(failure.errorCode);
  if (media != null) return media;
  return switch (failure) {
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
}

String _generic() => _t('Something went wrong. Please try again.', 'حدث خطأ ما. حاول مرة أخرى.');
