import 'package:flutter/material.dart';
import 'sos.dart';
import 'lessons.dart';
import 'psychologi.dart';
import 'low.dart';
import 'chat.dart';
import 'profile.dart';
import 'theme_controller.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tabIndex = 0;
  void _openProfile() {
    try {
      Navigator.of(context, rootNavigator: true).pushNamed('/profile');
    } catch (_) {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const ProfileScreen()),
      );
    }
  }

  void _openLawTab() => setState(() => _tabIndex = 2);

  void _openAI() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const ChatScreen()),
    );
  }

  void _openPsychTab() => setState(() => _tabIndex = 3);

  void _openLessons() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const LessonsScreen()),
    );
  }

  void _notReady(BuildContext ctx, String name) {
    ScaffoldMessenger.of(ctx).showSnackBar(
      SnackBar(
        content: Text('$name: жақында қосылады'),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tabs = <Widget>[
      _HomeTab(
        onTapProfile: _openProfile,
        onTapLawTab: _openLawTab,
        onTapAI: _openAI,
        onTapPsychTab: _openPsychTab,
        onTapLessons: _openLessons,
      ),
      const LessonsTab(),
      const LowScreen(),
      const AppointmentScreen(),
    ];

    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Sezim',
          style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 0.3),
        ),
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
            tooltip: 'Жеке кабинет',
            onPressed: _openProfile,
            icon: const Icon(Icons.account_circle_outlined),
          ),
        ],
      ),
      body: tabs[_tabIndex],
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: cs.surface,
          border: Border(
            top: BorderSide(color: cs.outlineVariant.withOpacity(0.7)),
          ),
        ),
        child: BottomNavigationBar(
          backgroundColor: cs.surface,
          elevation: 0,
          selectedItemColor: cs.primary,
          unselectedItemColor: cs.onSurface.withOpacity(0.6),
          currentIndex: _tabIndex,
          onTap: (i) => setState(() => _tabIndex = i),
          type: BottomNavigationBarType.fixed,
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.home_outlined),
              label: 'Басты',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.menu_book_outlined),
              label: 'Сабақтар',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.gavel_outlined),
              label: 'Құқық',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.psychology_alt_outlined),
              label: 'Психолог',
            ),
          ],
        ),
      ),
    );
  }
}

class _HomeTab extends StatelessWidget {
  final VoidCallback onTapProfile;
  final VoidCallback onTapLawTab;
  final VoidCallback onTapAI;
  final VoidCallback onTapPsychTab;
  final VoidCallback onTapLessons;

  const _HomeTab({
    required this.onTapProfile,
    required this.onTapLawTab,
    required this.onTapAI,
    required this.onTapPsychTab,
    required this.onTapLessons,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          _HeaderCard(onTap: () => _showDailyMessage(context)),
          const SizedBox(height: 18),
          _SosButton(onPressed: () => launchEmergencyCall(context)),
          const SizedBox(height: 18),
          _FeatureCard(
            icon: Icons.ondemand_video_outlined,
            title: 'Өзін-өзі дамыту сабақтары',
            subtitle: 'Бейнесабақтар арқылы өзіңді дамытуға бағыт ал.',
            onTap: onTapLessons,
          ),
          const SizedBox(height: 12),
          _FeatureCard(
            icon: Icons.balance_outlined,
            title: 'Құқықтық көмек',
            subtitle:
                'Әйелдерді қорғайтын заңдарды біліп, оларды қалай қолдануға болатынын түсін.',
            onTap: onTapLawTab,
          ),
          const SizedBox(height: 12),
          _FeatureCard(
            icon: Icons.event_available_outlined,
            title: 'Психологқа жазылу',
            subtitle: 'Керек кезде қолдау алып, маманға жазыл.',
            onTap: onTapPsychTab,
          ),
          const SizedBox(height: 12),
          _FeatureCard(
            icon: Icons.smart_toy_outlined,
            title: 'AI көмекші',
            subtitle:
                'AI-бот жағдайды түсінуге көмектеседі, не істеу керегін айтады және маңызды құқықтарды түсіндіреді.',
            onTap: onTapAI,
          ),
          const SizedBox(height: 24),
          _ProfileHint(onTap: onTapProfile),
        ],
      ),
    );
  }

  void _showDailyMessage(BuildContext context) {
    final messages = <String>[
      'Сен жалғыз емессің. Бір қадам — үлкен өзгерістің бастауы.',
      'Қауіпсіздігің — бірінші орында. Өз шекараңды қорғау — қалыпты нәрсе.',
      'Көмек сұрау әлсіздік емес. Бұл — батылдық.',
      'Бүгін өзіңе қамқор бол: дем ал, тоқта, өзіңді тыңда.',
    ];

    final today = DateTime.now().day;
    final msg = messages[today % messages.length];

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Күннің хабарламасы'),
        content: Text(msg),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Жабу'),
          ),
        ],
      ),
    );
  }
}

class _HeaderCard extends StatelessWidget {
  final VoidCallback onTap;
  const _HeaderCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Material(
      color: cs.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [cs.primaryContainer, cs.primary.withOpacity(0.85)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.markunread_outlined,
                    color: cs.onPrimary, size: 26),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Күннің хабарламасын ашу',
                        style: TextStyle(
                            fontWeight: FontWeight.w800, color: cs.onSurface)),
                    const SizedBox(height: 6),
                    Text('Бүгінге қысқа қолдау және мотивация',
                        style: TextStyle(
                            color: cs.onSurface.withOpacity(0.7),
                            fontSize: 13)),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: cs.onSurface.withOpacity(0.45))
            ],
          ),
        ),
      ),
    );
  }
}

class _SosButton extends StatelessWidget {
  final VoidCallback onPressed;
  const _SosButton({required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      icon: const Icon(Icons.emergency_share_outlined, size: 30),
      label: const Text(
        'SOS',
        style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900),
      ),
      style: FilledButton.styleFrom(
        backgroundColor: const Color(0xFFD90429),
        foregroundColor: Colors.white,
        minimumSize: const Size(double.infinity, 74),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      onPressed: onPressed,
    );
  }
}

class _FeatureCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _FeatureCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Material(
      color: cs.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: cs.primaryContainer.withOpacity(0.55),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: cs.primary, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: cs.onSurface,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: cs.onSurface.withOpacity(0.7),
                        fontSize: 13,
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.chevron_right_rounded,
                color: cs.onSurface.withOpacity(0.35),
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileHint extends StatelessWidget {
  final VoidCallback onTap;
  const _ProfileHint({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Material(
      color: cs.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(Icons.person_outline, color: cs.onSurface.withOpacity(0.7)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Жеке кабинетке кіріп, аты-жөніңді, телефонды және қаланы жаңарт.',
                  style: TextStyle(color: cs.onSurface.withOpacity(0.7)),
                ),
              ),
              Icon(Icons.chevron_right_rounded,
                  color: cs.onSurface.withOpacity(0.35)),
            ],
          ),
        ),
      ),
    );
  }
}
