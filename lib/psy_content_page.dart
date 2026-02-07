import 'package:flutter/material.dart';

class PsyContentPage extends StatefulWidget {
  const PsyContentPage({super.key});

  @override
  State<PsyContentPage> createState() => _PsyContentPageState();
}

class _PsyContentPageState extends State<PsyContentPage> with SingleTickerProviderStateMixin {
  late final TabController _tab;

  final List<_Post> tips = [
    _Post(title: "Стресті азайту", text: "Бүгін 5 минут тыныс алу жаттығуын жасаңыз."),
  ];

  final List<_Post> dayMessages = [
    _Post(title: "Послание дня", text: "Сіз жалғыз емессіз. Көмек сұрау — күш."),
  ];

  final List<_Post> videos = [
    _Post(title: "Тыныс алу техникасы", text: "Видео (кейін URL/файл қосамыз)"),
  ];

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 110),
      child: Column(
        children: [
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE4E7EC)),
            ),
            child: TabBar(
              controller: _tab,
              labelColor: const Color(0xFF2F6BFF),
              unselectedLabelColor: const Color(0xFF667085),
              indicatorColor: const Color(0xFF2F6BFF),
              tabs: const [
                Tab(text: "Кеңес"),
                Tab(text: "Күн сөзі"),
                Tab(text: "Видео"),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: TabBarView(
              controller: _tab,
              children: [
                _ListSection(
                  items: tips,
                  onAdd: () => _openAddDialog(type: "Кеңес"),
                ),
                _ListSection(
                  items: dayMessages,
                  onAdd: () => _openAddDialog(type: "Күн сөзі"),
                ),
                _ListSection(
                  items: videos,
                  onAdd: () => _openAddDialog(type: "Видео"),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openAddDialog({required String type}) async {
    String title = "";
    String text = "";

    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text("$type қосу"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              decoration: const InputDecoration(labelText: "Тақырыбы"),
              onChanged: (v) => title = v,
            ),
            TextField(
              decoration: const InputDecoration(labelText: "Мәтін"),
              minLines: 2,
              maxLines: 5,
              onChanged: (v) => text = v,
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Жабу")),
          ElevatedButton(
            onPressed: () {
              if (title.trim().isEmpty || text.trim().isEmpty) return;
              setState(() {
                final p = _Post(title: title.trim(), text: text.trim());
                if (type == "Кеңес") tips.insert(0, p);
                if (type == "Күн сөзі") dayMessages.insert(0, p);
                if (type == "Видео") videos.insert(0, p);
              });
              Navigator.pop(context);
            },
            child: const Text("Сақтау"),
          ),
        ],
      ),
    );
  }
}

class _ListSection extends StatelessWidget {
  final List<_Post> items;
  final VoidCallback onAdd;

  const _ListSection({required this.items, required this.onAdd});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(children: [
          Expanded(
            child: ElevatedButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add),
              label: const Text("Жаңа жазба"),
            ),
          ),
        ]),
        const SizedBox(height: 12),
        Expanded(
          child: items.isEmpty
              ? const Center(child: Text("Әзірге контент жоқ"))
              : ListView.separated(
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, i) {
                    final p = items[i];
                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFE4E7EC)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(p.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                          const SizedBox(height: 6),
                          Text(p.text, style: const TextStyle(color: Color(0xFF344054))),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _Post {
  final String title;
  final String text;

  _Post({required this.title, required this.text});
}
