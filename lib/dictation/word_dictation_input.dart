import '../platform/application_storage.dart';

typedef CreateWordDictationInput = WordDictationInput Function(
  ApplicationStorage storage,
);

abstract interface class WordDictationInput {
  Future<({String modelName, int modelBytes, bool installed})> status();
  Future<void> install(void Function(double? progress) onProgress);
  Future<void> remove();
  Future<String?> listen({
    required void Function() onReady,
    required void Function(String partial) onPartial,
  });
  void stop();
  void cancel();
  Future<void> close();
}

enum WordDictationFailure implements Exception {
  microphonePermission,
  microphoneFormat,
  storageFull,
}
