import 'dart:convert';
import 'dart:io';

import 'package:artofficecraft_mobile/platform/application_storage.dart';
import 'package:artofficecraft_mobile/platform/bundled_pdf_image_ocr.dart';
import 'package:artofficecraft_mobile/platform/offline_models.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class Models extends CachingAssetBundle {
  static const directory = 'assets/ocr/models';
  static const manifestPacks = {
    'paddle': (
      'paddle-db-ctc-v6-medium-geometry',
      ['det.onnx', 'rec.onnx', 'rec.txt', 'orient.onnx', 'unwarp.onnx'],
    ),
    'russianDocs': ('rdocs-latin-ctc', ['mrz.onnx', 'mrz.json']),
  };

  final loads = <String>[];
  bool broken = false;

  @override
  Future<ByteData> load(String key) async {
    if (key == offlineModelManifestAsset) {
      final manifest = jsonEncode({
        'schema': 1,
        'ocrCache': 'test-models',
        'packs': {
          for (final entry in manifestPacks.entries)
            entry.key: {
              'format': entry.value.$1,
              'files': [
                for (final name in entry.value.$2)
                  {
                    'path': '$directory/$name',
                    'size': name.length,
                    'sha256': sha256.convert(utf8.encode(name)).toString(),
                  },
              ],
            },
        },
      });
      return ByteData.sublistView(utf8.encode(manifest));
    }
    loads.add(key);
    final name = key.split('/').last;
    return ByteData.sublistView(utf8.encode(broken ? 'x' * name.length : name));
  }
}

void main() {
  test(
    'concurrent preparation copies once and repairs same-length corruption',
    () async {
      final root = await Directory.systemTemp.createTemp('aoc-ocr-models-');
      addTearDown(() => root.delete(recursive: true));
      final storage = DirectoryApplicationStorage(root);
      final assets = Models();
      final paths = await Future.wait([
        preparePdfOcrModels(storage, assets: assets),
        preparePdfOcrModels(storage, assets: assets),
      ]);
      expect(paths[0], paths[1]);
      expect(assets.loads.length, 7);
      final model = File('${paths[0]}/rec.onnx');
      await model.writeAsString('wrong!!!');
      await preparePdfOcrModels(storage, assets: assets);
      expect(assets.loads.length, 8);
      expect(await model.readAsString(), 'rec.onnx');
      expect(
        Directory(paths[0])
            .listSync()
            .where((file) => file.path.endsWith('.pending')),
        isEmpty,
      );
    },
  );

  test('bad bundled model fails and can be retried', () async {
    final root = await Directory.systemTemp.createTemp('aoc-ocr-models-');
    addTearDown(() => root.delete(recursive: true));
    final storage = DirectoryApplicationStorage(root);
    final assets = Models()..broken = true;
    await expectLater(
      preparePdfOcrModels(storage, assets: assets),
      throwsFormatException,
    );
    assets.broken = false;
    final path = await preparePdfOcrModels(storage, assets: assets);
    expect(await File('$path/det.onnx').readAsString(), 'det.onnx');
  });
}
