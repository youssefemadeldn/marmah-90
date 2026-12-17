import 'package:flutter_test/flutter_test.dart';
import 'package:player_app/core/network/failure.dart';
import 'package:player_app/core/network/failure_messages.dart';
import 'package:player_app/core/network/locale_holder.dart';

/// The media refusals are the ones a person can act on, and their words belong to the app rather than to
/// the server, which answers in English while both apps are Arabic-first.
void main() {
  tearDown(() => LocaleHolder.code = 'en');

  test('each media code gets its own sentence, in both languages', () {
    const codes = [
      'MEDIA_TOO_LARGE',
      'MEDIA_QUOTA_EXCEEDED',
      'MEDIA_RATE_LIMITED',
      'MEDIA_UNSUPPORTED_TYPE',
      'MEDIA_KEY_NOT_OWNED',
    ];
    for (final code in codes) {
      LocaleHolder.code = 'en';
      final english = failureToMessage(ValidationFailure('server words', errorCode: code));
      LocaleHolder.code = 'ar';
      final arabic = failureToMessage(ValidationFailure('server words', errorCode: code));
      expect(english, isNot('server words'), reason: '$code kept the server\'s English message');
      expect(arabic, isNot('server words'), reason: '$code kept the server\'s English message in Arabic');
      expect(arabic, isNot(english), reason: '$code has no Arabic sentence');
      expect(RegExp(r'[\u0600-\u06FF]').hasMatch(arabic), isTrue, reason: '$code\'s Arabic is not Arabic');
    }
  });

  test('the same code is read on a 429 as on a 422', () {
    LocaleHolder.code = 'en';
    final limited = failureToMessage(const ServerFailure(429, 'Too many uploads', errorCode: 'MEDIA_RATE_LIMITED'));
    expect(limited.toLowerCase(), contains('hour'));
  });

  test('a failure with no media code keeps the server\'s own words', () {
    LocaleHolder.code = 'en';
    expect(failureToMessage(const ValidationFailure('The name is required.')), 'The name is required.');
    expect(failureToMessage(const ValidationFailure('Something else.', errorCode: 'SOMETHING_ELSE')),
        'Something else.');
  });
}
