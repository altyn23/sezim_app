import 'package:flutter/material.dart';

import '../home.dart';

class SezimBottomNav extends StatelessWidget {
  final int currentIndex;

  const SezimBottomNav({
    super.key,
    required this.currentIndex,
  });

  void _go(BuildContext context, int index) {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => HomeScreen(initialTab: index)),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: cs.surface,
        border: Border(
          top: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.7)),
        ),
      ),
      child: SafeArea(
        top: false,
        child: BottomNavigationBar(
          backgroundColor: cs.surface,
          elevation: 0,
          selectedItemColor: cs.primary,
          unselectedItemColor: cs.onSurface.withValues(alpha: 0.6),
          selectedLabelStyle: const TextStyle(fontWeight: FontWeight.w900),
          unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w800),
          currentIndex: currentIndex.clamp(0, 3),
          onTap: (index) {
            if (index == currentIndex) return;
            _go(context, index);
          },
          type: BottomNavigationBarType.fixed,
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.home_outlined),
              activeIcon: Icon(Icons.home),
              label: 'Басты',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.menu_book_outlined),
              activeIcon: Icon(Icons.menu_book),
              label: 'Сабақтар',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.gavel_outlined),
              activeIcon: Icon(Icons.gavel),
              label: 'Құқық',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.psychology_alt_outlined),
              activeIcon: Icon(Icons.psychology_alt),
              label: 'Психолог',
            ),
          ],
        ),
      ),
    );
  }
}

TextStyle sezimTitleStyle(BuildContext context, {double size = 20}) {
  return TextStyle(
    color: Theme.of(context).colorScheme.onSurface,
    fontWeight: FontWeight.w900,
    fontSize: size,
    letterSpacing: 0,
  );
}

Widget sezimBackButton(BuildContext context, {VoidCallback? onPressed}) {
  return IconButton(
    tooltip: 'Артқа',
    icon: const Icon(Icons.arrow_back_ios_new),
    onPressed: onPressed ??
        () {
          final navigator = Navigator.of(context);
          if (navigator.canPop()) {
            navigator.pop();
          }
        },
  );
}
