import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';

const offlineModelManifestAsset = 'assets/offline-models.json';

/// Supported model interfaces. Versions and artifact hashes live in the manifest.
enum OfflineModelKind {
  paddle('paddle', 'paddle-db-ctc-v6-medium-geometry'),
  russianDocs('russianDocs', 'rdocs-latin-ctc'),
  dictation('dictation', 'sherpa-nemo-ctc-16k-64');

  const OfflineModelKind(this.id, this.format);

  final String id;
  final String format;
}

Future<OfflineModels> loadOfflineModels([AssetBundle? assets]) async {
  final data = jsonDecode(
    await (assets ?? rootBundle).loadString(offlineModelManifestAsset),
  ) as Map<String, dynamic>;
  if (data['schema'] != 1) {
    throw const FormatException('Unsupported offline model manifest');
  }
  return OfflineModels._(data);
}

class OfflineModels {
  const OfflineModels._(this._data);

  final Map<String, dynamic> _data;

  String get ocrCache => _cache('ocrCache');
  String get dictationCache => _cache('dictationCache');

  String _cache(String key) {
    final name = _data[key] as String;
    if (!RegExp(r'^[a-z0-9][a-z0-9-]*$').hasMatch(name)) {
      throw const FormatException('Invalid offline model cache');
    }
    return name;
  }

  Iterable<({String name, Iterable<String> notices})> get attributions sync* {
    for (final component in [
      ...(_data['packs'] as Map<String, dynamic>).values,
      _data['onnxRuntime'],
    ]) {
      yield (
        name: component['name'] as String,
        notices: (component['notices'] as List).map(
          (entry) => entry['path'] as String,
        ),
      );
    }
  }

  OfflineModelPack requirePack(OfflineModelKind kind) {
    final data = (_data['packs'] as Map<String, dynamic>)[kind.id];
    if (data is! Map<String, dynamic> || data['format'] != kind.format) {
      throw FormatException('Incompatible offline model: ${kind.id}');
    }
    return OfflineModelPack._(data);
  }
}

class OfflineModelPack {
  const OfflineModelPack._(this._data);

  final Map<String, dynamic> _data;

  String get name => _data['name'] as String;
  String get format => _data['format'] as String;

  List<OfflineModelFile> get files => [
    for (final entry in _data['files'] as List)
      OfflineModelFile._(
        entry['path'] as String,
        entry['size'] as int,
        entry['sha256'] as String,
      ),
  ];

  List<OfflineModelFile> get notices => [
    for (final entry in _data['notices'] as List)
      OfflineModelFile._(
        entry['path'] as String,
        entry['size'] as int,
        entry['sha256'] as String,
      ),
  ];
}

class OfflineModelFile {
  const OfflineModelFile._(this.asset, this.size, this.digest);

  final String asset;
  final int size;
  final String digest;

  String get name => asset.split('/').last;

  File inDirectory(Directory directory) => File('${directory.path}/$name');

  Future<bool> matches(Directory directory) async {
    final file = inDirectory(directory);
    if (!await file.exists() || await file.length() != size) return false;
    return (await sha256.bind(file.openRead()).first).toString() == digest;
  }

  Future<void> unpack(Directory directory, {AssetBundle? assets}) async {
    if (await matches(directory)) return;
    final data = await (assets ?? rootBundle).load(asset);
    final bytes = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    if (bytes.length != size || sha256.convert(bytes).toString() != digest) {
      throw FormatException('Invalid bundled model file: $name');
    }
    final target = inDirectory(directory);
    final temporary = File('${target.path}.pending');
    try {
      await temporary.writeAsBytes(bytes, flush: true);
      await temporary.rename(target.path);
    } finally {
      if (await temporary.exists()) await temporary.delete();
    }
  }

  Map<String, Object> toPlatformArguments() => {
    'asset': asset,
    'size': size,
    'sha256': digest,
  };
}

/// All paths refer to data imported and verified by the Android platform.
class InstalledOfflineModel {
  const InstalledOfflineModel._(this.directory, this.pack);

  final Directory directory;
  final OfflineModelPack pack;
  Directory get files => Directory('${directory.path}/files');
  Directory get licenses => Directory('${directory.path}/licenses');
}

Future<InstalledOfflineModel?> installedOfflineModel(
  Directory workspace,
  String id,
  OfflineModelPack bundled, {
  bool verifyModels = false,
}) async {
  final root = '${workspace.path}/model-packs/$id';
  try {
    final pointer = File('$root/active');
    if (!await pointer.exists() || await pointer.length() != 32) return null;
    final revision = await pointer.readAsString();
    if (!RegExp(r'^[0-9a-f]{32}$').hasMatch(revision)) return null;
    final directory = Directory('$root/$revision');
    final manifest = File('${directory.path}/model-pack.json');
    if (!await manifest.exists() || await manifest.length() > 16384) {
      return null;
    }
    final data =
        jsonDecode(await manifest.readAsString()) as Map<String, dynamic>;
    if (data['schema'] != 1 || data['id'] != id) return null;
    final pack = OfflineModelPack._(data['pack'] as Map<String, dynamic>);
    if (pack.format != bundled.format) return null;
    final installed = InstalledOfflineModel._(directory, pack);
    final expected = bundled.files.map((file) => file.name).toSet();
    final names = pack.files.map((file) => file.name).toSet();
    if (pack.files.length != expected.length ||
        !names.containsAll(expected) ||
        pack.notices.isEmpty) {
      return null;
    }
    for (final (directory, files) in [
      (installed.files, pack.files),
      (installed.licenses, pack.notices),
    ]) {
      for (final file in files) {
        final target = file.inDirectory(directory);
        if (!await target.exists() || await target.length() != file.size) {
          return null;
        }
      }
    }
    if (verifyModels) {
      for (final file in pack.files) {
        if (!await file.matches(installed.files)) return null;
      }
    }
    return installed;
  } on FileSystemException {
    return null;
  } on FormatException {
    return null;
  } on TypeError {
    return null;
  }
}
