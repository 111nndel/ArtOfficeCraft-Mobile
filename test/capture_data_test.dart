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
}
