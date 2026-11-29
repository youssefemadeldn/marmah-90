import 'package:admin_app/core/helpers/format_helper.dart';
import 'package:admin_app/core/network/locale_holder.dart';
import 'package:admin_app/l10n/app_strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest.dart' as tzdata;

void main() {
  setUpAll(() async {
    tzdata.initializeTimeZones();
    await initializeDateFormatting('en');
    await initializeDateFormatting('ar');
  });

  final start = DateTime.utc(2026, 12, 5, 13, 0);
  final end = DateTime.utc(2026, 12, 5, 14, 30);

  test('winter slot 13:00 UTC shows 3:00 PM in Cairo (UTC+2)', () {
    expect(FormatHelper.timeRange(_En(), start, end), '3:00 PM to 4:30 PM');
  });

  test('summer slot follows daylight saving (UTC+3)', () {
    expect(FormatHelper.time(_En(), DateTime.utc(2026, 7, 5, 12, 0)), '3:00 PM');
  });

  test('Arabic uses Arabic period words and Latin digits', () {
    expect(FormatHelper.timeRange(_Ar(), start, end), '3:00 م إلى 4:30 م');
    expect(FormatHelper.price(_Ar(), 180), '180 ج.م.');
  });

  test('English price has no decimals for whole amounts', () {
    expect(FormatHelper.price(_En(), 180), '180 EGP');
    expect(FormatHelper.price(_En(), 180.5), '180.50 EGP');
  });

  test('Arabic day label keeps English digits', () {
    LocaleHolder.code = 'ar';
    final label = FormatHelper.day(DateTime(2026, 12, 5));
    expect(RegExp(r'[\u0660-\u0669]').hasMatch(label), isFalse);
    expect(label.contains('5'), isTrue);
    LocaleHolder.code = 'en';
  });

  test('countdown formats mm:ss and never goes negative', () {
    expect(FormatHelper.countdown(const Duration(minutes: 9, seconds: 5)), '09:05');
    expect(FormatHelper.countdown(const Duration(seconds: -4)), '00:00');
  });
}

// Same strings as assets/translations/{en,ar}.json for the keys FormatHelper uses.
class _En extends AppStrings {
  @override
  String get periodAm => 'AM';
  @override
  String get periodPm => 'PM';
  @override
  String timeRange(String start, String end) => '$start to $end';
  @override
  String price(String amount) => '$amount EGP';
}

class _Ar extends AppStrings {
  @override
  String get periodAm => 'ص';
  @override
  String get periodPm => 'م';
  @override
  String timeRange(String start, String end) => '$start إلى $end';
  @override
  String price(String amount) => '$amount ج.م.';
}
