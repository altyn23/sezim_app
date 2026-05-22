import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'ui/app_chrome.dart';

class JitsiCallPage extends StatefulWidget {
  final String roomName;
  final String displayName;

  const JitsiCallPage({
    super.key,
    required this.roomName,
    required this.displayName,
  });

  @override
  State<JitsiCallPage> createState() => _JitsiCallPageState();
}

class _JitsiCallPageState extends State<JitsiCallPage> {
  bool _opening = false;

  Uri _meetingUri() {
    final room = widget.roomName.trim().isEmpty
        ? 'sezim-session'
        : widget.roomName.trim();
    return Uri.parse(
        'https://meet.jit.si/$room#userInfo.displayName="${Uri.encodeComponent(widget.displayName)}"');
  }

  Future<void> _openMeeting() async {
    if (_opening) return;
    setState(() => _opening = true);

    try {
      final uri = _meetingUri();
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Қоңырауды ашу мүмкін болмады')),
        );
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _openMeeting());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: sezimBackButton(context),
        title: Text('Видео кездесу', style: sezimTitleStyle(context)),
        centerTitle: true,
      ),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Jitsi сілтемесі сыртқы қолданбада ашылады'),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _opening ? null : _openMeeting,
              icon: const Icon(Icons.open_in_new),
              label: Text(_opening ? 'Ашылуда...' : 'Қоңырауды ашу'),
            ),
          ],
        ),
      ),
    );
  }
}
