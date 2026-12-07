import 'dart:io';

import 'package:flutter/services.dart';

import 'capture_data.dart';

const _capture = MethodChannel('omni/capture');

Future<({String type, List<CaptureField> fields})?> readStructuredDocument(
  Uint8List photo,
) async {
  if (!Platform.isAndroid) return null;
  final document = await _capture.invokeMapMethod<String, Object?>(
    'structuredOcr',
    photo,
  );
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
  }
}

Future<List<String>> structuredOcrLicenses() async {
  if (!Platform.isAndroid) return const [];
  return await _capture.invokeListMethod<String>('structuredOcrLicenses') ??
      const [];
}
