import 'package:flutter/material.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tabIndex = 0;

  @override
  Widget build(BuildContext context) {
    // Контент меняется по вкладкам нижнего бара
    final tabs = <Widget>[
      _HomeTab(
          onTapProfile: _openProfile,
          onTapLaws: _openLaws,
          onTapAI: _openAI,
          onTapPsych: _openPsych,
          onTapMedit: _openMedit),
      const _LessonsTab(),
      const _PsychTab(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sezim'),
        centerTitle: false,
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        actions: [
          IconButton(
            tooltip: 'Профиль',
            onPressed: _openProfile,
            icon: const Icon(Icons.account_circle_outlined),
          ),
        ],
      ),
      backgroundColor: const Color(0xFFF8F7FC),
      body: tabs[_tabIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _tabIndex,
        onTap: (i) => setState(() => _tabIndex = i),
        items: const [
          BottomNavigationBarItem(
              icon: Icon(Icons.home_outlined), label: 'Главная'),
          BottomNavigationBarItem(
              icon: Icon(Icons.menu_book_outlined), label: 'Уроки'),
          BottomNavigationBarItem(
              icon: Icon(Icons.psychology_alt_outlined), label: 'Психолог'),
        ],
      ),
    );
  }

  // Заглушки навигации — подставь свои экраны/роуты
  void _openProfile() {
    _notReady(context, 'Профиль');
    // Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ProfileScreen()));
  }

  void _openLaws() {
    _notReady(context, 'Законы');
  }

  void _openAI() {
    _notReady(context, 'ИИ-консультант');
  }

  void _openPsych() {
    _notReady(context, 'Психолог');
  }

  void _openMedit() {
    _notReady(context, 'Медитации');
  }

  void _notReady(BuildContext ctx, String name) {
    ScaffoldMessenger.of(ctx).showSnackBar(
      SnackBar(
          content: Text('$name: скоро подключим'),
          duration: const Duration(seconds: 1)),
    );
  }
}

/// --- Главная вкладка: SOS + плитки + лента новостей ---
class _HomeTab extends StatelessWidget {
  final VoidCallback onTapProfile;
  final VoidCallback onTapLaws;
  final VoidCallback onTapAI;
  final VoidCallback onTapPsych;
  final VoidCallback onTapMedit;

  const _HomeTab({
    required this.onTapProfile,
    required this.onTapLaws,
    required this.onTapAI,
    required this.onTapPsych,
    required this.onTapMedit,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        children: [
          // Приветствие
          Text(
            'Сәлем! Если нужна помощь — жми SOS.',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),

          // Большая SOS-кнопка
          _SosButton(
            onPressed: () {
              // здесь будет реальный вызов бэкенда/уведомления
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('SOS отправлен (демо)')),
              );
            },
          ),
          const SizedBox(height: 18),

          // Быстрые действия/разделы
          Text('Разделы',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              _FeatureTile(
                  title: 'Законы', icon: Icons.balance, onTap: onTapLaws),
              _FeatureTile(
                  title: 'ИИ-консультант',
                  icon: Icons.smart_toy_outlined,
                  onTap: onTapAI),
              _FeatureTile(
                  title: 'Психолог',
                  icon: Icons.psychology_alt_outlined,
                  onTap: onTapPsych),
              _FeatureTile(
                  title: 'Медитации',
                  icon: Icons.self_improvement,
                  onTap: onTapMedit),
            ],
          ),
          const SizedBox(height: 18),

          // Лента новостей/информации
          Text('Полезное сейчас',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          const _InfoCard(
            title: 'Новый урок по Flutter',
            text:
                'Когда использовать StatelessWidget и StatefulWidget. Простые примеры и паттерны, чтобы не путаться.',
            imageUrl: 'https://flutter.su/favicon.png',
          ),
          const SizedBox(height: 10),
          const _InfoCard(
            title: 'Психолог онлайн',
            text: 'Запишитесь на бесплатную консультацию к психологу.',
            imageUrl: 'https://via.placeholder.com/160', // поменяешь на свой
          ),
          const SizedBox(height: 10),
          _InfoCard(
            title: 'Ваш профиль',
            text: 'Откройте профиль, чтобы обновить имя, телефон и город.',
            onTap: onTapProfile,
          ),
        ],
      ),
    );
  }
}

/// SOS — выделенная кнопка
class _SosButton extends StatelessWidget {
  final VoidCallback onPressed;
  const _SosButton({required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return ElevatedButton.icon(
      icon: const Icon(Icons.emergency_share_outlined, size: 24),
      label: const Text('SOS',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFFEF4444), // red-500
        foregroundColor: Colors.white,
        minimumSize: const Size(double.infinity, 58),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        elevation: 2,
      ),
      onPressed: onPressed,
    );
  }
}

/// Плитка раздела (иконка + подпись)
class _FeatureTile extends StatelessWidget {
  final String title;
  final IconData icon;
  final VoidCallback onTap;
  const _FeatureTile(
      {required this.title, required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Ink(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.black12),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 28),
            const SizedBox(height: 10),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

/// Информационная карточка (анонс/новость)
class _InfoCard extends StatelessWidget {
  final String title;
  final String text;
  final String? imageUrl;
  final VoidCallback? onTap;

  const _InfoCard(
      {required this.title, required this.text, this.imageUrl, this.onTap});

  @override
  Widget build(BuildContext context) {
    final content = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (imageUrl != null && imageUrl!.isNotEmpty) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(imageUrl!,
                width: 96, height: 96, fit: BoxFit.cover),
          ),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text(text, textAlign: TextAlign.start),
            ],
          ),
        ),
        const SizedBox(width: 6),
        const Icon(Icons.chevron_right_rounded, color: Colors.black26),
      ],
    );

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.all(14), child: content),
      ),
    );
  }
}

/// --- Вкладка "Уроки" (заглушка) ---
class _LessonsTab extends StatelessWidget {
  const _LessonsTab();

  @override
  Widget build(BuildContext context) {
    return const _CenterInfo(
      icon: Icons.menu_book_outlined,
      title: 'Уроки',
      text: 'Здесь позже будет список уроков и материалов.',
    );
  }
}

/// --- Вкладка "Психолог" (заглушка) ---
class _PsychTab extends StatelessWidget {
  const _PsychTab();

  @override
  Widget build(BuildContext context) {
    return const _CenterInfo(
      icon: Icons.psychology_alt_outlined,
      title: 'Психолог',
      text: 'Онлайн-консультации: запишитесь на удобное время.',
    );
  }
}

class _CenterInfo extends StatelessWidget {
  final IconData icon;
  final String title;
  final String text;
  const _CenterInfo(
      {required this.icon, required this.title, required this.text});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: Colors.black38),
            const SizedBox(height: 12),
            Text(title,
                style:
                    const TextStyle(fontWeight: FontWeight.w800, fontSize: 20)),
            const SizedBox(height: 8),
            Text(text, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
