import 'package:artofficecraft_mobile/capture/capture_platform.dart';
import 'package:artofficecraft_mobile/capture/capture_screen.dart';
import 'package:artofficecraft_mobile/platform/application_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Dictation delivers editable text to the shared review', (
    tester,
  ) async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(captureChannel, (call) async {
      calls.add(call);
      return call.method == 'listen' ? 'Распознанная фраза' : null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(captureChannel, null));
    await tester.pumpWidget(
      MaterialApp(
        home: CaptureScreen(
          source: CaptureSource.speech,
          storage: const AndroidApplicationStorage(),
          openFile: (_, _, _) async {},
        ),
      ),
    );
    expect(calls, isEmpty);
    await tester.tap(find.text('Начать диктовку'));
    await tester.pumpAndSettle();
    expect(calls.single.method, 'listen');
    expect(calls.single.arguments, {'language': 'ru-RU'});
    final field = tester.widget<TextField>(
      find.byKey(const Key('capture-reviewed-text')),
    );
    expect(field.controller!.text, 'Распознанная фраза');
    expect(field.readOnly, false);
    expect(find.text('В Word'), findsOneWidget);
    expect(find.text('В Excel'), findsOneWidget);
  });
}
