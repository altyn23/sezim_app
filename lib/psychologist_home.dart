import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'login.dart';
import 'psy_appointments.dart';
import 'psy_calendar_page.dart';
import 'psy_content_page.dart';
import 'psy_profile_page.dart';
import 'theme_controller.dart';

class PsychologistHome extends StatefulWidget {
  const PsychologistHome({super.key});

  @override
  State<PsychologistHome> createState() => _PsychologistHomeState();
}

class _PsychologistHomeState extends State<PsychologistHome> {
  final _storage = const FlutterSecureStorage();
  int _index = 0;

  Future<void> _logout() async {
    await _storage.delete(key: 'auth_token');
    await _storage.delete(key: 'role');

    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginPage()),
      (route) => false,
    );
  }

  final _pages = const [
    PsyProfilePage(),
    PsyCalendarPage(),
    PsyAppointmentsPage(),
    PsyContentPage(),
  ];

  String _titleByIndex(int i) {
    switch (i) {
      case 0:
        return "Профиль";
      case 1:
        return "Күнтізбе";
      case 2:
        return "Жазбалар";
      case 3:
        return "Контент";
      default:
        return "Психолог кабинеті";
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      appBar: AppBar(
        title: Text(_titleByIndex(_index)),
        centerTitle: true,
        actions: [
          ValueListenableBuilder<ThemeMode>(
            valueListenable: ThemeController.instance.mode,
            builder: (_, mode, __) {
              final isDark = mode == ThemeMode.dark;
              return IconButton(
                tooltip: isDark ? 'Light theme' : 'Dark theme',
                onPressed: () => ThemeController.instance.toggleLightDark(),
                icon: Icon(isDark
                    ? Icons.light_mode_outlined
                    : Icons.dark_mode_outlined),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: _logout,
            tooltip: "Шығу",
          ),
        ],
      ),
      body: SafeArea(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: _pages[_index],
        ),
      ),
      bottomNavigationBar: _PrettyBottomNav(
        currentIndex: _index,
        onTap: (i) => setState(() => _index = i),
      ),
    );
  }
}

class _PrettyBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const _PrettyBottomNav({
    required this.currentIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Container(
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 14),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            blurRadius: 18,
            offset: const Offset(0, 10),
            color: cs.shadow.withValues(alpha: 0.12),
          ),
        ],
      ),
      child: BottomNavigationBar(
        currentIndex: currentIndex,
        onTap: onTap,
        elevation: 0,
        backgroundColor: Colors.transparent,
        type: BottomNavigationBarType.fixed,
        selectedItemColor: cs.primary,
        unselectedItemColor: cs.onSurface.withValues(alpha: 0.55),
        selectedFontSize: 12,
        unselectedFontSize: 12,
        items: const [
          BottomNavigationBarItem(
              icon: Icon(Icons.verified_user), label: "Профиль"),
          BottomNavigationBarItem(
              icon: Icon(Icons.calendar_month), label: "Күнтізбе"),
          BottomNavigationBarItem(
              icon: Icon(Icons.event_available), label: "Жазбалар"),
          BottomNavigationBarItem(
              icon: Icon(Icons.edit_note), label: "Контент"),
        ],
      ),
    );
  }
}
