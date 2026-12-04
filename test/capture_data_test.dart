import 'package:artofficecraft_mobile/capture/capture_data.dart';
import 'package:artofficecraft_mobile/capture/russian_docs_client.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Structured recognition keeps text identifiers and makes a printable escaped report', () {
    final fields = parseRussianDocsResponse({
      'stored': false,
      'fields': [
        {
          'name': 'Licence_number',
          'display': 'Number',
          'value': '001234',
          'conf': .9,
        },
        {
          'name': 'Comment',
          'display': 'Примечание',
          'value': '<script>{{text}}</script>',
        },
      ],
    });
    final data = CaptureData(
      fields: fields,
      text: 'Первая строка\nВторая строка',
    );
    expect(data.rows(fieldColumn: 'Поле', valueColumn: 'Значение'), [
      ['Поле', 'Значение'],
      ['Номер документа', '001234'],
      ['Примечание', '<script>{{text}}</script>'],
      ['Первая строка'],
      ['Вторая строка'],
    ]);
    final html = data.html(
      '<h1>{{title}}</h1>{{fields}}{{text}}',
      title: 'A & B',
      language: 'ru',
    );
    expect(html, contains('A &amp; B'));
    expect(html, contains('&lt;script&gt;{{text}}'));
    expect(html, isNot(contains('<script>')));
  });

  test('RussianDocsOCR requires HTTPS and a non-storing result', () {
    expect(russianDocsServer(' https://ocr.example.test:8443 ').port, 8443);
    for (final invalid in [
      'http://ocr.example.test',
      'https://user@ocr.example.test',
      'https://ocr.example.test/other',
      'https://ocr.example.test/?a=1',
    ]) {
      expect(() => russianDocsServer(invalid), throwsFormatException);
    }
    expect(
      () => parseRussianDocsResponse({'stored': true, 'fields': []}),
      throwsFormatException,
    );
  });
}
