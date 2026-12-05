import 'dart:typed_data';

import 'package:flutter_file_dialog/flutter_file_dialog.dart';

import '../workspace/editor_kind.dart';

/// Saves an export through the file picker installed for the current platform.
typedef SaveDocumentData = Future<String?> Function({
  required Uint8List bytes,
  required String name,
  required String mimeType,
});

/// An opened file is an app-readable local copy. Null means cancellation;
/// failures throw and must leave the current document and dirty flag intact.
abstract interface class DocumentFiles {
  Future<String?> open(EditorKind kind);
  Future<String?> save({
    required EditorKind kind,
    required Uint8List bytes,
    required String name,
  });
}

/// The sole dependency on the existing Android/iOS file-dialog plugin.
final class MobileDocumentFiles implements DocumentFiles {
  const MobileDocumentFiles();

  @override
  Future<String?> open(EditorKind kind) => FlutterFileDialog.pickFile(
    params: OpenFileDialogParams(
      fileExtensionsFilter: [kind.extension],
      mimeTypesFilter: [kind.mimeType],
      allowedUtiTypes: [kind.utiType],
    ),
  );

  @override
  Future<String?> save({
    required EditorKind kind,
    required Uint8List bytes,
    required String name,
  }) => saveData(bytes: bytes, name: name, mimeType: kind.mimeType);

  static Future<String?> saveData({
    required Uint8List bytes,
    required String name,
    required String mimeType,
  }) => FlutterFileDialog.saveFile(
    params: SaveFileDialogParams(
      data: bytes,
      fileName: name,
      mimeTypesFilter: [mimeType],
    ),
  );
}
