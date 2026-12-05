import 'dart:async';
import 'dart:io';

import 'package:artofficecraft_mobile/capture/structured_ocr.dart';
import 'package:artofficecraft_mobile/dictation/gigaam_dictation.dart';
import 'package:artofficecraft_mobile/platform/application_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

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

  testWidgets(
    'RussianDocsOCR reads fields from two synthetic offline documents',
    (tester) async {
      addTearDown(closeStructuredOcr);
      final workspace = await const AndroidApplicationStorage()
          .workspaceDirectory();
      const fixtures = {
        '2_SYN_BIRTHCERT_2010.jpg': (
          'BIRTHCERT_1998',
          ['БОРИСОВА', 'АНАСТАСИЯ АЛЕКСЕЕВНА', '22.06.2010'],
        ),
        '1_SYN_BIRTHCERT_2020.jpg': (
          'BIRTHCERT_2018',
          ['КАЗАКОВ', 'ЛЕОНИД ВАДИМОВИЧ', '15.10.2020'],
        ),
      };
      for (final fixture in fixtures.entries) {
        final photo = await File('${workspace.path}/${fixture.key}')
            .readAsBytes();
        final document = await readStructuredDocument(photo);
        final (type, expected) = fixture.value;
        expect(document?.type, type);
        final values = document!.fields.map((field) => field.value);
        expect(values, containsAll(expected));
        expect(values.length, greaterThanOrEqualTo(8));
      }
    },
    timeout: const Timeout(Duration(minutes: 7)),
  );
}
