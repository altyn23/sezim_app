import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import 'config.dart';

class SessionChatPage extends StatefulWidget {
  final String appointmentId;
  final String title;

  const SessionChatPage({
    super.key,
    required this.appointmentId,
    required this.title,
  });

  @override
  State<SessionChatPage> createState() => _SessionChatPageState();
}

class _SessionChatPageState extends State<SessionChatPage> {
  final _storage = const FlutterSecureStorage();
  final _controller = TextEditingController();

  List<dynamic> _messages = [];
  String? _jitsiLink;
  String _role = 'client';

  bool _loading = true;
  bool _sending = false;

  Timer? _timer;

  Future<String> _token() async => (await _storage.read(key: 'auth_token')) ?? '';
  Future<String> _readRole() async => (await _storage.read(key: 'role')) ?? 'client';

  Future<void> _fetch() async {
    final tok = await _token();
    if (tok.isEmpty) return;

    final res = await http.get(
      Uri.parse('${AppConfig.apiBaseUrl}/api/session-chat/${widget.appointmentId}'),
      headers: {'Authorization': 'Bearer $tok'},
    );

    if (res.statusCode == 200) {
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (!mounted) return;

      setState(() {
        _messages = (data['messages'] as List?) ?? [];
        _jitsiLink = data['jitsiLink'] as String?;
        _loading = false;
      });
    } else {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;

    setState(() {
      _sending = true;
      _controller.clear();
    });

    final tok = await _token();
    final res = await http.post(
      Uri.parse('${AppConfig.apiBaseUrl}/api/session-chat/${widget.appointmentId}'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $tok',
      },
      body: jsonEncode({'text': text}),
    );

    if (!mounted) return;
    setState(() => _sending = false);

    if (res.statusCode == 201 || res.statusCode == 200) {
      await _fetch();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Жіберу қатесі: ${res.statusCode}')),
      );
    }
  }

  Future<void> _createJitsi() async {
    final tok = await _token();
    final res = await http.post(
      Uri.parse('${AppConfig.apiBaseUrl}/api/session-chat/${widget.appointmentId}/jitsi'),
      headers: {'Authorization': 'Bearer $tok'},
    );

    if (res.statusCode == 200) {
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final link = data['jitsiLink'] as String?;
      if (link != null && link.isNotEmpty) {
        if (!mounted) return;
        setState(() => _jitsiLink = link);
        await _fetch();
      }
    } else {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Jitsi құру қатесі: ${res.statusCode}')),
      );
    }
  }

  Future<void> _openJitsi() async {
    final link = _jitsiLink;
    if (link == null || link.isEmpty) return;

    final uri = Uri.parse(link);
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Сілтемені ашу мүмкін болмады')),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    _readRole().then((r) {
      _role = r;
      _fetch();
    });

    _timer = Timer.periodic(const Duration(seconds: 2), (_) => _fetch());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isPsy = _role == 'psychologist' || _role == 'admin';

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          if (isPsy)
            IconButton(
              icon: const Icon(Icons.video_call),
              tooltip: 'Jitsi құру',
              onPressed: _createJitsi,
            ),
          if (_jitsiLink != null && _jitsiLink!.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.open_in_new),
              tooltip: 'Қоңырауға кіру',
              onPressed: _openJitsi,
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                if (_jitsiLink != null && _jitsiLink!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: Colors.black.withOpacity(0.05),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.link),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _jitsiLink!,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          TextButton(
                            onPressed: _openJitsi,
                            child: const Text('Кіру'),
                          ),
                        ],
                      ),
                    ),
                  ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: _messages.length,
                    itemBuilder: (_, i) {
                      final m = _messages[i] as Map<String, dynamic>;
                      final text = (m['text'] ?? '').toString();
                      final senderRole = (m['senderRole'] ?? '').toString();

                      final mine = senderRole == _role;

                      return Align(
                        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: mine ? const Color(0xFF6C56D9) : Colors.white,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            text,
                            style: TextStyle(color: mine ? Colors.white : Colors.black87),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const Divider(height: 1),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _controller,
                            decoration: const InputDecoration(
                              hintText: 'Хабарлама жазыңыз...',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          onPressed: _sending ? null : _send,
                          icon: _sending
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.send),
                        )
                      ],
                    ),
                  ),
                )
              ],
            ),
    );
  }
}