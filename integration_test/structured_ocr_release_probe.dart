import 'package:artofficecraft_mobile/capture/structured_ocr.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

// This entry point is built only for the disposable release-mode emulator.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SizedBox.shrink());
  const fixtures = {
    '6_CR_INTPASSPORT_2011.jpg': (
      'INTPASSPORT_2011',
      {'Birth_place_ru', 'Licence_number'},
    ),
    'synth_01_SNILS_1996.jpg': ('SNILS_1996', {'Licence_number', 'Birth_date'}),
  };
  try {
    for (final fixture in fixtures.entries) {
      final (type, expectedFields) = fixture.value;
      final asset = await rootBundle.load('assets/ocr/models/${fixture.key}');
      final document = await readStructuredDocument(
        asset.buffer.asUint8List(asset.offsetInBytes, asset.lengthInBytes),
      );
      if (document?.type != type) {
        debugPrint(
          'OMNI_RELEASE_OCR_FAIL expected $type, got ${document?.type}',
        );
        return;
      }
      final ids = document!.fields.map((field) => field.id).whereType<String>();
      final missing = expectedFields.difference(ids.toSet());
      if (missing.isNotEmpty) {
        debugPrint('OMNI_RELEASE_OCR_FAIL $type missing ${missing.join(', ')}');
        return;
      }
      debugPrint('OMNI_RELEASE_OCR $type ${document.fields.length} fields');
    }
    debugPrint('OMNI_RELEASE_OCR_PASS');
  } on PlatformException catch (error) {
    debugPrint('OMNI_RELEASE_OCR_FAIL ${error.code}');
  } catch (error) {
    debugPrint('OMNI_RELEASE_OCR_FAIL ${error.runtimeType}');
  }
}
