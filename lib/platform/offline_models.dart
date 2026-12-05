import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';

const offlineModelManifestAsset = 'assets/offline-models.json';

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

  OfflineModelPack requirePack(String id, String format) {
    final data = (_data['packs'] as Map<String, dynamic>)[id];
    if (data is! Map<String, dynamic> || data['format'] != format) {
      throw FormatException('Incompatible offline model: $id');
    }
    return OfflineModelPack._(data);
  }
}

class OfflineModelPack {
  const OfflineModelPack._(this._data);

  final Map<String, dynamic> _data;

  String get name => _data['name'] as String;

  List<OfflineModelFile> get files => [
    for (final entry in _data['files'] as List)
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
