import 'package:flutter/material.dart';
import 'home.dart'; // тут лежит HomeScreen
import 'login.dart';
import 'register.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Sezim',
      theme: ThemeData(
          useMaterial3: true, colorSchemeSeed: const Color(0xFF7C3AED)),
      initialRoute: '/login', // или '/register' — как тебе удобнее
      routes: {
        '/login': (_) => const LoginPage(),
        '/register': (_) => const RegisterPage(),
        '/home': (_) => const HomeScreen(), // <— было HomePage()
      },
    );
  }
}
