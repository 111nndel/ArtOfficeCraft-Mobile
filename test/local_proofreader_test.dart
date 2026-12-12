import 'dart:convert';

import 'package:artofficecraft_mobile/ai/local_proofreader.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Proofreading gets read-only context around the exact selection', () {
    const selection = ' "Получил" письмо\t';
    final before = '${'а' * 120}😀Он';
    final after = ' 8 декабря.${'б' * 120}';
    final message = jsonDecode(
      proofreadingMessage(selection, before: before, after: after),
    ) as Map<String, dynamic>;
    expect(message['selection'], selection);
    expect(message['before'], '${'а' * 93}😀Он');
    expect(message['after'], ' 8 декабря.${'б' * 85}');
    expect(isProofreadingInput('а' * 512), isTrue);
    expect(isProofreadingInput('а' * 513), isFalse);
  });

  test(
    'Corrections preserve identifiers, dates, signed amounts and currency',
    () {
      const original = 'Счёт 00123 от 05/12/2026. Итого −12 500 ₽';
      expect(validProofreading(original, '$original.'), isTrue);
      for (final altered in [
        original.replaceFirst('00123', '123'),
        original.replaceFirst('05/12/2026', '12/05/2026'),
        original.replaceFirst('−12 500', '12 500'),
        original.replaceFirst('₽', '€'),
        original.replaceFirst('12 500', 'двенадцать тысяч'),
        '$original\nПримечание',
        '$original\u2028Примечание',
      ]) {
        expect(validProofreading(original, altered), isFalse);
      }
    },
  );
}
