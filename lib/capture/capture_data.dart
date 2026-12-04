import 'dart:convert';
import 'dart:typed_data';

import '../native/document_backend.dart';

class CaptureField {
  const CaptureField(this.label, this.value, {this.confidence});

  final String label, value;
  final double? confidence;
}

/// Reviewed input common to photo OCR, structured results and dictation.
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

  String html(
    String template, {
    required String title,
    required String language,
  }) {
    const escape = HtmlEscape();
    final entries = {
      'language': language == 'ru' ? 'ru' : 'en',
      'title': escape.convert(title),
      'fields': fields.isEmpty
          ? ''
          : '<dl>${fields.map((field) => '<div><dt>${escape.convert(field.label)}</dt><dd>${escape.convert(field.value)}</dd></div>').join()}</dl>',
      'text': text.trim().isEmpty
          ? ''
          : '<p class="transcript">${escape.convert(text.trim())}</p>',
    };
    return template.replaceAllMapped(
      RegExp(r'\{\{(\w+)\}\}'),
      (match) => entries[match[1]]!,
    );
  }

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
