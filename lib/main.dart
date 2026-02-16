import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'home.dart';
import 'login.dart';
import 'register.dart';
import 'profile.dart';
import 'psychologist_home.dart';
import 'app_theme.dart';
import 'theme_controller.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('kk', null);
  await ThemeController.instance.load();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  static const _storage = FlutterSecureStorage();

  Future<Widget> _getStartPage() async {
    final token = await _storage.read(key: 'auth_token');
    final role = await _storage.read(key: 'role');

    if (token == null || token.isEmpty) {
      return const LoginPage();
    }

    if (role == 'psychologist') {
      return const PsychologistHome();
    }

    return const HomeScreen();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: _getStartPage(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const MaterialApp(
            home: Scaffold(
              body: Center(child: CircularProgressIndicator()),
            ),
          );
        }

        return ValueListenableBuilder<ThemeMode>(
          valueListenable: ThemeController.instance.mode,
          builder: (_, mode, __) {
            return MaterialApp(
              debugShowCheckedModeBanner: false,
              title: 'Sezim',
              supportedLocales: const [
                Locale('kk'),
              ],
              locale: const Locale('kk'),
              localizationsDelegates: const [
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              theme: AppTheme.light,
              darkTheme: AppTheme.dark,
              themeMode: mode,
              home: snapshot.data as Widget,
              routes: {
                '/login': (_) => const LoginPage(),
                '/register': (_) => const RegisterPage(),
                '/home': (_) => const HomeScreen(),
                '/profile': (_) => const ProfileScreen(),
                '/psy_home': (_) => const PsychologistHome(),
              },
            );
          },
        );
      },
    );
  }
}
