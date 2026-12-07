import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import '../platform/desktop_bundle.dart';
import 'capture_data.dart';

const _capture = MethodChannel('omni/capture');
Process? _desktopRecognition;

Future<({String type, List<CaptureField> fields})?> readStructuredDocument(
  Uint8List photo,
) async {
  final document = Platform.isAndroid
      ? await _capture.invokeMapMethod<String, Object?>('structuredOcr', photo)
      : isDesktopBundle
      ? await _readDesktopDocument(photo)
      : null;
  if (document == null) return null;
  final fields = [
    for (final field in document['fields'] as List<Object?>)
      if (field case {
        'id': final String id,
        'label': final String label,
        'value': final String value,
        'needsReview': final bool needsReview,
      })
        CaptureField(label, value, id: id, needsReview: needsReview),
  ];
  return (type: document['type'] as String, fields: fields);
}

Future<void> closeStructuredOcr() async {
  if (Platform.isAndroid) {
    await _capture.invokeMethod<void>('closeStructuredOcr');
  } else {
    _desktopRecognition?.kill();
  }
}

Future<List<String>> structuredOcrLicenses() async {
  if (isDesktopBundle) {
    final directory = Directory.fromUri(
      desktopBundleRoot.resolve('lib/fields/licenses/'),
    );
    if (!await directory.exists()) return const [];
    return [
      await for (final entry in directory.list())
        if (entry is File) await entry.readAsString(),
    ];
  }
  if (!Platform.isAndroid) return const [];
  return await _capture.invokeListMethod<String>('structuredOcrLicenses') ??
      const [];
}

Future<Map<String, Object?>?> _readDesktopDocument(Uint8List photo) async {
  if (photo.isEmpty || photo.length > 24 * 1024 * 1024) {
    throw const FormatException('Invalid structured OCR photo size');
  }
  final name = Platform.isWindows
      ? 'omnialldoc-fields.exe'
      : 'omnialldoc-fields';
  final executable = desktopBundleRoot.resolve('lib/fields/$name').toFilePath();
  Process? process;
  try {
    process = await Process.start(executable, [photo.length.toString()]);
    _desktopRecognition = process;
    final output = process.stdout.transform(utf8.decoder).join();
    process.stdin.add(photo);
    final result = await Future.wait<Object?>([
      process.exitCode,
      output,
      process.stderr.drain<void>(),
      process.stdin.close(),
    ]).timeout(const Duration(minutes: 3));
    if (result.first != 0) {
      throw PlatformException(
        code: 'STRUCTURED_OCR',
        message: 'Document recognition failed',
      );
    }
    return (jsonDecode(result[1]! as String) as Map?)?.cast<String, Object?>();
  } on ProcessException {
    throw PlatformException(
      code: 'STRUCTURED_OCR',
      message: 'Document recognition unavailable',
    );
  } finally {
    process?.kill();
    if (identical(_desktopRecognition, process)) _desktopRecognition = null;
  }
}
