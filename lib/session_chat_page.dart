import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:socket_io_client/socket_io_client.dart' as io;
import 'package:url_launcher/url_launcher.dart';

import 'config.dart';
import 'ui/app_chrome.dart';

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
  String _userId = '';

  bool _loading = true;
  bool _sending = false;
  bool _socketConnected = false;

  io.Socket? _socket;
  Timer? _fallbackTimer;

  Future<String> _token() async =>
      (await _storage.read(key: 'auth_token')) ?? '';

  Future<void> _loadIdentity() async {
    final tok = await _token();
    if (tok.isEmpty) return;

    final res = await http.get(
      Uri.parse('${AppConfig.apiBaseUrl}/api/user/me'),
      headers: {'Authorization': 'Bearer $tok'},
    );
    if (res.statusCode != 200) return;

    final data = jsonDecode(res.body) as Map<String, dynamic>;
    _role = (data['role'] ?? 'client').toString();
    _userId = (data['id'] ?? '').toString();
  }

  Future<void> _fetch() async {
    final tok = await _token();
    if (tok.isEmpty) {
      if (mounted) setState(() => _loading = false);
      return;
    }

    final res = await http.get(
      Uri.parse(
          '${AppConfig.apiBaseUrl}/api/session-chat/${widget.appointmentId}'),
      headers: {'Authorization': 'Bearer $tok'},
    );

    if (!mounted) return;

    if (res.statusCode == 200) {
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      setState(() {
        _messages = (data['messages'] as List?) ?? [];
        _jitsiLink = data['jitsiLink'] as String?;
        _loading = false;
      });
    } else {
      setState(() => _loading = false);
    }
  }

  void _appendIncomingMessage(dynamic rawMsg) {
    if (!mounted) return;
    final message = rawMsg is Map<String, dynamic>
        ? rawMsg
        : (rawMsg is Map ? rawMsg.cast<String, dynamic>() : null);
    if (message == null) return;

    final incomingId = (message['_id'] ?? '').toString();
    final exists = _messages.any((m) {
      if (m is! Map) return false;
      final mid = (m['_id'] ?? '').toString();
      return mid.isNotEmpty && mid == incomingId;
    });

    if (exists) return;

    setState(() {
      _messages = [..._messages, message];
    });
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
      Uri.parse(
          '${AppConfig.apiBaseUrl}/api/session-chat/${widget.appointmentId}'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $tok',
      },
      body: jsonEncode({'text': text}),
    );

    if (!mounted) return;

    setState(() => _sending = false);

    if (res.statusCode == 201 || res.statusCode == 200) {
      if (!_socketConnected) {
        await _fetch();
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Жіберу қатесі: ${res.statusCode}')),
      );
    }
  }

  Future<void> _createJitsi() async {
    final tok = await _token();
    final res = await http.post(
      Uri.parse(
          '${AppConfig.apiBaseUrl}/api/session-chat/${widget.appointmentId}/jitsi'),
      headers: {'Authorization': 'Bearer $tok'},
    );

    if (res.statusCode == 200) {
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final link = data['jitsiLink'] as String?;
      if (link != null && link.isNotEmpty && mounted) {
        setState(() => _jitsiLink = link);
        if (!_socketConnected) {
          await _fetch();
        }
      }
    } else if (mounted) {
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

  void _initSocket(String token) {
    final socket = io.io(
      AppConfig.apiBaseUrl,
      io.OptionBuilder()
          .setTransports(['websocket', 'polling'])
          .enableReconnection()
          .setReconnectionAttempts(20)
          .setReconnectionDelay(1000)
          .setAuth({'token': token})
          .disableAutoConnect()
          .build(),
    );

    socket.onConnect((_) {
      if (!mounted) return;
      setState(() => _socketConnected = true);
      socket.emit('join', {'room': 'appointment:${widget.appointmentId}'});
    });

    socket.onDisconnect((_) {
      if (!mounted) return;
      setState(() => _socketConnected = false);
    });

    socket.on('chat:message', (payload) {
      final data = payload is Map<String, dynamic>
          ? payload
          : (payload is Map ? payload.cast<String, dynamic>() : null);
      if (data == null) return;
      if ((data['appointmentId'] ?? '').toString() != widget.appointmentId) {
        return;
      }
      _appendIncomingMessage(data['message']);
    });

    socket.on('chat:jitsi', (payload) {
      final data = payload is Map<String, dynamic>
          ? payload
          : (payload is Map ? payload.cast<String, dynamic>() : null);
      if (data == null) return;
      if ((data['appointmentId'] ?? '').toString() != widget.appointmentId) {
        return;
      }

      if (!mounted) return;
      setState(() {
        _jitsiLink = (data['jitsiLink'] ?? '').toString();
      });

      _fetch();
    });

    socket.connect();
    _socket = socket;
  }

  Future<void> _bootstrap() async {
    final token = await _token();
    await _loadIdentity();
    await _fetch();

    if (token.isNotEmpty) {
      _initSocket(token);
    }

    _fallbackTimer = Timer.periodic(const Duration(seconds: 8), (_) {
      if (!_socketConnected) {
        _fetch();
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  @override
  void dispose() {
    _fallbackTimer?.cancel();
    _socket?.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isPsy = _role == 'psychologist' || _role == 'admin';
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        leading: sezimBackButton(context),
        title: Text(widget.title, style: sezimTitleStyle(context)),
        centerTitle: true,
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
                        color: cs.surfaceContainerHighest,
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
                      final senderId = (m['senderId'] ?? '').toString();
                      final senderRole = (m['senderRole'] ?? '').toString();
                      final mine = senderId.isNotEmpty
                          ? senderId == _userId
                          : senderRole == _role;

                      return Align(
                        alignment:
                            mine ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color:
                                mine ? cs.primary : cs.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            text,
                            style: TextStyle(
                                color: mine ? cs.onPrimary : cs.onSurface),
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
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.send),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
