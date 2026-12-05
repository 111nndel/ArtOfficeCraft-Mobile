import 'dart:async';

import 'package:artofficecraft_mobile/dictation/gigaam_dictation.dart';
import 'package:artofficecraft_mobile/platform/application_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Android microphone supplies PCM to the real GigaAM worker', (
    tester,
  ) async {
    final input = GigaAmDictation(const AndroidApplicationStorage());
    addTearDown(input.close);
    await input.install((_) {});
    expect(await input.installed(), isTrue);

    var started = false;
    final preview = Completer<void>();
    final recording = input.listen(
      onReady: () => started = true,
      onPartial: (_) {
        if (!preview.isCompleted) preview.complete();
      },
    );
    // A preview requires microphone samples and a successful native decode.
    // A headless emulator can feed silence, so the text itself may be empty.
    await Future.any<void>([
      preview.future,
      recording.then((_) {
        if (!preview.isCompleted) {
          throw StateError('Microphone stopped before the first GigaAM decode');
        }
      }),
    ]).timeout(const Duration(seconds: 60));
    expect(started, isTrue);
    input.stop();
    expect(await recording.timeout(const Duration(seconds: 30)), isNotNull);
  }, timeout: const Timeout(Duration(minutes: 7)));
}
