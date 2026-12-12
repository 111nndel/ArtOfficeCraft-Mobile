import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show PlatformException;
import 'package:record/record.dart';

import '../platform/application_storage.dart';
import '../platform/offline_models.dart';
import 'dictation_audio.dart';
import 'dictation_spool.dart';
import 'gigaam_model.dart';
import 'word_dictation_input.dart';

/// Owns one microphone and one GigaAM worker for the Word dialog.
class GigaAmDictation implements WordDictationInput {
  GigaAmDictation(this.storage);

  final ApplicationStorage storage;
  AudioRecorder? _recorder;
  GigaAmModel? _engine;
  _Recording? _recording;
  Future<String?>? _active;
  bool _closed = false;
  String? _verifiedCache;

  Future<
    ({Directory cache, String cacheName, OfflineModelPack pack, bool imported})
  >
  _selected() async {
    final models = await loadOfflineModels();
    const kind = OfflineModelKind.dictation;
    final pack = models.requirePack(kind);
    final workspace = await storage.workspaceDirectory();
    final installed = await installedOfflineModel(workspace, kind.id, pack);
    return (
      cache:
          installed?.files ??
          Directory('${workspace.path}/${models.dictationCache}'),
      cacheName: models.dictationCache,
      pack: installed?.pack ?? pack,
      imported: installed != null,
    );
  }

  Future<bool> _isInstalled(
    Directory cache,
    List<OfflineModelFile> files,
  ) async {
    for (final file in files) {
      final target = file.inDirectory(cache);
      if (!await target.exists() ||
          await target.length() != file.size ||
          (_verifiedCache != cache.path && !await file.matches(cache))) {
        _verifiedCache = null;
        return false;
      }
    }
    _verifiedCache = cache.path;
    return true;
  }

  @override
  Future<({String modelName, int modelBytes, bool installed})> status() async {
    final selected = await _selected();
    final (:cache, :pack, cacheName: _, imported: _) = selected;
    final files = pack.files;
    return (
      modelName: pack.name,
      modelBytes: files.fold(0, (bytes, file) => bytes + file.size),
      installed: await _isInstalled(cache, files),
    );
  }

  @override
  Future<void> install(void Function(double?) onProgress) async {
    onProgress(null);
    _verifiedCache = null;
    final (:cache, :cacheName, :pack, :imported) = await _selected();
    final files = pack.files;
    try {
      if (imported) {
        if (!await _isInstalled(cache, files)) {
          throw const FormatException('Invalid imported dictation model');
        }
      } else if (storage case final AndroidApplicationStorage android) {
        await android.unpackModels(
          cacheName,
          files.map((file) => file.toPlatformArguments()).toList(),
        );
      } else {
        await cache.create(recursive: true);
        for (final file in files) {
          await file.unpack(cache);
        }
      }
    } on PlatformException catch (error) {
      if (error.code == 'MODEL_NO_SPACE') {
        throw WordDictationFailure.storageFull;
      }
      rethrow;
    } on FileSystemException catch (error) {
      if (error.osError?.errorCode == 28) {
        throw WordDictationFailure.storageFull;
      }
      rethrow;
    }
    _verifiedCache = cache.path;
    onProgress(1);
  }

  @override
  Future<void> remove() async {
    await _engine?.close();
    _engine = null;
    _verifiedCache = null;
    final selected = await _selected();
    if (storage case final AndroidApplicationStorage android
        when selected.imported) {
      await android.restoreBundledModel(OfflineModelKind.dictation.id);
    } else if (await selected.cache.exists()) {
      await selected.cache.delete(recursive: true);
    }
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
    final (:cache, :pack, cacheName: _, imported: _) = await _selected();
    final installed = await _isInstalled(cache, pack.files);
    if (recording.finished.isCompleted) return null;
    if (!installed) throw StateError('Dictation model files are missing');
    final recorder = _recorder ??= AudioRecorder();
    if (!await recorder.hasPermission()) {
      if (recording.cancelled) return null;
      throw WordDictationFailure.microphonePermission;
    }
    if (recording.finished.isCompleted) return null;

    final engine = _engine ??= GigaAmModel(
      model: '${cache.path}/model.int8.onnx',
      tokens: '${cache.path}/tokens.txt',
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
