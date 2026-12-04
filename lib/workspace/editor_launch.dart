import 'dart:typed_data';

/// A local request to open a document or create an empty file.
class EditorLaunch {
  const EditorLaunch({
    this.bytes,
    this.name,
    this.create = false,
    this.recovery,
  }) : read = null;

  const EditorLaunch.file({
    required this.name,
    required Future<Uint8List> Function() this.read,
  }) : bytes = null,
       create = false,
       recovery = null;

  final Future<Uint8List> Function()? read;
  final Uint8List? bytes;
  final String? name;
  final bool create;
  final Map<String, dynamic>? recovery;

  bool get hasDocument => bytes != null || read != null;

  Future<Uint8List> readDocument() async => read?.call() ?? bytes!;
}

typedef RememberFile = Future<void> Function(Uint8List bytes, String filename);
