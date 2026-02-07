import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sezim_app/register.dart';

Widget _wrap() => const MaterialApp(home: RegisterPage());

void main() {
  testWidgets(' "Введите имя" жоқ деп күтеміз', (tester) async {
    await tester.pumpWidget(_wrap());

    await tester.tap(find.text('Зарегистрироваться'));
    await tester.pumpAndSettle();

    expect(find.text('Введите имя'), findsNothing,
        reason: '"Введите имя" бар, бірақ біз жоқ деп тексердік');
  });

  testWidgets(' Әдейі қате — "Введите email" жоқ деп күтеміз', (tester) async {
    await tester.pumpWidget(_wrap());
    await tester.tap(find.text('Зарегистрироваться'));
    await tester.pumpAndSettle();

    expect(find.text('Введите email'), findsNothing,
        reason: ' "Введите email" бар, бірақ біз жоқ дедік');
  });

  testWidgets(' Әдейі қате — "Неверный email" шығады деп күтеміз',
      (tester) async {
    await tester.pumpWidget(_wrap());

    await tester.enterText(find.byType(TextFormField).at(0), 'Altynai');
    await tester.enterText(find.byType(TextFormField).at(1), 'a@b.com');
    await tester.enterText(find.byType(TextFormField).at(2), '123456');
    await tester.enterText(find.byType(TextFormField).at(3), '123456');

    await tester.tap(find.text('Зарегистрироваться'));
    await tester.pumpAndSettle();

    expect(find.text('Неверный email'), findsOneWidget,
        reason: ' email дұрыс, сондықтан "Неверный email" шықпайды');
  });

  testWidgets(' Әдейі қате — пароль 6+ болса да "Минимум 6 символов" күтеміз',
      (tester) async {
    await tester.pumpWidget(_wrap());

    await tester.enterText(find.byType(TextFormField).at(0), 'Altynai');
    await tester.enterText(find.byType(TextFormField).at(1), 'a@b.com');
    await tester.enterText(find.byType(TextFormField).at(2), '123456');
    await tester.enterText(find.byType(TextFormField).at(3), '123456');

    await tester.tap(find.text('Зарегистрироваться'));
    await tester.pumpAndSettle();

    expect(find.text('Минимум 6 символов'), findsOneWidget,
        reason: 'пароль 6 символ, сондықтан бұл ошибка шықпайды');
  });

  testWidgets(' пароли әртүрлі болса да "Пароли не совпадают" жоқ дейміз',
      (tester) async {
    await tester.pumpWidget(_wrap());

    await tester.enterText(find.byType(TextFormField).at(0), 'Altynai');
    await tester.enterText(find.byType(TextFormField).at(1), 'a@b.com');
    await tester.enterText(find.byType(TextFormField).at(2), '123456');
    await tester.enterText(find.byType(TextFormField).at(3), '000000');

    await tester.tap(find.text('Зарегистрироваться'));
    await tester.pumpAndSettle();

    expect(find.text('Пароли не совпадают'), findsNothing,
        reason: 'пароли әртүрлі, бірақ біз ошибка жоқ дедік');
  });
}
