import 'dart:io';

import 'package:flutter/services.dart';

import '../native/native_pdf_image_ocr.dart';
import 'application_storage.dart';
import 'offline_models.dart';

Future<void> _modelWrites = Future.value();

/// Recognition receives paths to verified, app-local ONNX assets.
Future<String> preparePdfOcrModels(
  ApplicationStorage storage, {
  AssetBundle? assets,
}) {
  final result = _modelWrites.then((_) async {
    final models = await loadOfflineModels(assets);
    final root = await storage.workspaceDirectory();
    final directory = await Directory('${root.path}/${models.ocrCache}')
        .create(recursive: true);
    for (final file in [
      ...models.requirePack('paddle', 'paddle-db-ctc-v5').files,
      ...models.requirePack('russianDocs', 'rdocs-latin-ctc').files,
    ]) {
      await file.unpack(directory, assets: assets);
    }
    return directory.path;
  });
  _modelWrites = result.then<void>(
    (_) {},
    onError: (Object _, StackTrace _) {},
  );
  return result;
}

NativePdfImageOcr bundledPdfImageOcr(ApplicationStorage storage) {
  Future<String>? prepared;
  return NativePdfImageOcr(
    library: 'libonnxruntime.so',
    models: () =>
        prepared ??= preparePdfOcrModels(storage)
            .onError((Object error, StackTrace stack) {
              prepared = null;
              Error.throwWithStackTrace(error, stack);
            }),
  );
}
