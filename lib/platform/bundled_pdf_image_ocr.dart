import 'dart:io';

import 'package:flutter/services.dart';

import '../native/native_pdf_image_ocr.dart';
import 'application_storage.dart';
import 'desktop_bundle.dart';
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
      ...models.requirePack('paddle', 'paddle-db-ctc-v6-medium-geometry').files,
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
  Future<({String paddle, String? mrz})>? prepared;

  Future<({String paddle, String? mrz})> resolve() async {
    if (isDesktopBundle) {
      final path = desktopAssets.resolve('assets/ocr/models/').toFilePath();
      return (paddle: path, mrz: path);
    }
    final catalog = await loadOfflineModels();
    final root = await storage.workspaceDirectory();
    final paddle = await installedOfflineModel(
      root,
      'paddle',
      catalog.requirePack('paddle', 'paddle-db-ctc-v6-medium-geometry'),
      verifyModels: true,
    );
    final mrz = await installedOfflineModel(
      root,
      'russianDocs',
      catalog.requirePack('russianDocs', 'rdocs-latin-ctc'),
      verifyModels: true,
    );
    final bundled = paddle == null || mrz == null
        ? await preparePdfOcrModels(storage)
        : null;
    return (
      paddle: paddle?.files.path ?? bundled!,
      mrz: mrz?.files.path ?? bundled,
    );
  }

  Future<({String paddle, String? mrz})> prepare() =>
      prepared ??= resolve().onError((Object error, StackTrace stack) {
        prepared = null;
        Error.throwWithStackTrace(error, stack);
      });

  return NativePdfImageOcr(
    library: isDesktopBundle ? desktopOnnxRuntime : 'libonnxruntime.so',
    models: () async => (await prepare()).paddle,
    mrzModels: () async => (await prepare()).mrz,
  );
}
