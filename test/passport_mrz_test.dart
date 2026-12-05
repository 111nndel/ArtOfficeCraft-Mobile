import 'package:artofficecraft_mobile/capture/passport_mrz.dart';
import 'package:flutter_test/flutter_test.dart';

String digit(String value) {
  const weights = [7, 3, 1];
  var sum = 0;
  for (final (i, char) in value.split('').indexed) {
    sum += (int.tryParse(char) ?? 0) * weights[i % 3];
  }
  return '${sum % 10}';
}

void main() {
  final heading = 'PNRUSTESTOV<<IVAN<TESTOVI3'.padRight(44, '<');
  const number = '001000123', born = '010405', extra = '7230412111002<';
  final a = number + digit(number);
  final b = born + digit(born);
  final c = '<' * 7 + extra + digit(extra);
  final line = '${a}RUS${b}M$c${digit(a + b + c)}';

  test(
    'validated domestic passport becomes separate literal-valued fields',
    () {
      final fields = parseRussianPassportMrz('$heading\n$line');
      expect(
        {for (final field in fields) field.label: field.value},
        {
          'ФИО': 'ТЕСТОВ ИВАН ТЕСТОВИЧ',
          'Серия': '0017',
          'Номер': '000123',
          'Дата рождения': '05.04.01',
          'Дата выдачи': '12.04.23',
          'Код подразделения': '111-002',
        },
      );
      expect(fields.first.needsReview, isTrue);
      final collapsedFillers =
          line.substring(0, 21) +
          '<<<<' +
          line.substring(28, 41) +
          line.substring(42);
      expect(
        parseRussianPassportMrz('$heading\n$collapsedFillers')
            .map((f) => f.value),
        fields.map((f) => f.value),
      );
    },
  );

  test(
    'mixed alphabet noise and altered control digits do not export a passport',
    () {
      expect(looksLikeRussianPassport('PNRUS\nTESTOV<<<<'), isTrue);
      for (final position in [0, 9, 19, 29, 42, 43]) {
        final corrupt = line.replaceRange(
          position,
          position + 1,
          line[position] == '0' ? '1' : '0',
        );
        expect(parseRussianPassportMrz('$heading\n$corrupt'), isEmpty);
      }
      expect(parseRussianPassportMrz(line.substring(0, 41)), isEmpty);
      expect(parseRussianPassportMrz('$heading\n$line').length, 6);
    },
  );
}
