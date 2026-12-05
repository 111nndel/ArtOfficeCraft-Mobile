import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:record/record.dart';

import '../platform/application_storage.dart';
import 'dictation_audio.dart';
import 'dictation_spool.dart';
import 'gigaam_model.dart';
import 'word_dictation_input.dart';

const _files = [
  (name: 'model.int8.onnx', bytes: 242080937),
  (name: 'tokens.txt', bytes: 843),
];

/// Owns one microphone and one GigaAM worker for the Word dialog.
class GigaAmDictation implements WordDictationInput {
  GigaAmDictation(this.storage);

  final ApplicationStorage storage;
  AudioRecorder? _recorder;
  GigaAmModel? _engine;
  _Recording? _recording;
  Future<String?>? _active;
  bool _closed = false;

  Future<Directory> _cache() async => Directory(
    '${(await storage.workspaceDirectory()).path}/gigaam-v4-d39e2a20',
  );

  Future<({String model, String tokens})?> _installed() async {
    final cache = await _cache();
    for (final file in _files) {
      final target = File('${cache.path}/${file.name}');
      if (!await target.exists() || await target.length() != file.bytes) {
        return null;
      }
    }
    return (
      model: '${cache.path}/${_files[0].name}',
      tokens: '${cache.path}/${_files[1].name}',
    );
  }

  @override
  Future<bool> installed() async => await _installed() != null;

  @override
  Future<void> install(void Function(double?) onProgress) async {
    onProgress(null);
    if (storage case final AndroidApplicationStorage android) {
      await android.unpackDictation();
    } else {
      final cache = await (await _cache()).create(recursive: true);
      for (final file in _files) {
        final data = await rootBundle.load(
          'assets/dictation/gigaam/${file.name}',
        );
        if (data.lengthInBytes != file.bytes) {
          throw const FormatException('Invalid bundled speech model');
        }
        final target = File('${cache.path}/${file.name}');
        final temporary = File('${target.path}.pending');
        try {
          await temporary.writeAsBytes(
            data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
            flush: true,
          );
          await temporary.rename(target.path);
        } finally {
          if (await temporary.exists()) await temporary.delete();
        }
      }
    }
    onProgress(1);
  }

  @override
  Future<void> remove() async {
    await _engine?.close();
    _engine = null;
    final cache = await _cache();
    if (await cache.exists()) await cache.delete(recursive: true);
  }

  @override
  Future<String?> listen({
    required void Function() onReady,
    required void Function(String) onPartial,
  }) async {
    if (_closed || _recording != null) {
      throw StateError('Dictation is already active or closed');
    }
    final recording = _recording = _Recording();
    try {
      return await (_active = _listen(recording, onReady, onPartial));
    } finally {
      _recording = null;
      _active = null;
    }
  }

  Future<String?> _listen(
    _Recording recording,
    void Function() onReady,
    void Function(String) onPartial,
  ) async {
    final files = await _installed();
    if (recording.finished.isCompleted) return null;
    if (files == null) throw StateError('GigaAM model files are missing');
    final recorder = _recorder ??= AudioRecorder();
    if (!await recorder.hasPermission()) {
      if (recording.cancelled) return null;
      throw WordDictationFailure.microphonePermission;
    }
    if (recording.finished.isCompleted) return null;

    final engine = _engine ??= GigaAmModel(
      model: files.model,
      tokens: files.tokens,
    );
    try {
      await engine.prepare();
    } catch (_) {
      _engine = null;
      await engine.close();
      rethrow;
    }
    if (recording.finished.isCompleted) return null;

    final spool = DictationSpool(
      await Directory.systemTemp.createTemp('omnialldoc-dictation-'),
    );
    try {
      if (recording.finished.isCompleted) return null;
      return await _record(
        recording,
        recorder,
        engine,
        spool,
        onReady,
        onPartial,
      );
    } finally {
      await spool.close();
    }
  }

