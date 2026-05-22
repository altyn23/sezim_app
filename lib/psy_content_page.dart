import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import 'config.dart';

class PsyContentPage extends StatefulWidget {
  const PsyContentPage({super.key});

  @override
  State<PsyContentPage> createState() => _PsyContentPageState();
}

class _ContentItem {
  final String id;
  final String type;
  final String title;
  final String text;
  final String videoUrl;
  final String psychologistName;
  final DateTime? createdAt;

  _ContentItem({
    required this.id,
    required this.type,
    required this.title,
    required this.text,
    required this.videoUrl,
    required this.psychologistName,
    required this.createdAt,
  });
}

class _PsyContentPageState extends State<PsyContentPage>
    with SingleTickerProviderStateMixin {
  final _storage = const FlutterSecureStorage();
  late final TabController _tab;

  bool _loading = true;
  bool _creating = false;
  List<_ContentItem> _tips = [];
  List<_ContentItem> _dayMessages = [];
  List<_ContentItem> _videos = [];

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 3, vsync: this);
    _loadAll();
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() => _loading = true);
    try {
      final res =
          await http.get(Uri.parse('${AppConfig.apiBaseUrl}/api/content'));
      if (res.statusCode != 200) {
        if (mounted) setState(() => _loading = false);
        return;
      }

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final items = (data['items'] as List?) ?? [];

      final tips = <_ContentItem>[];
      final day = <_ContentItem>[];
      final videos = <_ContentItem>[];

      for (final raw in items) {
        final m = raw as Map<String, dynamic>;
        final item = _ContentItem(
          id: (m['id'] ?? '').toString(),
          type: (m['type'] ?? '').toString(),
          title: (m['title'] ?? '').toString(),
          text: (m['text'] ?? '').toString(),
          videoUrl: (m['videoUrl'] ?? '').toString(),
          psychologistName: (m['psychologistName'] ?? 'Психолог').toString(),
          createdAt: m['createdAt'] == null
              ? null
              : DateTime.tryParse(m['createdAt'].toString()),
        );

        if (item.type == 'tip') tips.add(item);
        if (item.type == 'day_message') day.add(item);
        if (item.type == 'video') videos.add(item);
      }

      if (!mounted) return;
      setState(() {
        _tips = tips;
        _dayMessages = day;
        _videos = videos;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openAddDialog(
      {required String typeLabel, required String type}) async {
    final titleCtrl = TextEditingController();
    final textCtrl = TextEditingController();
    PlatformFile? selectedVideo;

    await showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setLocal) {
          return AlertDialog(
            title: Text('$typeLabel қосу'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: titleCtrl,
                    decoration: const InputDecoration(labelText: 'Тақырыбы'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: textCtrl,
                    decoration: InputDecoration(
                      labelText: type == 'video' ? 'Сипаттама' : 'Мәтін',
                    ),
                    minLines: 2,
                    maxLines: 5,
                  ),
                  if (type == 'video') ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await FilePicker.platform.pickFiles(
                          type: FileType.video,
                          withData: true,
                        );
                        if (picked == null || picked.files.isEmpty) return;
                        setLocal(() => selectedVideo = picked.files.first);
                      },
                      icon: const Icon(Icons.video_file),
                      label: Text(
                        selectedVideo == null
                            ? 'Видео файл таңдау'
                            : selectedVideo!.name,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: _creating ? null : () => Navigator.pop(context),
                child: const Text('Жабу'),
              ),
              ElevatedButton(
                onPressed: _creating
                    ? null
                    : () async {
                        final title = titleCtrl.text.trim();
                        final text = textCtrl.text.trim();
                        if (title.isEmpty || text.isEmpty) return;
                        if (type == 'video' && selectedVideo == null) return;

                        await _createContent(
                          type: type,
                          title: title,
                          text: text,
                          video: selectedVideo,
                        );

                        if (context.mounted) Navigator.pop(context);
                      },
                child: const Text('Сақтау'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _createContent({
    required String type,
    required String title,
    required String text,
    PlatformFile? video,
  }) async {
    final token = await _storage.read(key: 'auth_token');
    if (token == null || token.isEmpty) return;

    setState(() => _creating = true);
    try {
      String? videoBase64;
      String? videoName;
      String? mimeType;

      if (type == 'video' && video != null) {
        List<int>? bytes = video.bytes;
        if ((bytes == null || bytes.isEmpty) &&
            video.path != null &&
            video.path!.isNotEmpty) {
          bytes = await File(video.path!).readAsBytes();
        }
        if (bytes == null || bytes.isEmpty) {
          throw Exception('Video payload empty');
        }

        videoBase64 = base64Encode(bytes);
        videoName = video.name;
        mimeType =
            video.extension == null ? 'video/mp4' : 'video/${video.extension}';
      }

      final res = await http.post(
        Uri.parse('${AppConfig.apiBaseUrl}/api/content'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'type': type,
          'title': title,
          'text': text,
          if (videoBase64 != null) 'videoBase64': videoBase64,
          if (videoName != null) 'videoName': videoName,
          if (mimeType != null) 'mimeType': mimeType,
        }),
      );

      if (res.statusCode == 201) {
        await _loadAll();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Контент сәтті сақталды')),
          );
        }
      } else {
        String msg = 'Сақтау қатесі';
        try {
          final parsed = jsonDecode(res.body) as Map<String, dynamic>;
          msg = parsed['message']?.toString() ?? msg;
        } catch (_) {}

        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(msg)));
        }
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Серверге қосылу қатесі')),
        );
      }
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 110),
      child: Column(
        children: [
          Container(
            decoration: BoxDecoration(
              color: cs.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: cs.outlineVariant),
            ),
            child: TabBar(
              controller: _tab,
              labelColor: cs.primary,
              unselectedLabelColor: cs.onSurface.withValues(alpha: 0.64),
              indicatorColor: cs.primary,
              tabs: const [
                Tab(text: 'Кеңес'),
                Tab(text: 'Күн сөзі'),
                Tab(text: 'Видео'),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : TabBarView(
                    controller: _tab,
                    children: [
                      _ListSection(
                        items: _tips,
                        onAdd: () =>
                            _openAddDialog(typeLabel: 'Кеңес', type: 'tip'),
                      ),
                      _ListSection(
                        items: _dayMessages,
                        onAdd: () => _openAddDialog(
                            typeLabel: 'Күн сөзі', type: 'day_message'),
                      ),
                      _ListSection(
                        items: _videos,
                        onAdd: () =>
                            _openAddDialog(typeLabel: 'Видео', type: 'video'),
                        isVideo: true,
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _ListSection extends StatelessWidget {
  final List<_ContentItem> items;
  final VoidCallback onAdd;
  final bool isVideo;

  const _ListSection({
    required this.items,
    required this.onAdd,
    this.isVideo = false,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: onAdd,
                icon: const Icon(Icons.add),
                label: const Text('Жаңа жазба'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Expanded(
          child: items.isEmpty
              ? const Center(child: Text('Әзірге контент жоқ'))
              : ListView.separated(
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, i) {
                    final p = items[i];
                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerLowest,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: cs.outlineVariant),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.title,
                            style: const TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 14),
                          ),
                          const SizedBox(height: 6),
                          Text(p.text, style: TextStyle(color: cs.onSurface)),
                          const SizedBox(height: 8),
                          Text(
                            'Психолог: ${p.psychologistName}',
                            style: TextStyle(
                              fontSize: 12,
                              color: cs.onSurface.withValues(alpha: 0.64),
                            ),
                          ),
                          if (isVideo) ...[
                            const SizedBox(height: 8),
                            Text(
                              p.videoUrl.isEmpty ? 'Видео жоқ' : p.videoUrl,
                              style: TextStyle(
                                fontSize: 12,
                                color: cs.primary,
                              ),
                            ),
                          ],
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
