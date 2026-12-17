// G-MEDIA-10 in the player app: a long-press on another player's photo offers a report, and the
// report names the picture the card was drawing. The sheet is tested against an injected sender, so
// what it sends is a fact and not a network's opinion; the walk is what proves the server hides it.
// ignore_for_file: depend_on_referenced_packages
import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/painting.dart' show ImageInfo, NetworkImage, OneFrameImageStreamCompleter, PaintingBinding;
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;

import 'package:player_app/core/di/injection_container.dart';
import 'package:player_app/core/helpers/snack_bar_helper.dart';
import 'package:player_app/core/helpers/media_helper.dart';
import 'package:player_app/core/keys.dart';
import 'package:player_app/core/l10n/app_delegates.dart';
import 'package:player_app/features/slots/domain/entities/slot.dart';
import 'package:player_app/features/slots/presentation/pages/home_screen/report_photo_sheet.dart';
import 'package:player_app/features/slots/presentation/pages/home_screen/slot_card.dart';

final _start = DateTime.now().add(const Duration(days: 1));
final _end = _start.add(const Duration(minutes: 90));

/// A booked card drawing another player's photo, which is the shape the goal starts from.
final _bookedWithPhoto = Slot(
  id: 'slot-1',
  startsAt: _start,
  endsAt: _end,
  price: 200,
  status: SlotStatus.booked,
  bookedByName: 'Zizo',
  bookedByAvatarUrl: 'users/owner/photo.webp',
  bookedByAvatarAssetId: 'asset-1',
);

Widget _localized(Widget child) => EasyLocalization(
      supportedLocales: const [Locale('en'), Locale('ar')],
      path: 'assets/translations',
      fallbackLocale: const Locale('en'),
      startLocale: const Locale('en'),
      saveLocale: false,
      child: Builder(
        builder: (context) => ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, _) => MaterialApp(
            locale: const Locale('en'),
            supportedLocales: const [Locale('ar'), Locale('en')],
            localizationsDelegates: withMaterialDelegates(context.localizationDelegates),
            home: Scaffold(body: child),
          ),
        ),
      ),
    );

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_localized(child));
  await tester.pump();
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

