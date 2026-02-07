import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:chewie/chewie.dart';

class LessonsTab extends StatelessWidget {
  const LessonsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final lessons = <_Lesson>[
      _Lesson.asset(
        id: 'l1',
        title: 'Өз-өзіңді бағалау: алғашқы қадам',
        duration: '08:12',
        assetPath: 'assets/videos/lesson1.mp4',
        thumbUrl: null,
        category: 'Өзін-өзі дамыту',
      ),
      _Lesson.network(
        id: 'l2',
        title: 'Стресті басқару: қысқа әдістер',
        duration: '12:45',
        url: 'https://your-cdn.example.com/videos/lesson2.mp4',
        thumbUrl: null,
        category: 'Эмоциялық тұрақтылық',
      ),
    ];

    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: cs.surface,
      appBar: AppBar(
        title: const Text('Сабақтар'),
        centerTitle: false,
      ),
      body: Stack(
        children: [
          // Calm + unusual accent: soft glow gradient
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0.8, -0.9),
                    radius: 1.2,
                    colors: [
                      cs.primary.withOpacity(0.22),
                      cs.surface.withOpacity(0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              const SizedBox(height: 6),
              _TopInfoCard(
                title: 'Өзін-өзі дамыту бағыттары',
                subtitle:
                    'Қысқа сабақтар арқылы өзіңе қамқор болуды, эмоцияны реттеуді және ішкі тірегіңді күшейтуді үйрен.',
              ),
              const SizedBox(height: 14),

              // Сабақтар тізімі
              for (final l in lessons) ...[
                _LessonCard(lesson: l),
                const SizedBox(height: 12),
              ],

              const SizedBox(height: 6),
              Text(
                'Жақында жаңа бейнесабақтар қосылады.',
                style: TextStyle(color: cs.onSurface.withOpacity(0.6)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Lesson {
  final String id;
  final String title;
  final String duration;
  final String category;
  final String? thumbUrl;
  final String? assetPath;
  final String? url;

  const _Lesson._({
    required this.id,
    required this.title,
    required this.duration,
    required this.category,
    this.thumbUrl,
    this.assetPath,
    this.url,
  });

  factory _Lesson.asset({
    required String id,
    required String title,
    required String duration,
    required String assetPath,
    required String category,
    String? thumbUrl,
  }) =>
      _Lesson._(
        id: id,
        title: title,
        duration: duration,
        assetPath: assetPath,
        category: category,
        thumbUrl: thumbUrl,
      );

  factory _Lesson.network({
    required String id,
    required String title,
    required String duration,
    required String url,
    required String category,
    String? thumbUrl,
  }) =>
      _Lesson._(
        id: id,
        title: title,
        duration: duration,
        url: url,
        category: category,
        thumbUrl: thumbUrl,
      );

  bool get isAsset => assetPath != null;
}

class _TopInfoCard extends StatelessWidget {
  final String title;
  final String subtitle;
  const _TopInfoCard({required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: cs.outlineVariant.withOpacity(0.55)),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  cs.primary.withOpacity(0.95),
                  cs.tertiary.withOpacity(0.85),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(Icons.menu_book_outlined, color: cs.onPrimary, size: 26),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: cs.onSurface,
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
        ],
      ),
    );
  }
}

class _LessonCard extends StatelessWidget {
  final _Lesson lesson;
  const _LessonCard({required this.lesson});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Material(
      color: cs.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => _openPlayer(context, lesson),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              _Thumb(url: lesson.thumbUrl),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Категория chip
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: cs.primaryContainer.withOpacity(0.55),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        lesson.category,
                        style: TextStyle(
                          color: cs.onPrimaryContainer,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      lesson.title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(
                          Icons.play_circle_outline,
                          size: 18,
                          color: cs.onSurface.withOpacity(0.65),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          lesson.duration,
                          style: TextStyle(
                            color: cs.onSurface.withOpacity(0.65),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.chevron_right_rounded,
                color: cs.onSurface.withOpacity(0.35),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openPlayer(BuildContext context, _Lesson l) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _VideoSheet(lesson: l),
    );
  }
}

class _Thumb extends StatelessWidget {
  final String? url;
  const _Thumb({this.url});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    const w = 120.0, h = 76.0;

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: w,
        height: h,
        decoration: BoxDecoration(
          color: cs.surfaceContainerHighest,
          border: Border.all(color: cs.outlineVariant.withOpacity(0.6)),
        ),
        alignment: Alignment.center,
        child: (url == null || url!.isEmpty)
            ? Icon(
                Icons.ondemand_video,
                color: cs.onSurface.withOpacity(0.35),
                size: 36,
              )
            : Image.network(url!, width: w, height: h, fit: BoxFit.cover),
      ),
    );
  }
}

class _VideoSheet extends StatefulWidget {
  final _Lesson lesson;
  const _VideoSheet({required this.lesson});

  @override
  State<_VideoSheet> createState() => _VideoSheetState();
}

class _VideoSheetState extends State<_VideoSheet> {
  VideoPlayerController? _video;
  ChewieController? _chewie;

  @override
  void initState() {
    super.initState();
    if (widget.lesson.isAsset) {
      _video = VideoPlayerController.asset(widget.lesson.assetPath!);
    } else {
      _video = VideoPlayerController.networkUrl(Uri.parse(widget.lesson.url!));
    }

    _video!.initialize().then((_) {
      _chewie = ChewieController(
        videoPlayerController: _video!,
        autoPlay: true,
        looping: false,
        allowFullScreen: true,
        allowMuting: true,
        allowPlaybackSpeedChanging: true,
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
    final media = MediaQuery.of(context);
    final height = media.size.height * 0.92;

    return Container(
      height: height,
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        border: Border.all(color: cs.outlineVariant.withOpacity(0.55)),
      ),
      child: Column(
        children: [
          AppBar(
            backgroundColor: cs.surface,
            foregroundColor: cs.onSurface,
            title: Text(widget.lesson.title),
            automaticallyImplyLeading: false,
            actions: [
              IconButton(
                tooltip: 'Жабу',
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.of(context).pop(),
              ),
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
    return const LessonsTab();
  }
}
