import 'dart:typed_data';

import '../native/document_backend.dart';

class CaptureField {
  const CaptureField(this.label, this.value, {this.needsReview = false});

  final String label, value;
  final bool needsReview;
}

/// Reviewed text and fields from document capture.
class CaptureData {
  const CaptureData({
    this.text = '',
    this.fields = const [],
    this.sheetRows = const [],
  });

  final String text;
  final List<CaptureField> fields;
  final List<List<String>> sheetRows;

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
    if (sheetRows.isNotEmpty)
      ...sheetRows
    else
      for (final line in text.split('\n'))
        if (line.trim().isNotEmpty) line.split('\t'),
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

final _tableTokens = RegExp(
  r'<(fcel|ecel|lcel|ucel|xcel|nl|ched|rhed|srow|fcel2|fcel3|fcel4)>',
);

/// Paddle's OTSL markers describe the grid. A continued span occupies a cell
/// in the export so subsequent values stay in the correct columns.
List<List<String>> parsePaddleTable(String text) {
  final markers = _tableTokens.allMatches(text).toList();
  if (markers.isEmpty) return const [];
  final rows = <List<String>>[];
  var row = <String>[];
  for (final (index, marker) in markers.indexed) {
    final token = marker[1];
    if (token == 'nl') {
      if (row.isNotEmpty) {
        rows.add(row);
        row = [];
      }
    } else if (const {'ecel', 'lcel', 'ucel', 'xcel'}.contains(token)) {
      row.add('');
    } else {
      final end = index + 1 < markers.length
          ? markers[index + 1].start
          : text.length;
      row.add(text.substring(marker.end, end).trim());
    }
  }
  if (row.isNotEmpty) rows.add(row);
  return rows;
}
