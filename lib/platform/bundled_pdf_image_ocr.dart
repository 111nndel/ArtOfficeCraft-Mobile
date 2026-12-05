import 'dart:io';

import 'package:flutter/services.dart';

import '../native/native_pdf_image_ocr.dart';
import 'application_storage.dart';

Future<void> _modelWrites = Future.value();

/// Models ship in Flutter assets. Only this app-owned directory is writable;
/// recognition receives a path to local ONNX models.
Future<String> preparePdfOcrModels(
  ApplicationStorage storage, {
  AssetBundle? assets,
}) {
  final result = _modelWrites.then((_) async {
    final root = await storage.workspaceDirectory();
    final directory = await Directory('${root.path}/ocr-paddle-v5-rdocs-v4')
        .create(recursive: true);
    for (final (name, size) in [
      ('det.onnx', 4826518),
      ('rec.onnx', 7887627),
      ('rec.txt', 1663),
      ('mrz.onnx', 21630958),
      ('mrz.json', 725),
    ]) {
      final target = File('${directory.path}/$name');
      if (await target.exists() && await target.length() == size) continue;
      final data = await (assets ?? rootBundle).load('assets/ocr/models/$name');
      if (data.lengthInBytes != size) {
        throw const FormatException('Invalid bundled OCR model');
      }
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
    return directory.path;
  });
  _modelWrites = result.then<void>(
    (_) {},
    onError: (Object _, StackTrace _) {},
  );
  return result;
}

NativePdfImageOcr bundledPdfImageOcr(ApplicationStorage storage) =>
    NativePdfImageOcr(
      library: 'libonnxruntime.so',
      models: () => preparePdfOcrModels(storage),
    );
