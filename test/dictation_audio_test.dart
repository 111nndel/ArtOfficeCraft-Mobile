import 'dart:typed_data';

import 'package:artofficecraft_mobile/dictation/dictation_audio.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List audio(int frames, int sample) {
  final samples = Int16List(frames * gigaAmSampleRate ~/ 50);
  samples.fillRange(0, samples.length, sample);
  return samples.buffer.asUint8List();
}

void main() {
  test('a long recording keeps every voiced sample across model windows', () {
    final input = audio(50 * 61, 2600);
    final audioBuffer = DictationAudio();
    final decoded = BytesBuilder();
    final sizes = <int>[];
    void accept(Uint8List bytes) {
      sizes.add(bytes.length);
      decoded.add(bytes);
    }

    for (var start = 0; start < input.length; start += 3071) {
      audioBuffer.add(
        Uint8List.sublistView(
          input,
          start,
          (start + 3071).clamp(0, input.length),
        ),
        accept,
      );
    }
    accept(audioBuffer.finish());
    expect(sizes, [800000, 800000, 352000]);
    expect(decoded.takeBytes(), input);
  });

  test(
    'short noises and silence do not produce words, a pause ends speech',
    () {
      final audioBuffer = DictationAudio();
      final completed = <Uint8List>[];
      audioBuffer.add(audio(400, 0), completed.add);
      audioBuffer.add(audio(2, 3000), completed.add);
      audioBuffer.add(audio(200, 0), completed.add);
      expect(audioBuffer.hasSpeech, isFalse);
      expect(completed, isEmpty);
      audioBuffer.add(audio(80, 3000), completed.add);
      expect(audioBuffer.hasSpeech, isTrue);
      final size = audioBuffer.preview().length;
      audioBuffer.add(audio(40, 0), completed.add);
      expect(completed.single.length, size + audio(40, 0).length);
      expect(audioBuffer.finish(), isEmpty);
    },
  );
}
