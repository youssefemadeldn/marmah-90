import 'package:admin_app/core/helpers/format_helper.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FormatHelper.priceAmount', () {
    test('a whole amount shows bare, with no decimals', () {
      expect(FormatHelper.priceAmount(200), '200');
      expect(FormatHelper.priceAmount(0), '0');
      expect(FormatHelper.priceAmount(100000), '100000');
    });

    test('a stored 200.50 shows as 200.50, never as 201', () {
      expect(FormatHelper.priceAmount(200.50), '200.50');
      expect(FormatHelper.priceAmount(200.5), '200.50');
      expect(FormatHelper.priceAmount(199.99), '199.99');
      expect(FormatHelper.priceAmount(0.01), '0.01');
    });

    test('load then save keeps the stored value exactly', () {
      for (final stored in <double>[200.50, 200, 0, 199.99, 0.01, 100000, 1234.56]) {
        final shown = FormatHelper.priceAmount(stored);
        expect(double.parse(shown), stored, reason: 'a stored $stored shows "$shown" and must save back as $stored');
      }
    });
  });
}
