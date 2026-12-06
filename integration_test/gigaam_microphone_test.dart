import 'dart:async';
import 'dart:ui' as ui;

import 'package:artofficecraft_mobile/capture/document_scan.dart';
import 'package:artofficecraft_mobile/dictation/gigaam_dictation.dart';
import 'package:artofficecraft_mobile/platform/application_storage.dart';
import 'package:artofficecraft_mobile/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const withScanner = bool.fromEnvironment('OMNI_SCAN_QA');

  testWidgets(
    'The scanner opens and takes a picture with the Android camera offline',
    (tester) async {
      await tester.pumpWidget(const OmnialldocApp(initialLanguage: 'ru'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Распознавание'));
      final shutter = find.widgetWithText(FilledButton, 'Снять документ');
      final limit = DateTime.now().add(const Duration(seconds: 25));
      while (shutter.evaluate().isEmpty ||
          tester.widget<FilledButton>(shutter).onPressed == null) {
        if (DateTime.now().isAfter(limit)) {
          fail('The scanner did not start streaming from the Android camera');
        }
        await tester.pump(const Duration(milliseconds: 150));
        await Future<void>.delayed(const Duration(milliseconds: 150));
      }
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(find.byType(AndroidView), findsOneWidget);
      await tester.tap(shutter);
      final review = withScanner
          ? find.text('Открыть камеру')
          : find.text(
              'Установите PaddleOCR-VL-1.8 в настройках «Офлайн-модели».',
            );
      final captureLimit = DateTime.now().add(const Duration(minutes: 2));
      while (review.evaluate().isEmpty) {
        if (DateTime.now().isAfter(captureLimit)) {
          fail('The scanner did not load the captured photo into review');
        }
        await tester.pump(const Duration(milliseconds: 150));
        await Future<void>.delayed(const Duration(milliseconds: 150));
      }
      expect(find.byType(AndroidView), findsNothing);
      await tester.tap(find.byTooltip('Закрыть'));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  testWidgets('Android microphone supplies PCM and GigaAM loads on device', (
    tester,
  ) async {
    final input = GigaAmDictation(const AndroidApplicationStorage());
    addTearDown(input.close);
    await input.install((_) {});
    expect((await input.status()).installed, isTrue);

    var started = false;
    final preview = Completer<void>();
    final recording = input.listen(
      onReady: () => started = true,
      onPartial: (_) {
        if (!preview.isCompleted) preview.complete();
      },
    );
    // The emulator can supply silence. A preview signal still requires
    // captured PCM and a loaded native model.
    await Future.any<void>([
      preview.future,
      recording.then((_) {
        if (!preview.isCompleted) {
          throw StateError('Microphone stopped before it supplied PCM');
        }
      }),
    ]).timeout(const Duration(seconds: 60));
    expect(started, isTrue);
    // Silence can be supplied by an emulator, but the session must survive
    // beyond one model window until the caller explicitly stops recording.
    await Future.any<void>([
      Future<void>.delayed(const Duration(seconds: 30)),
      recording.then((_) => throw StateError('Dictation stopped by itself')),
    ]);
    input.stop();
    expect(await recording.timeout(const Duration(seconds: 30)), isNotNull);
  }, timeout: const Timeout(Duration(minutes: 7)));

  if (withScanner) {
    testWidgets('PaddleOCR-VL-1.8 reads Russian and English offline', (
      tester,
    ) async {
      const storage = AndroidApplicationStorage();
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
      final result = await const DocumentScanner(storage).recognize(png);
      expect(result.text, contains('ПРОВЕРКА ТЕКСТА'));
      expect(result.text, contains('OFFLINE TEST'));
    }, timeout: const Timeout(Duration(minutes: 9)));
  }
}
