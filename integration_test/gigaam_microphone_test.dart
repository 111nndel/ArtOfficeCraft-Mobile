import 'dart:ui' as ui;

import 'package:artofficecraft_mobile/capture/document_scan.dart';
import 'package:artofficecraft_mobile/platform/application_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:llamadart/llamadart.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const withScanner = bool.fromEnvironment('OMNI_SCAN_QA');

  if (withScanner) {
    testWidgets('PaddleOCR-VL-1.8 reads Russian and English offline', (
      tester,
    ) async {
      const storage = AndroidApplicationStorage();
      debugPrint('OCR probe: drawing test fixture');
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder)..drawColor(Colors.white, BlendMode.src);
      final painter = TextPainter(
        text: const TextSpan(
          text: 'ПРОВЕРКА ТЕКСТА\nOFFLINE TEST 001234',
          style: TextStyle(
            fontFamily: 'Roboto',
            fontSize: 36,
            color: Colors.black,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(canvas, const Offset(20, 25));
      painter.dispose();
      final picture = recorder.endRecording();
      final image = await picture.toImage(650, 176);
      picture.dispose();
      final data = (await image.toByteData(format: ui.ImageByteFormat.png))!;
      image.dispose();
      final png = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      await LlamaLogging.configure(level: LlamaLogLevel.debug,
        handler: (record) => debugPrint(record.message));
      debugPrint('Starting OCR on prepared synthetic bilingual image');
      final result = await const DocumentScanner(storage).recognize(png);
      expect(result.text, contains('ПРОВЕРКА ТЕКСТА'));
      expect(result.text, contains('OFFLINE TEST'));
    }, timeout: const Timeout(Duration(minutes: 5)));
  }
}
