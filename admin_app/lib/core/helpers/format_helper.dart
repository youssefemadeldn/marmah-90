import 'package:intl/intl.dart';
import 'package:timezone/timezone.dart' as tz;

import '../constants/app_constants.dart';
import '../network/locale_holder.dart';
import '../../l10n/app_strings.dart';

class FormatHelper {
  const FormatHelper._();

  static tz.TZDateTime pitchTime(DateTime utc) => tz.TZDateTime.from(utc.toUtc(), tz.getLocation(kPitchTimeZone));

  static DateTime pitchNowDate() {
    final now = pitchTime(DateTime.now().toUtc());
    return DateTime(now.year, now.month, now.day);
  }

  static DateTime parseDate(String value) {
    final parts = value.split('-').map(int.parse).toList();
    return DateTime(parts[0], parts[1], parts[2]);
  }

  static String apiDate(DateTime date) => DateFormat('yyyy-MM-dd', 'en').format(date);

  static DateTime pitchDateOf(DateTime utc) {
    final t = pitchTime(utc);
    return DateTime(t.year, t.month, t.day);
  }

  static DateTime pitchUtc(DateTime date, int hour, int minute) =>
      tz.TZDateTime(tz.getLocation(kPitchTimeZone), date.year, date.month, date.day, hour, minute).toUtc();

  static String time(AppStrings l10n, DateTime utc) {
    final t = pitchTime(utc);
    final hour12 = t.hour % 12 == 0 ? 12 : t.hour % 12;
    final minutes = t.minute.toString().padLeft(2, '0');
    final period = t.hour < 12 ? l10n.periodAm : l10n.periodPm;
    return '$hour12:$minutes $period';
  }

  static String timeRange(AppStrings l10n, DateTime startUtc, DateTime endUtc) =>
      l10n.timeRange(time(l10n, startUtc), time(l10n, endUtc));

  static String price(AppStrings l10n, num amount) => l10n.price(priceAmount(amount));

  /// A price as text: whole amounts bare, anything else with exactly two
  /// decimals (money-rules M-07). The same text goes into a price input, so a
  /// stored 200.50 loads as "200.50" and saves back as 200.50, not 201.
  static String priceAmount(num amount) =>
      amount == amount.roundToDouble() ? amount.toStringAsFixed(0) : amount.toStringAsFixed(2);

  static String day(DateTime date) => DateFormat('E d MMM', LocaleHolder.code).format(date).replaceAllMapped(
        RegExp(r'[\u0660-\u0669]'),
        (m) => (m[0]!.codeUnitAt(0) - 0x0660).toString(),
      );

  static String weekday(DateTime date) => DateFormat('E', LocaleHolder.code).format(date);

  static String dayNumber(DateTime date) => date.day.toString();

  static String fullDate(DateTime date) => DateFormat('EEEE d MMMM', LocaleHolder.code).format(date).replaceAllMapped(
        RegExp(r'[\u0660-\u0669]'),
        (m) => (m[0]!.codeUnitAt(0) - 0x0660).toString(),
      );

  /// Phone numbers stay left-to-right inside Arabic text (keeps the + in front).
  static String phone(String value) => '\u200E$value';

  static String countdown(Duration d) {
    final safe = d.isNegative ? Duration.zero : d;
    final m = safe.inMinutes.toString().padLeft(2, '0');
    final s = (safe.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}
