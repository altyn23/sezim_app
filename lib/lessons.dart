import 'dart:convert';

import 'package:chewie/chewie.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:video_player/video_player.dart';

import 'config.dart';
import 'ui/app_chrome.dart';

class LessonsTab extends StatefulWidget {
  final bool showBottomNav;

  const LessonsTab({super.key, this.showBottomNav = false});

  @override
  State<LessonsTab> createState() => _LessonsTabState();
}

class _Item {
  final String id;
  final String type;
  final String title;
  final String text;
  final String psychologistName;
  final String videoUrl;
  final DateTime? createdAt;

  _Item({
    required this.id,
    required this.type,
    required this.title,
    required this.text,
    required this.psychologistName,
    required this.videoUrl,
    required this.createdAt,
  });
}

class _LessonsTabState extends State<LessonsTab>
    with SingleTickerProviderStateMixin {
  late final TabController _tab;

  bool _loading = true;
  List<_Item> _tips = [];
  List<_Item> _dayMessages = [];
  List<_Item> _videos = [];

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 3, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res =
          await http.get(Uri.parse('${AppConfig.apiBaseUrl}/api/content'));
      if (res.statusCode != 200) {
        if (mounted) setState(() => _loading = false);
        return;
      }

      final body = jsonDecode(res.body) as Map<String, dynamic>;
      final raw = (body['items'] as List?) ?? [];

      final tips = <_Item>[];
      final day = <_Item>[];
      final vids = <_Item>[];

      for (final item in raw) {
        final m = item as Map<String, dynamic>;
        final row = _Item(
          id: (m['id'] ?? '').toString(),
          type: (m['type'] ?? '').toString(),
          title: (m['title'] ?? '').toString(),
          text: (m['text'] ?? '').toString(),
          psychologistName: (m['psychologistName'] ?? 'Психолог').toString(),
          videoUrl: (m['videoUrl'] ?? '').toString(),
          createdAt: m['createdAt'] == null
              ? null
              : DateTime.tryParse(m['createdAt'].toString()),
        );

        if (row.type == 'tip') tips.add(row);
        if (row.type == 'day_message') day.add(row);
        if (row.type == 'video') vids.add(row);
      }

      if (!mounted) return;
      setState(() {
        _tips = tips;
        _dayMessages = day;
        _videos = vids;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: cs.surface,
      appBar: widget.showBottomNav
          ? AppBar(
              title: Text('Психолог контенті', style: sezimTitleStyle(context)),
              centerTitle: true,
            )
          : null,
      body: Column(
        children: [
          const SizedBox(height: 8),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(14),
            ),
            child: TabBar(
              controller: _tab,
              tabs: const [
                Tab(text: 'Кеңес'),
                Tab(text: 'Күн сөзі'),
                Tab(text: 'Видео'),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _load,
                    child: TabBarView(
                      controller: _tab,
                      children: [
                        _TextContentList(items: _tips),
                        _TextContentList(items: _dayMessages),
                        _VideoContentList(items: _videos),
                      ],
                    ),
                  ),
          ),
        ],
      ),
      bottomNavigationBar:
          widget.showBottomNav ? const SezimBottomNav(currentIndex: 1) : null,
    );
  }
}

class _TextContentList extends StatelessWidget {
  final List<_Item> items;
  const _TextContentList({required this.items});

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return ListView(
        children: const [
          SizedBox(height: 120),
          Center(child: Text('Әзірге контент жоқ')),
        ],
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 20),
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, i) {
        final x = items[i];
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(x.title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 16)),
                const SizedBox(height: 8),
                Text(x.text),
                const SizedBox(height: 8),
                Text(
                  'Психолог: ${x.psychologistName}',
                  style: TextStyle(color: Colors.grey[700], fontSize: 12),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _VideoContentList extends StatelessWidget {
  final List<_Item> items;
  const _VideoContentList({required this.items});

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return ListView(
        children: const [
          SizedBox(height: 120),
          Center(child: Text('Әзірге видео жоқ')),
        ],
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 20),
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, i) {
        final x = items[i];
        return Card(
          child: ListTile(
            leading: const Icon(Icons.play_circle_fill),
            title: Text(x.title),
            subtitle: Text('Психолог: ${x.psychologistName}'),
            trailing: const Icon(Icons.chevron_right),
            onTap: x.videoUrl.isEmpty
                ? null
                : () {
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: Colors.transparent,
                      builder: (_) =>
                          _VideoSheet(title: x.title, url: x.videoUrl),
                    );
                  },
          ),
        );
      },
    );
  }
}

class _VideoSheet extends StatefulWidget {
  final String title;
  final String url;

  const _VideoSheet({required this.title, required this.url});

  @override
  State<_VideoSheet> createState() => _VideoSheetState();
}

class _VideoSheetState extends State<_VideoSheet> {
  VideoPlayerController? _video;
  ChewieController? _chewie;

  @override
  void initState() {
    super.initState();
    _video = VideoPlayerController.networkUrl(Uri.parse(widget.url));
    _video!.initialize().then((_) {
      _chewie = ChewieController(
        videoPlayerController: _video!,
        autoPlay: true,
        looping: false,
        allowFullScreen: true,
        allowMuting: true,
      );
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _chewie?.dispose();
    _video?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      height: MediaQuery.of(context).size.height * 0.88,
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
      ),
      child: Column(
        children: [
          AppBar(
            title: Text(widget.title),
            automaticallyImplyLeading: false,
            actions: [
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              )
            ],
          ),
          Expanded(
            child: _chewie == null || !(_video?.value.isInitialized ?? false)
                ? const Center(child: CircularProgressIndicator())
                : Chewie(controller: _chewie!),
          ),
        ],
      ),
    );
  }
}

class LessonsScreen extends StatelessWidget {
  const LessonsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const LessonsTab(showBottomNav: true);
  }
}
