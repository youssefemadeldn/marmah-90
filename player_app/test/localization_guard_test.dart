// Regression guard: every Material widget must build and work in every supported locale.
// ignore_for_file: depend_on_referenced_packages
import 'dart:io';

import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'package:player_app/core/l10n/app_delegates.dart';
import 'package:player_app/core/theme/app_theme.dart';

const _locales = [Locale('ar'), Locale('en')];

Widget _app(Locale locale, Widget Function(BuildContext) body) => ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, _) => MaterialApp(
        theme: AppTheme.darkTheme,
        locale: locale,
        supportedLocales: _locales,
        // Same list the apps use, starting from an empty base.
        localizationsDelegates: withMaterialDelegates(const []),
        home: Scaffold(body: Builder(builder: body)),
      ),
    );

Future<void> _pump(WidgetTester t, Widget w) async {
  await t.pumpWidget(w);
  await t.pumpAndSettle();
}

void main() {
  test('main.dart wires the shared delegates (not the bare easy_localization list)', () {
    final main = File('lib/main.dart').readAsStringSync();
    expect(main, contains('appDelegates(context)'));
    expect(main, isNot(contains('localizationsDelegates: context.localizationDelegates')));
  });

  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
  });

  for (final locale in _locales) {
    final code = locale.languageCode;
    group('locale $code', () {
      testWidgets('delegates provide Material localizations for every supported locale', (t) async {
        await _pump(t, _app(locale, (context) {
          for (final l in _locales) {
            expect(GlobalMaterialLocalizations.delegate.isSupported(l), isTrue, reason: 'no Material delegate for $l');
          }
          expect(Localizations.of<MaterialLocalizations>(context, MaterialLocalizations), isNotNull);
          expect(Directionality.of(context).toString(), contains(code == 'ar' ? 'rtl' : 'ltr'));
          return const SizedBox();
        }));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      });

      testWidgets('RefreshIndicator, fields, switches, segmented buttons, popup menu build', (t) async {
        await _pump(t, _app(locale, (context) => RefreshIndicator(
              onRefresh: () async {},
              child: ListView(children: [
                const TextField(decoration: InputDecoration(labelText: 'x')),
                TextFormField(validator: (_) => 'err', autovalidateMode: AutovalidateMode.always),
                SwitchListTile(value: true, onChanged: (_) {}, title: const Text('s')),
                SegmentedButton<String>(
                  segments: const [ButtonSegment(value: 'a', label: Text('a')), ButtonSegment(value: 'b', label: Text('b'))],
                  selected: const {'a'},
                ),
                PopupMenuButton<int>(itemBuilder: (_) => const [PopupMenuItem(value: 1, child: Text('one'))]),
                ElevatedButton(onPressed: () {}, child: const Text('go')),
                const Card(child: ListTile(title: Text('t'))),
              ]),
            )));
        await t.pumpAndSettle();
        await t.tap(find.byType(PopupMenuButton<int>));
        await t.pumpAndSettle();
        expect(find.text('one'), findsOneWidget);
        expect(t.takeException(), isNull);
      });

      testWidgets('dialog, bottom sheet, snack bar, date and time pickers open', (t) async {
        late BuildContext ctx;
        await _pump(t, _app(locale, (context) {
          ctx = context;
          return const SizedBox();
        }));
        await t.pumpAndSettle();

        showDialog<void>(context: ctx, builder: (_) => AlertDialog(title: const Text('d'), actions: [TextButton(onPressed: () {}, child: const Text('ok'))]));
        await t.pumpAndSettle();
        expect(find.byType(AlertDialog), findsOneWidget);
        Navigator.of(ctx).pop();
        await t.pumpAndSettle();

        showModalBottomSheet<void>(context: ctx, builder: (_) => const SizedBox(height: 100, child: Text('sheet')));
        await t.pumpAndSettle();
        expect(find.text('sheet'), findsOneWidget);
        Navigator.of(ctx).pop();
        await t.pumpAndSettle();

        ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('snack')));
        await t.pumpAndSettle();
        expect(find.text('snack'), findsOneWidget);

        showDatePicker(context: ctx, initialDate: DateTime(2026, 11, 29), firstDate: DateTime(2026), lastDate: DateTime(2027));
        await t.pumpAndSettle();
        expect(find.byType(DatePickerDialog), findsOneWidget);
        Navigator.of(ctx).pop();
        await t.pumpAndSettle();

        showTimePicker(context: ctx, initialTime: const TimeOfDay(hour: 13, minute: 0));
        await t.pumpAndSettle();
        expect(find.byType(TimePickerDialog), findsOneWidget);
        Navigator.of(ctx).pop();
        await t.pumpAndSettle();

        expect(t.takeException(), isNull);
      });
    });
  }
}
