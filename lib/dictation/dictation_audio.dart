import 'dart:typed_data';

const gigaAmSampleRate = 16000;
const gigaAmWindowSeconds = 25;

/// The model sees a bounded utterance. The recorder can keep sending PCM
/// across any number of utterances.
final class DictationAudio {
  static const _frameBytes = gigaAmSampleRate * 2 ~/ 50;
  static const _windowFrames = gigaAmWindowSeconds * 50;
  final _window = BytesBuilder(copy: false);
  Uint8List _frame = Uint8List(_frameBytes);
  int _fill = 0, _frames = 0, _voice = 0, _quiet = 0;

  bool get hasSpeech => _voice >= 5;
  int get length => _window.length;

  void add(Uint8List chunk, void Function(Uint8List) onWindow) {
    var offset = 0;
    while (offset < chunk.length) {
      final remaining = _frameBytes - _fill;
      final count = (chunk.length - offset).clamp(0, remaining);
      _frame.setRange(_fill, _fill + count, chunk, offset);
      _fill += count;
      offset += count;
      if (_fill != _frameBytes) continue;

      final samples = ByteData.sublistView(_frame);
      var power = 0;
      for (var i = 0; i < _frameBytes; i += 8) {
        final sample = samples.getInt16(i, Endian.little);
        power += sample * sample;
      }
      final quiet = power < (_frameBytes ~/ 8) * 180 * 180;
      _quiet = quiet ? _quiet + 1 : 0;
      if (!quiet) _voice++;
      final frame = _frame;
      _window.add(frame);
      _frame = Uint8List(_frameBytes);
      _fill = 0;
      _frames++;
      if (_frames == _windowFrames || (hasSpeech && _quiet >= 40)) {
        final pcm = _take();
        if (pcm.isNotEmpty) onWindow(pcm);
      } else if (_quiet >= 20 && !hasSpeech) {
        // Keep a little room tone before an onset, without filling a window
        // with silence while the user thinks.
        _window.clear();
        _window.add(frame);
        _frames = _quiet = 1;
        _voice = 0;
      }
    }
  }

  Uint8List preview() => _window.toBytes();

  Uint8List finish() {
    if (_fill >= 2) {
      _window.add(Uint8List.sublistView(_frame, 0, _fill - _fill % 2));
      _fill = 0;
    }
    return _take();
  }

  Uint8List _take() {
    final speech = hasSpeech;
    _frames = _voice = _quiet = 0;
    final data = _window.takeBytes();
    return speech ? data : Uint8List(0);
  }
}