  Future<String?> _record(
    _Recording recording,
    AudioRecorder recorder,
    GigaAmModel engine,
    DictationSpool spool,
    void Function() onReady,
    void Function(String) onPartial,
  ) async {
    final pcm = DictationAudio();
    final transcript = StringBuffer();
    Future<void> decoding = Future.value();
    var waiting = 0, window = 0, captured = 0, previewLength = 0;
    var previewing = false, failed = false;
    void publish(String part) {
      if (recording.finished.isCompleted) return;
      onPartial(
        [
          if (transcript.isNotEmpty) transcript.toString(),
          if (part.isNotEmpty) part,
        ].join(' '),
      );
    }

    void enqueue(
      Future<Uint8List> Function() load, {
      required bool finalWindow,
    }) {
      if (finalWindow) {
        window++;
        previewLength = 0;
        waiting++;
      } else {
        previewing = true;
      }
      final epoch = window;
      decoding = decoding.then((_) async {
        try {
          if (recording.cancelled ||
              failed ||
              (!finalWindow && epoch != window)) {
            return;
          }
          final text = await engine.decode(await load());
          if (recording.cancelled) return;
          if (finalWindow && text.isNotEmpty) {
            if (transcript.isNotEmpty) transcript.write(' ');
            transcript.write(text);
            if (transcript.length >= 30000) recording.finish();
          }
          if (finalWindow || epoch == window) publish(finalWindow ? '' : text);
        } catch (error, stack) {
          failed = true;
          recording.fail(error, stack);
        } finally {
          if (finalWindow) {
            waiting--;
          } else {
            previewing = false;
          }
        }
      });
    }

    void enqueueFinal(Uint8List data) {
      final load = waiting == 0 && !previewing
          ? () async => data
          : spool.stage(data);
      enqueue(load, finalWindow: true);
    }

    var incompatibleFormat = false;
    if (Platform.isAndroid) {
      await recorder.setOnConfigChanged((config) {
        if (config.sampleRate != gigaAmSampleRate ||
            config.numChannels != 1 ||
            config.encoder != AudioEncoder.pcm16bits) {
          incompatibleFormat = true;
          recording.finish();
        }
      });
    }
    final audio = await recorder.startStream(
      const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: gigaAmSampleRate,
        numChannels: 1,
        androidConfig: AndroidRecordConfig(
          audioSource: AndroidAudioSource.voiceRecognition,
        ),
      ),
    );
    final subscription = audio.listen(
      (chunk) {
        if (recording.cancelled || failed || incompatibleFormat) return;
        captured += chunk.length;
        pcm.add(chunk, enqueueFinal);
      },
      onError: recording.fail,
      onDone: recording.finish,
    );
    final updates = Timer.periodic(const Duration(milliseconds: 2200), (_) {
      if (recording.finished.isCompleted || waiting != 0 || previewing) return;
      if (pcm.hasSpeech && pcm.length - previewLength >= gigaAmSampleRate) {
        previewLength = pcm.length;
        final preview = pcm.preview();
        enqueue(() async => preview, finalWindow: false);
      } else if (!pcm.hasSpeech && captured >= gigaAmSampleRate * 2) {
        publish('');
      }
    });
    try {
      if (!recording.finished.isCompleted) onReady();
      await recording.finished.future;
    } finally {
      updates.cancel();
      try {
        if (recording.cancelled) {
          await recorder.cancel();
        } else {
          await recorder.stop();
        }
      } finally {
        await subscription.cancel();
        if (!recording.cancelled && !failed && !incompatibleFormat) {
          final tail = pcm.finish();
          if (tail.isNotEmpty) enqueueFinal(tail);
        }
        await decoding;
      }
    }
    if (recording.cancelled) return null;
    if (incompatibleFormat && transcript.isEmpty) {
      throw WordDictationFailure.microphoneFormat;
    }
    if (failed && transcript.isEmpty) throw StateError('GigaAM decode failed');
    return transcript.toString();
  }

  @override
  void stop() => _recording?.finish();

  @override
  void cancel() {
    if (_recording case final recording?) {
      recording.cancelled = true;
      recording.finish();
    }
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    cancel();
    try {
      await _active;
    } catch (_) {
      // The dialog already receives the recording failure.
    }
    try {
      await _recorder?.dispose();
    } finally {
      await _engine?.close();
    }
  }
}

class _Recording {
  final finished = Completer<void>();
  bool cancelled = false;

  void finish() {
    if (!finished.isCompleted) finished.complete();
  }

  void fail(Object error, StackTrace stack) {
    if (!finished.isCompleted) finished.completeError(error, stack);
  }
}
