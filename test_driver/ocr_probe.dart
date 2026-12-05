import 'dart:convert';
import 'dart:io';
import 'package:integration_test/integration_test_driver_extended.dart';

Future<void> main() => integrationDriver(responseDataCallback: (data) async {
  final value = data?['fixture'];
  if (value is String) {
    await File('build/recognition-probe/android-fixture.png').writeAsBytes(base64Decode(value));
  }
});
