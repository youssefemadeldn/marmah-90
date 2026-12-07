// Entry point for `flutter drive` runs of integration_test/: it writes the
// test results (and any screenshots the test asks for) back to the host.
import 'package:integration_test/integration_test_driver.dart';

Future<void> main() => integrationDriver();
