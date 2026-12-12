import 'dart:io';
import 'dart:typed_data';

/// A recording's finished PCM windows wait in private temporary storage rather
/// than keeping an unbounded backlog in RAM on slower devices.
final class DictationSpool {
  DictationSpool(this._directory);

  final Directory _directory;
  final _writes = <Future<Object>>{};
  int _next = 0;

  Future<Uint8List> Function() stage(Uint8List pcm) {
    final file = File('${_directory.path}/${_next++}.pcm');
    // Handle errors immediately, even when earlier windows are still decoding.
    final write = file
        .writeAsBytes(pcm)
        .then<Object>(
          (_) => file,
          onError: (Object error, StackTrace _) => error,
        );
    _writes.add(write);
    write.then((_) => _writes.remove(write));
    return () async {
      final result = await write;
      if (result is! File) throw result;
      try {
        return await result.readAsBytes();
      } finally {
        await result.delete();
      }
    };
  }

  Future<void> close() async {
    await Future.wait(_writes.toList());
    await _directory.delete(recursive: true);
  }
}
