import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'clipboard_features_test.dart' as clipboard;
import 'native_editors_test.dart' as native;
import 'office_features_test.dart' as office;
import 'range_features_test.dart' as ranges;

// One APK and process. Group-scoped setup and teardown keep suites isolated.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  group('range_features', ranges.main);
  group('native_editors', native.main);
  group('office_features', office.main);
  group('clipboard_features', clipboard.main);
}
