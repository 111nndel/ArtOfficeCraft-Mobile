import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:llamadart/llamadart.dart';
import 'package:record/record.dart';

import '../platform/application_storage.dart';
import 'gigaam_model.dart';
import 'word_dictation_input.dart';

const _revision = 'd39e2a200f596315acef7003d246b65a73e9a327';
const _files = <({String name, String sha256, int bytes})>[
  (
    name: 'model.int8.onnx',
    sha256: '0f61ec8ca69517cb68e24531c5000053b80ab84cf7071cc294571edfae493462',
    bytes: 242080937,
  ),
  (
    name: 'tokens.txt',
    sha256: 'c6a37fab667d53c37e66835c90083808daa116c3993c5e93ce518b5a3896de6e',
    bytes: 843,
  ),
];

/// Owns one microphone and one GigaAM worker for the Word dialog.
class GigaAmDictation implements WordDictationInput {
  GigaAmDictation(this.storage);

  final ApplicationStorage storage;
  final _downloads = DefaultModelDownloadManager();
  final _downloadCancel = ModelDownloadCancelToken();
  AudioRecorder? _recorder;
  GigaAmModel? _engine;
  _Recording? _recording;
  Future<String?>? _active;
  bool _closed = false;

  Future<String> _cache() async =>
      '${(await storage.workspaceDirectory()).path}/gigaam-v4';

  Future<({String model, String tokens})?> _installed() async {
    final entries = await _downloads.list(cacheDirectory: await _cache());
    final paths = <String>[];
    for (final file in _files) {
      final entry = entries
          .where(
            (entry) =>
                entry.fileName == file.name &&
                entry.sha256 == file.sha256 &&
                entry.bytes == file.bytes,
          )
          .firstOrNull;
      if (entry == null || !await File(entry.filePath).exists()) return null;
      paths.add(entry.filePath);
    }
    return (model: paths[0], tokens: paths[1]);
  }

  @override
  Future<bool> installed() async => await _installed() != null;

  @override
  Future<void> install(void Function(double?) onProgress) async {
    final cache = await _cache();
    for (final file in _files) {
      final source = ModelSource.url(
        Uri.parse(
          'https://huggingface.co/ai-babai/gigaam-v4-onnx/resolve/'
          '$_revision/ctc-e2e/${file.name}',
        ),
      );
      await _downloads.ensureModel(
        source,
        options: ModelLoadOptions(
          cacheDirectory: cache,
          sha256: file.sha256,
          cancelToken: _downloadCancel,
        ),
        onProgress: file == _files.first
            ? (progress) => onProgress(progress.fraction)
            : null,
      );
    }
  }

  @override
  Future<void> remove() async {
    await _engine?.close();
    _engine = null;
    await _downloads.clear(cacheDirectory: await _cache());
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

    final pcm = BytesBuilder(copy: false);
    const bytesPerSecond = 2 * gigaAmSampleRate;
    const limit = bytesPerSecond * gigaAmMaxSeconds;
    Future<void>? preview;
    var previousLength = 0;
    var previousText = '';
    final audio = await recorder.startStream(
      const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: gigaAmSampleRate,
        numChannels: 1,
      ),
    );
    final subscription = audio.listen(
      (chunk) {
        final remaining = limit - pcm.length;
        if (remaining <= 0 || recording.cancelled) return;
        pcm.add(
          chunk.length <= remaining
              ? chunk
              : Uint8List.sublistView(chunk, 0, remaining),
        );
        if (pcm.length >= limit) recording.finish();
      },
      onError: recording.fail,
      onDone: recording.finish,
    );
    final deadline = Timer(
      const Duration(seconds: gigaAmMaxSeconds),
      recording.finish,
    );
    final updates = Timer.periodic(const Duration(milliseconds: 2200), (_) {
      if (recording.finished.isCompleted ||
          preview != null ||
          pcm.length - previousLength < bytesPerSecond) {
        return;
      }
      final snapshot = pcm.toBytes();
      preview = engine
          .decode(snapshot)
          .then<void>((text) {
            previousLength = snapshot.length;
            previousText = text;
            if (!recording.finished.isCompleted) onPartial(text);
          }, onError: recording.fail)
          .whenComplete(() => preview = null);
    });
    try {
      if (!recording.finished.isCompleted) onReady();
      await recording.finished.future;
    } finally {
      deadline.cancel();
      updates.cancel();
      try {
        if (recording.cancelled) {
          await recorder.cancel();
        } else {
          await recorder.stop();
        }
      } finally {
        await subscription.cancel();
        await preview;
      }
    }
    if (recording.cancelled) return null;
    final text = pcm.length == previousLength
        ? previousText
        : await engine.decode(pcm.takeBytes());
    return recording.cancelled ? null : text;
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
    _downloadCancel.cancel();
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
