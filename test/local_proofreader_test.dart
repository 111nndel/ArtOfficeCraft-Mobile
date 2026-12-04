import 'package:artofficecraft_mobile/ai/local_proofreader.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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
      ]) {
        expect(validProofreading(original, altered), isFalse);
      }
    },
  );
}
