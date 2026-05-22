import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sezim_app/register.dart';

Widget _wrap() => const MaterialApp(home: RegisterPage());
Finder get _submitButton => find.widgetWithText(ElevatedButton, 'Тіркелу');

void main() {
  testWidgets('Показывает ошибки на пустой форме', (tester) async {
    await tester.pumpWidget(_wrap());

    await tester.tap(_submitButton);
    await tester.pumpAndSettle();

    expect(find.text('Аты-жөніңізді енгізіңіз'), findsOneWidget);
    expect(find.text('Электронды поштаны енгізіңіз'), findsOneWidget);
    expect(find.text('Кемінде 6 таңба болуы керек'), findsOneWidget);
  });

  testWidgets('Показывает ошибку неверного email', (tester) async {
    await tester.pumpWidget(_wrap());

    await tester.enterText(find.byType(TextFormField).at(0), 'Altynai');
    await tester.enterText(find.byType(TextFormField).at(1), 'invalid-email');
    await tester.enterText(find.byType(TextFormField).at(2), '123456');
    await tester.enterText(find.byType(TextFormField).at(3), '123456');

    await tester.tap(_submitButton);
    await tester.pumpAndSettle();

    expect(find.text('Электронды пошта қате'), findsOneWidget);
  });

  testWidgets('Показывает ошибку короткого пароля', (tester) async {
    await tester.pumpWidget(_wrap());

    await tester.enterText(find.byType(TextFormField).at(0), 'Altynai');
    await tester.enterText(find.byType(TextFormField).at(1), 'a@b.kz');
    await tester.enterText(find.byType(TextFormField).at(2), '123');
    await tester.enterText(find.byType(TextFormField).at(3), '123');

    await tester.tap(_submitButton);
    await tester.pumpAndSettle();

    expect(find.text('Кемінде 6 таңба болуы керек'), findsOneWidget);
  });

  testWidgets('Показывает ошибку несовпадения паролей', (tester) async {
    await tester.pumpWidget(_wrap());

    await tester.enterText(find.byType(TextFormField).at(0), 'Altynai');
    await tester.enterText(find.byType(TextFormField).at(1), 'a@b.kz');
    await tester.enterText(find.byType(TextFormField).at(2), '123456');
    await tester.enterText(find.byType(TextFormField).at(3), '000000');

    await tester.tap(_submitButton);
    await tester.pumpAndSettle();

    expect(find.text('Құпиясөздер сәйкес емес'), findsOneWidget);
  });
}