/// The sheet as the app opens it, with the report's answer under the test's control.
Widget _sheet({required PhotoReportSender send}) => Center(
      // The sheet pops with true on success; the walk proves what the board does next.
      child: ReportPhotoSheet(slot: _bookedWithPhoto, send: send),
    );

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    // EasyLocalization reads the saved locale out of shared_preferences before it will start, and the
    // plugin has no implementation in a widget test (Build APKs on 63a7aca: MissingPluginException on
    // plugins.flutter.io/shared_preferences, in this file's setUpAll).
    SharedPreferences.setMockInitialValues({});
    // A slot card formats its time range, and the formatter needs the timezone database before it will
    // answer (Build APKs on f41c7e7: LocationNotFoundException, "Tried to get location before
    // initializing timezone database").
    tzdata.initializeTimeZones();
    await EasyLocalization.ensureInitialized();
    await rootBundle.loadString('assets/translations/en.json');
    await initializeDateFormatting('en');
  });

  setUp(() {
    // The success path shows a snack bar; the helper no-ops without a navigator context.
    getIt.registerSingleton<SnackBarHelper>(SnackBarHelper(GlobalKey<NavigatorState>()));
  });

  tearDown(() async => getIt.reset());

  testWidgets('the card offers a long-press target only where it draws a photo', (tester) async {
    // Exercise a rendered image, not the errorBuilder returned for test HTTP requests.
    final provider = NetworkImage(absoluteMediaUrl(_bookedWithPhoto.bookedByAvatarUrl)!);
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawColor(const ui.Color(0xffffffff), ui.BlendMode.src);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(8, 8);
    picture.dispose();
    final cache = PaintingBinding.instance.imageCache;
    cache.putIfAbsent(provider, () => OneFrameImageStreamCompleter(SynchronousFuture(ImageInfo(image: image))));
    addTearDown(() => cache.evict(provider));

    var pressed = 0;
    await _pump(
      tester,
      SlotCard(slot: _bookedWithPhoto, onReportPhoto: () => pressed++),
    );
    expect(find.byKey(BoardKeys.playerAvatarReport), findsOneWidget);
    await tester.longPress(find.byKey(BoardKeys.playerAvatarReport));
    expect(pressed, 1);

    await _pump(
      tester,
      SlotCard(slot: Slot(
        id: 'slot-2',
        startsAt: _start,
        endsAt: _end,
        price: 200,
        status: SlotStatus.booked,
        bookedByName: 'Zizo',
      )),
    );
    expect(find.byKey(BoardKeys.playerAvatarReport), findsNothing,
        reason: 'a card with no photo has nothing to report');
  });

  testWidgets('the sheet sends the picture the card drew, the card and the reason', (tester) async {
    final sent = <Map<String, String?>>[];
    await _pump(
      tester,
      _sheet(
        send: ({required mediaAssetId, required slotId, required reason, note}) async {
          sent.add({'asset': mediaAssetId, 'slot': slotId, 'reason': reason, 'note': note});
          return null;
        },
      ),
    );

    expect(find.byKey(ReportKeys.sheet), findsOneWidget);
    expect(find.byKey(ReportKeys.note), findsOneWidget);
    expect(find.byKey(ReportKeys.submit), findsOneWidget);
    expect(find.byKey(ReportKeys.cancel), findsOneWidget);
    for (final reason in ReportPhotoSheet.reasons) {
      expect(find.byKey(ReportKeys.reason(reason)), findsOneWidget, reason: reason);
    }

    await tester.tap(find.byKey(ReportKeys.reason('NotThem')));
    await tester.pump();
    await tester.enterText(find.byKey(ReportKeys.note), 'that is not him');
    await tester.tap(find.byKey(ReportKeys.submit));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(sent, hasLength(1));
    expect(sent.single['asset'], 'asset-1', reason: 'the report names the picture, not the slot\'s occupant');
    expect(sent.single['slot'], 'slot-1');
    expect(sent.single['reason'], 'NotThem');
    expect(sent.single['note'], 'that is not him');
  });

  testWidgets('nothing can be sent before a reason is picked', (tester) async {
    var calls = 0;
    await _pump(
      tester,
      _sheet(
        send: ({required mediaAssetId, required slotId, required reason, note}) async {
          calls++;
          return null;
        },
      ),
    );

    // The sheet makes the mistake impossible rather than explaining it: Report is disabled until a
    // reason is chosen. A tap on a disabled button reaches nothing.
    final submit = tester.widget<ElevatedButton>(
      find.descendant(of: find.byKey(ReportKeys.submit), matching: find.byType(ElevatedButton)),
    );
    expect(submit.onPressed, isNull, reason: 'Report is tappable before a reason is picked');
    await tester.tap(find.byKey(ReportKeys.submit));
    await tester.pump();

    expect(calls, 0);

    await tester.tap(find.byKey(ReportKeys.reason('Other')));
    await tester.pump();
    final enabled = tester.widget<ElevatedButton>(
      find.descendant(of: find.byKey(ReportKeys.submit), matching: find.byType(ElevatedButton)),
    );
    expect(enabled.onPressed, isNotNull, reason: 'Report stayed disabled after a reason was picked');
  });

  testWidgets('a failed report keeps the sheet open and says so', (tester) async {
    await _pump(
      tester,
      _sheet(
        send: ({required mediaAssetId, required slotId, required reason, note}) async =>
            'The report was not sent. Please try again.',
      ),
    );

    await tester.tap(find.byKey(ReportKeys.reason('Other')));
    await tester.pump();
    await tester.tap(find.byKey(ReportKeys.submit));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byKey(ReportKeys.sheet), findsOneWidget, reason: 'a failure leaves the sheet where it was');
    expect(find.text('The report was not sent. Please try again.'), findsOneWidget);
  });
}
