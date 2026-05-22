import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:url_launcher/url_launcher.dart';

import 'config.dart';
import 'session_chat_page.dart';
import 'ui/app_chrome.dart';

class ChatScreen extends StatelessWidget {
  const ChatScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        leading: sezimBackButton(context),
        title: Text('Чаттар', style: sezimTitleStyle(context)),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          _ChatTile(
            title: 'Sezim AI',
            subtitle: 'AI көмекшімен сөйлесу',
            icon: Icons.smart_toy_outlined,
            color: cs.primary,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const _AiChatPage()),
            ),
          ),
          const SizedBox(height: 10),
          _ChatTile(
            title: 'Психологпен чат',
            subtitle: 'Клиент ↔ психолог сессиялары',
            icon: Icons.psychology_alt_outlined,
            color: cs.tertiary,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const _PsySessionsPage()),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChatTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _ChatTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: cs.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.6)),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 16)),
                  const SizedBox(height: 4),
                  Text(subtitle,
                      style: TextStyle(
                          color: cs.onSurface.withValues(alpha: 0.7))),
                ],
              ),
            ),
            const Icon(Icons.chevron_right),
          ],
        ),
      ),
    );
  }
}

class _AiChatMessage {
  final String text;
  final bool isUser;

  _AiChatMessage({required this.text, required this.isUser});
}

class _AiChatPage extends StatefulWidget {
  const _AiChatPage();

  @override
  State<_AiChatPage> createState() => _AiChatPageState();
}

class _AiChatPageState extends State<_AiChatPage> {
  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  final TextEditingController _controller = TextEditingController();
  final List<_AiChatMessage> _messages = [];
  bool _loadingHistory = true;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  _AiChatMessage _welcomeMessage() {
    return _AiChatMessage(
      isUser: false,
      text: 'Сәлем! Мен Sezim AI көмекшісімін 💜\n'
          'Мұнда сен өз жағдайың туралы айтып, қолдау мен бағыт сұрай аласың.\n'
          'Мен дәрігер мен адвокаттың орнын баспаймын, бірақ ақпаратпен және идеяммен көмектесемін.',
    );
  }

