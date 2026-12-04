import 'dart:async';

import 'package:artofficecraft_mobile/dictation/android_dictation.dart';
import 'package:artofficecraft_mobile/native/native_word_screen.dart';
import 'package:artofficecraft_mobile/workspace/editor_launch.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'office_features_backend.dart';

class _WordBackend extends FeaturesBackend {
  _WordBackend(String text)
    : super({
        'paragraphs': [text],
        'tables': 0,
        'blocks': [
          {'block': 0, 'text': text, 'editable': true},
        ],
      });

  @override
  Future<Uint8List> edit(Uint8List bytes, Map<String, dynamic> request) async {
    expect(request['action'], 'paragraph');
    requests.add(request);
    final data = decode(bytes);
    final block = data['blocks'][request['block']];
    block['text'] = request['text'];
    data['paragraphs'] = [request['text']];
    return encode(data);
  }
}

void main() {
  testWidgets(
    'Word inserts only the accepted dictation at the selection and can undo it',
    (tester) async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final pending = Completer<String?>();
      int? session;
      messenger.setMockMethodCallHandler(dictationChannel, (call) async {
        final args = call.arguments as Map;
        if (call.method == 'listen') {
          expect(args['language'], 'en-US');
          session = args['id'] as int;
          return pending.future;
        }
        expect(args['id'], session);
        if (call.method == 'stop') pending.complete('new words');
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(dictationChannel, null),
      );

      final backend = _WordBackend('Left old Right');
      await tester.pumpWidget(
        MaterialApp(
          home: NativeWordScreen(
            backend: backend,
            launch: EditorLaunch(bytes: await backend.create()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey(('word-paragraph', 0))));
      await tester.pumpAndSettle();
      final inline = find.byKey(const Key('word-inline-input'));
      tester.widget<TextField>(inline).controller!.selection =
          const TextSelection(baseOffset: 5, extentOffset: 8);
      await tester.tap(find.byTooltip('Диктовка'));
      await tester.pumpAndSettle();
      expect(session, isNull);
      await tester.tap(find.text('English'));
      await tester.tap(find.text('Начать диктовку'));
      await tester.pumpAndSettle();
      expect(session, isNotNull);

      Future<void> partial(int id, String text) async {
        await messenger.handlePlatformMessage(
          dictationChannel.name,
          const StandardMethodCodec().encodeMethodCall(
            MethodCall('partial', {'id': id, 'text': text}),
          ),
          (_) {},
        );
        await tester.pump();
      }

      await partial(session! + 1, 'Другой сеанс');
      expect(find.text('Другой сеанс'), findsNothing);
      await partial(session!, 'new');
      expect(find.text('new'), findsOneWidget);
      await partial(session!, 'new words');
      expect(find.text('new'), findsNothing);
      expect(find.text('new words'), findsOneWidget);
      expect(backend.requests, isEmpty);
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Вставить'))
            .onPressed,
        isNull,
      );

      await tester.tap(find.text('Завершить диктовку'));
      await tester.pumpAndSettle();
      final preview = find.byKey(const Key('word-dictation-text'));
      expect(tester.widget<TextField>(preview).controller!.text, 'new words');
      expect(backend.requests, isEmpty);
      await tester.tap(find.text('Вставить'));
      await tester.pumpAndSettle();
      expect(backend.requests.single['text'], 'Left new words Right');
      expect(
        tester.widget<TextField>(inline).controller!.selection.baseOffset,
        14,
      );
      await tester.tap(find.byTooltip('Отменить'));
      await tester.pumpAndSettle();
      expect(backend.viewed!['paragraphs'], ['Left old Right']);
    },
  );

  testWidgets(
    'Closing Word dictation discards callbacks and leaves the document intact',
    (tester) async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final pending = Completer<String?>();
      final calls = <String>[];
      messenger.setMockMethodCallHandler(dictationChannel, (call) async {
        calls.add(call.method);
        if (call.method == 'listen') return pending.future;
        if (call.method == 'cancel') pending.complete('late result');
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(dictationChannel, null),
      );
      final backend = _WordBackend('Existing text');
      await tester.pumpWidget(
        MaterialApp(
          home: NativeWordScreen(
            backend: backend,
            launch: EditorLaunch(bytes: await backend.create()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Диктовка'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Начать диктовку'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Отмена'));
      await tester.pumpAndSettle();
      expect(calls, ['listen', 'cancel']);
      expect(backend.requests, isEmpty);
      expect(find.text('Existing text'), findsOneWidget);
      expect(find.text('late result'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
