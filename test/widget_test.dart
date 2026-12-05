import 'package:flutter_test/flutter_test.dart';
import 'package:artofficecraft_mobile/main.dart';

void main() {
  testWidgets('Omnialldoc recognition menu offers document capture', (
    tester,
  ) async {
    await tester.pumpWidget(const OmnialldocApp(initialLanguage: 'ru'));
    await tester.tap(find.byTooltip('Распознавание'));
    await tester.pumpAndSettle();
    expect(find.text('Снять документ'), findsOneWidget);
    expect(find.text('Выбрать фото'), findsNothing);
    expect(find.text('Диктовка'), findsNothing);
    expect(find.text('Что создадим?'), findsNothing);
    await tester.tap(find.text('Снять документ'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Сканирование'), findsOneWidget);
    expect(find.text('Выбрать фото'), findsOneWidget);
    expect(find.text('Сохранить HTML'), findsNothing);
  });

  testWidgets('Home shows four editors and opens spreadsheet', (tester) async {
    await tester.pumpWidget(const OmnialldocApp(initialLanguage: 'ru'));
    expect(find.text('Omnialldoc'), findsOneWidget);
    expect(find.text('Таблица'), findsOneWidget);
    await tester.tap(find.text('Таблица'));
    await tester.pumpAndSettle();
    expect(find.text('Книга.xlsx'), findsOneWidget);
    expect(find.text('Rust недоступен'), findsOneWidget);
    expect(find.byTooltip('Меню файла'), findsOneWidget);
  });
}
