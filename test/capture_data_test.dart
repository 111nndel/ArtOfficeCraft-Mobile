import 'package:artofficecraft_mobile/capture/capture_data.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'Structured recognition preserves text identifiers in exported rows',
    () {
      const fields = [
        CaptureField('Номер документа', '001234'),
        CaptureField('Примечание', '<script>{{text}}</script>'),
      ];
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
    },
  );
  test('Paddle table rows retain cell positions and literal values', () {
    final rows = parsePaddleTable(
      '<fcel>Код<lcel><fcel>Description<nl>'
      '<fcel>001234<fcel>=1+2<fcel>OFFLINE TEST<nl>',
    );
    final capture = CaptureData(sheetRows: rows);
    expect(capture.rows(fieldColumn: 'Field', valueColumn: 'Value'), [
      ['Код', '', 'Description'],
      ['001234', '=1+2', 'OFFLINE TEST'],
    ]);
  });
}
