// Runs the player app's real data layer (datasources, models, ApiManager) against a running backend.
// Usage: flutter test test_live --dart-define=LIVE_API=http://localhost:5000/api/v1
// Needs the backend in Development mode (seeded players player3@example.test / Dev-Passw0rd).
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:player_app/core/helpers/format_helper.dart';
import 'package:player_app/core/network/api_manager.dart';
import 'package:player_app/features/bookings/data/datasources/bookings_remote_data_source.dart';
import 'package:player_app/features/bookings/domain/entities/booking.dart';
import 'package:player_app/features/bookings/domain/repositories/bookings_repository.dart';
import 'package:player_app/features/slots/data/datasources/slots_remote_data_source.dart';
import 'package:player_app/features/slots/domain/entities/slot.dart';

const base = String.fromEnvironment('LIVE_API', defaultValue: 'http://localhost:5000/api/v1');

void main() {
  late ApiManager api;
  late SlotsRemoteDataSource slots;
  late BookingsRemoteDataSource bookings;

  setUpAll(() async {
    tzdata.initializeTimeZones();
    await initializeDateFormatting('en');
    final dio = Dio(BaseOptions(baseUrl: base, validateStatus: (_) => true));
    final r = await dio.post<Map<String, dynamic>>('/auth/login', data: {'email': 'player3@example.test', 'password': 'Dev-Passw0rd'});
    final token = r.data!['data']['accessToken'] as String;
    final authed = Dio(BaseOptions(baseUrl: base, headers: {'Authorization': 'Bearer $token'}, validateStatus: (s) => s != null && s < 400));
    api = ApiManager(authed);
    slots = SlotsRemoteDataSource(api);
    bookings = BookingsRemoteDataSource(api);
  });

  test('hold, confirm, list, details and cancel with the real parsers', () async {
    final cal = (await slots.getCalendar()).getOrElse(() => throw 'calendar failed');
    expect(cal.dayCount, 14);
    final days = (await slots.getDays(cal.today, cal.today.add(const Duration(days: 13)))).getOrElse(() => throw 'days failed');
    expect(days.length, 14);
    final day = days.lastWhere((d) => d.availableCount > 0);
    final list = (await slots.getSlots(day.date)).getOrElse(() => throw 'slots failed');
    final free = list.firstWhere((s) => s.status == SlotStatus.available);
    final held = (await slots.hold(free.id)).fold((f) => throw 'hold failed: $f', (h) => h);
    expect(held.holdExpiresAt.isAfter(DateTime.now()), isTrue);
    final confirmed = (await bookings.confirm(held.id)).fold((f) => throw 'confirm failed: $f', (b) => b);
    expect(confirmed.status, BookingStatus.confirmed);
    final mine = (await bookings.mine(BookingScope.upcoming, 1)).fold((f) => throw 'mine failed: $f', (p) => p);
    expect(mine.items.any((b) => b.id == held.id), isTrue);
    final details = (await bookings.details(held.id)).fold((f) => throw 'details failed: $f', (b) => b);
    expect(details.price, free.price);
    expect((await bookings.contactPhone()).getOrElse(() => null), isNotNull);
    expect((await bookings.cancel(held.id)).isRight(), isTrue);
    final after = (await bookings.details(held.id)).fold((f) => throw 'details failed: $f', (b) => b);
    expect(after.status, BookingStatus.cancelled);
    // pitch date maths used by the date strip
    expect(FormatHelper.apiDate(cal.today), matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));
  });
}