  Future<void> _loadHistory() async {
    try {
      final token = await _storage.read(key: 'auth_token');
      if (token == null || token.isEmpty) {
        if (!mounted) return;
        setState(() {
          _messages
            ..clear()
            ..add(_welcomeMessage());
          _loadingHistory = false;
        });
        return;
      }

      final response = await http.get(
        Uri.parse('${AppConfig.apiBaseUrl}/api/ai/chat'),
        headers: {'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 12));

      if (!mounted) return;
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final raw = data is Map && data['items'] is List
            ? data['items'] as List
            : <dynamic>[];
        final loaded = <_AiChatMessage>[];
        for (final item in raw) {
          if (item is! Map) continue;
          final text = (item['text'] ?? '').toString().trim();
          if (text.isEmpty) continue;
          loaded.add(_AiChatMessage(
            text: text,
            isUser: (item['role'] ?? '').toString() == 'user',
          ));
        }
        setState(() {
          _messages
            ..clear()
            ..addAll(loaded.isEmpty ? [_welcomeMessage()] : loaded);
          _loadingHistory = false;
        });
      } else {
        setState(() {
          _messages
            ..clear()
            ..add(_welcomeMessage());
          _loadingHistory = false;
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _messages
          ..clear()
          ..add(_welcomeMessage());
        _loadingHistory = false;
      });
    }
  }

  Future<void> _sendMessage() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;

    setState(() {
      _controller.clear();
      _messages.add(_AiChatMessage(text: text, isUser: true));
      _sending = true;
    });

    try {
      final token = await _storage.read(key: 'auth_token');
      if (token == null || token.isEmpty) {
        setState(() {
          _messages.add(
            _AiChatMessage(
              text: 'Алдымен аккаунтқа кіріңіз.',
              isUser: false,
            ),
          );
          _sending = false;
        });
        return;
      }

      final uri = Uri.parse('${AppConfig.apiBaseUrl}/api/ai/chat');

      final response = await http.post(
        uri,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({'message': text}),
      );

      final data = response.body.isNotEmpty
          ? jsonDecode(response.body) as Map<String, dynamic>
          : <String, dynamic>{};

      if (response.statusCode == 200 || data['reply'] is String) {
        final reply = (data['reply'] ??
            data['answer'] ??
            data['message'] ??
            'Кешір, қазір жауап бере алмадым...') as String;

        setState(() {
          _messages.add(_AiChatMessage(text: reply, isUser: false));
        });
      } else {
        setState(() {
          _messages.add(
            _AiChatMessage(
              text:
                  'Сервермен байланыс кезінде қате болды.\nКейінірек қайталап көрші.',
              isUser: false,
            ),
          );
        });
      }
    } catch (_) {
      setState(() {
        _messages.add(
          _AiChatMessage(
            text:
                'Қазір жауап бере алмай тұрмын.\nИнтернетті немесе серверді тексеріп көрші.',
            isUser: false,
          ),
        );
      });
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Scaffold(
      backgroundColor: cs.surface,
      appBar: AppBar(
        leading: sezimBackButton(context),
        title: Text('Sezim AI', style: sezimTitleStyle(context)),
        centerTitle: true,
        backgroundColor: cs.surface,
        foregroundColor: cs.onSurface,
        elevation: 0,
      ),
      body: Column(
        children: [
          Expanded(
            child: _loadingHistory
                ? const Center(child: CircularProgressIndicator())
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                    reverse: true,
                    itemCount: _messages.length,
                    itemBuilder: (context, index) {
                      final msg = _messages[_messages.length - 1 - index];
                      return _AiChatBubble(message: msg);
                    },
                  ),
          ),
          const Divider(height: 1),
          SafeArea(
            top: false,
            child: Container(
              color: cs.surfaceContainerLowest,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      minLines: 1,
                      maxLines: 5,
                      decoration: const InputDecoration(
                        hintText: 'Жазыңыз...',
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _sending ? null : _sendMessage,
                    icon: _sending
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(Icons.send, color: cs.primary, size: 22),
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

class _AiChatBubble extends StatelessWidget {
  final _AiChatMessage message;
  const _AiChatBubble({required this.message});

  @override
  Widget build(BuildContext context) {
    final isUser = message.isUser;
    final align = isUser ? Alignment.centerRight : Alignment.centerLeft;
    final cs = Theme.of(context).colorScheme;
    final bgColor = isUser ? cs.primary : cs.surfaceContainerLowest;
    final textColor = isUser ? cs.onPrimary : cs.onSurface;

    return Align(
      alignment: align,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
        constraints:
            BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(14),
            topRight: const Radius.circular(14),
            bottomLeft:
                isUser ? const Radius.circular(14) : const Radius.circular(4),
            bottomRight:
                isUser ? const Radius.circular(4) : const Radius.circular(14),
          ),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 6,
                offset: const Offset(0, 3))
          ],
        ),
        child: Text(message.text,
            style: TextStyle(color: textColor, fontSize: 14, height: 1.3)),
      ),
    );
  }
}

class _PsySessionsPage extends StatefulWidget {
  const _PsySessionsPage();

  @override
  State<_PsySessionsPage> createState() => _PsySessionsPageState();
}

class _PsySessionsPageState extends State<_PsySessionsPage> {
  final _storage = const FlutterSecureStorage();
  bool loading = true;
  String? error;
  List<dynamic> items = [];
  String _role = 'client';

  Future<String?> _token() => _storage.read(key: 'auth_token');

  Future<void> _loadMe() async {
    final token = await _token();
    if (token == null || token.isEmpty) return;

    final res = await http.get(
      Uri.parse('${AppConfig.apiBaseUrl}/api/user/me'),
      headers: {'Authorization': 'Bearer $token'},
    );
    if (res.statusCode != 200) return;

    final data = jsonDecode(res.body);
    if (data is Map) {
      _role = (data['role'] ?? 'client').toString();
    }
  }

  String _niceDate(String raw) {
    final dt = DateTime.tryParse(raw);
    if (dt == null) return raw.replaceAll('T', ' ').replaceAll('.000Z', '');
    final local = dt.toLocal();
    final mm = local.month.toString().padLeft(2, '0');
    final dd = local.day.toString().padLeft(2, '0');
    final hh = local.hour.toString().padLeft(2, '0');
    final min = local.minute.toString().padLeft(2, '0');
    return '$dd.$mm.${local.year} $hh:$min';
  }

  String _roleBasedName(Map<String, dynamic> appointment) {
    final user = appointment['userId'];
    final psy = appointment['psychologistId'];
    final isPsych = _role == 'psychologist' || _role == 'admin';

    if (isPsych) {
      if (user is Map && (user['name'] ?? '').toString().trim().isNotEmpty) {
        return user['name'].toString();
      }
      return 'Клиент';
    }

    if (psy is Map && (psy['name'] ?? '').toString().trim().isNotEmpty) {
      return psy['name'].toString();
    }
    return 'Психолог';
  }

  String _roleBasedPeerId(Map<String, dynamic> appointment) {
    final user = appointment['userId'];
    final psy = appointment['psychologistId'];
    final isPsych = _role == 'psychologist' || _role == 'admin';

    if (isPsych) {
      if (user is Map) return (user['_id'] ?? user['id'] ?? '').toString();
      return '';
    }
    if (psy is Map) return (psy['_id'] ?? psy['id'] ?? '').toString();
    return '';
  }

  List<Map<String, dynamic>> _buildConversationCards(List<dynamic> rawItems) {
    final parsed = <Map<String, dynamic>>[];
    for (final it in rawItems) {
      if (it is Map<String, dynamic>) {
        parsed.add(it);
      } else if (it is Map) {
        parsed.add(it.cast<String, dynamic>());
      }
    }

    parsed.sort((a, b) {
      final da = DateTime.tryParse((a['dateTime'] ?? '').toString()) ??
          DateTime.fromMillisecondsSinceEpoch(0);
      final db = DateTime.tryParse((b['dateTime'] ?? '').toString()) ??
          DateTime.fromMillisecondsSinceEpoch(0);
      return db.compareTo(da);
    });

    final byPeer = <String, Map<String, dynamic>>{};
    for (final appt in parsed) {
      final peerId = _roleBasedPeerId(appt);
      final key = peerId.isEmpty ? (appt['_id'] ?? '').toString() : peerId;
      byPeer.putIfAbsent(key, () => appt);
    }

    return byPeer.values.toList();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });

    try {
      final token = await _token();
      if (token == null || token.isEmpty) {
        setState(() {
          loading = false;
          error = 'Токен жоқ. Қайта кіріңіз.';
        });
        return;
      }

      await _loadMe();

      final endpoint = (_role == 'psychology' || _role == 'psychologist')
          ? '/api/appointment/my'
          : '/api/appointment/mine';

      final res = await http.get(
        Uri.parse('${AppConfig.apiBaseUrl}$endpoint'),
        headers: {'Authorization': 'Bearer $token'},
      );

      final body = res.body.isNotEmpty ? jsonDecode(res.body) : {};
      if (res.statusCode != 200) {
        setState(() {
          loading = false;
          error = 'API қатесі: ${res.statusCode}\n$endpoint';
        });
        return;
      }

      setState(() {
        final raw = (body is Map && body['items'] is List)
            ? body['items'] as List
            : <dynamic>[];
        items = _buildConversationCards(raw);
        loading = false;
      });
    } catch (e) {
      setState(() {
        loading = false;
        error = 'Қате: $e';
      });
    }
  }

  Future<void> _createJitsi(String appointmentId) async {
    final token = await _token();
    if (token == null || token.isEmpty) return;

    final res = await http.post(
      Uri.parse('${AppConfig.apiBaseUrl}/api/appointment/$appointmentId/jitsi'),
      headers: {'Authorization': 'Bearer $token'},
    );

    if (!mounted) return;

    if (res.statusCode == 200) {
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final link = (data['jitsiLink'] ?? '') as String;

      final uri = Uri.tryParse(link);
      if (uri != null) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Jitsi қатесі: ${res.statusCode}')),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (error != null) {
      return Scaffold(
        appBar: AppBar(
          leading: sezimBackButton(context),
          title: Text('Психологпен чат', style: sezimTitleStyle(context)),
          centerTitle: true,
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(error!, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                ElevatedButton(
                    onPressed: load, child: const Text('Қайта жүктеу')),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        leading: sezimBackButton(context),
        title: Text('Психологпен чат', style: sezimTitleStyle(context)),
        centerTitle: true,
        actions: [IconButton(onPressed: load, icon: const Icon(Icons.refresh))],
      ),
      body: items.isEmpty
          ? const Center(child: Text('Әзірге сессия жоқ'))
          : ListView.builder(
              itemCount: items.length,
              itemBuilder: (_, i) {
                final a = items[i] as Map<String, dynamic>;
                final id = (a['_id'] ?? '').toString();
                final userName = _roleBasedName(a);

                final dt = _niceDate((a['dateTime'] ?? '').toString());
                return Card(
                  margin: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                  child: ListTile(
                    title: Text(userName,
                        style: const TextStyle(fontWeight: FontWeight.w800)),
                    subtitle: Text(dt),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => SessionChatPage(
                          appointmentId: id,
                          title: 'Сессия чаты',
                        ),
                      ),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Чат',
                          icon: const Icon(Icons.chat_bubble_outline),
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => SessionChatPage(
                                appointmentId: id,
                                title: 'Сессия чаты',
                              ),
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Видео кездесу',
                          icon: const Icon(Icons.video_call),
                          onPressed: () => _createJitsi(id),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
