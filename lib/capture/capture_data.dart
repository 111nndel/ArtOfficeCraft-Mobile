import 'dart:typed_data';

import '../native/document_backend.dart';

class CaptureField {
  const CaptureField(
    this.label,
    this.value, {
    this.confidence,
    this.needsReview = false,
  });

  final String label, value;
  final double? confidence;
  final bool needsReview;
}

/// Reviewed text and fields from document capture.
class CaptureData {
  const CaptureData({this.text = '', this.fields = const []});

  final String text;
  final List<CaptureField> fields;

  String get documentText => [
    for (final field in fields) '${field.label}: ${field.value}',
    if (text.trim().isNotEmpty) text.trim(),
  ].join('\n');

  List<List<String>> rows({
    required String fieldColumn,
    required String valueColumn,
  }) => [
    if (fields.isNotEmpty) [fieldColumn, valueColumn],
    for (final field in fields) [field.label, field.value],
    for (final line in text.trim().split('\n'))
      if (line.trim().isNotEmpty) [line.trim()],
  ];

  Future<Uint8List> createOfficeFile(
    NativeDocumentKind kind, {
    required String fieldColumn,
    required String valueColumn,
  }) async {
    if (kind != NativeDocumentKind.word && kind != NativeDocumentKind.grid) {
      throw ArgumentError.value(kind, 'kind');
    }
    final backend = NativeDocumentBackend(kind);
    try {
      if (kind == NativeDocumentKind.word) {
        return await backend.create(documentText);
      }
      final book = await backend.create();
      return await backend.edit(book, {
        'action': 'import_text_rows',
        'sheet': 0,
        'address': 'A1',
        'rows': rows(fieldColumn: fieldColumn, valueColumn: valueColumn),
      });
    } finally {
      await backend.close();
    }
  }
}
