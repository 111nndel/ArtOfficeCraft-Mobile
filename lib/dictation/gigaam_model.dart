import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import '../native/document_worker.dart';
import 'dictation_audio.dart';

class GigaAmModel {
  GigaAmModel({required String model, required String tokens})
    : _worker = DocumentWorker(
        _serve,
        configuration: {'model': model, 'tokens': tokens},
      );

  final DocumentWorker _worker;

  Future<void> prepare() async => _worker.request('load', null);

  Future<String> decode(Uint8List pcm) async {
    if (pcm.length < 2) return '';
    if (pcm.length > gigaAmSampleRate * 2 * gigaAmWindowSeconds) {
      throw ArgumentError.value(pcm.length, 'pcm');
    }
    return await _worker.request(
      'decode',
      TransferableTypedData.fromList([pcm]),
    ) as String;
  }

  Future<void> close() => _worker.close();

  static void _serve((SendPort, Map<String, Object?>) args) {
    unawaited(_run(args));
  }

  static Future<void> _run((SendPort, Map<String, Object?>) args) async {
    final (reply, paths) = args;
    sherpa.OfflineRecognizer? engine;
    try {
      await serveDocumentWorker(reply, (operation, data) {
        if (operation == 'load') {
          sherpa.initBindings();
          engine ??= sherpa.OfflineRecognizer(
            sherpa.OfflineRecognizerConfig(
              feat: const sherpa.FeatureConfig(
                sampleRate: gigaAmSampleRate,
                featureDim: 64,
              ),
              model: sherpa.OfflineModelConfig(
                nemoCtc: sherpa.OfflineNemoEncDecCtcModelConfig(
                  model: paths['model']! as String,
                ),
                tokens: paths['tokens']! as String,
                numThreads: 2,
                debug: false,
              ),
            ),
          );
          return null;
        }
        final recognizer = engine;
        if (operation != 'decode' || recognizer == null) {
          throw StateError('GigaAM is not initialized');
        }
        final pcm = (data! as TransferableTypedData).materialize();
        final input = pcm.asByteData();
        final samples = Float32List(pcm.lengthInBytes ~/ 2);
        for (var i = 0; i < samples.length; i++) {
          samples[i] = input.getInt16(i * 2, Endian.little) / 32768;
        }
        final stream = recognizer.createStream();
        try {
          stream.acceptWaveform(samples: samples, sampleRate: gigaAmSampleRate);
          recognizer.decode(stream);
          return recognizer.getResult(stream).text.trim();
        } finally {
          stream.free();
        }
      });
    } finally {
      engine?.free();
    }
  }
}
