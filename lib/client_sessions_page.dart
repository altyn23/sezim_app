import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:intl/intl.dart';

import 'config.dart';
import 'session_chat_page.dart';
import 'ui/app_chrome.dart';

class ClientSessionsPage extends StatefulWidget {
  const ClientSessionsPage({super.key});

  @override
  State<ClientSessionsPage> createState() => _ClientSessionsPageState();
}

class _ClientSessionsPageState extends State<ClientSessionsPage> {
  List<Map<String, dynamic>> items = [];
  bool loading = true;
  String? error;

  final _storage = const FlutterSecureStorage();

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });

    final token = await _storage.read(key: 'auth_token');

    if (token == null || token.isEmpty) {
      setState(() {
        loading = false;
        error = 'Токен жоқ. Қайта кіріңіз.';
      });
      return;
    }

    try {
      final res = await http.get(
        Uri.parse('${AppConfig.apiBaseUrl}/api/appointment/mine'),
        headers: {'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 12));

      if (res.statusCode == 401) {
        setState(() {
          loading = false;
          error = 'Авторизация жоқ. Қайта кіріңіз.';
        });
        return;
      }

      final decoded = jsonDecode(res.body);
      final List list = (decoded is Map && decoded['items'] is List)
          ? decoded['items'] as List
          : [];

      final mapped = <Map<String, dynamic>>[];
      for (final it in list) {
        if (it is Map) mapped.add(it.cast<String, dynamic>());
      }

      // сортировка по времени (ближайшие сверху)
      mapped.sort((a, b) {
        final da = DateTime.tryParse((a['dateTime'] ?? '').toString()) ??
            DateTime.fromMillisecondsSinceEpoch(0);
        final db = DateTime.tryParse((b['dateTime'] ?? '').toString()) ??
            DateTime.fromMillisecondsSinceEpoch(0);
        return db.compareTo(da); // последние сверху (как в твоем /mine)
      });

      setState(() {
        items = mapped;
        loading = false;
      });
    } catch (e) {
      setState(() {
        loading = false;
        error = e.toString();
      });
    }
  }

  String _formatDateTime(String raw) {
    if (raw.trim().isEmpty) return '—';
    try {
      final dt = DateTime.parse(raw).toLocal();
      return DateFormat('dd.MM.yyyy  HH:mm').format(dt);
    } catch (_) {
      return raw;
    }
  }

  // ✅ имя психолога из populate("psychologistId")
  String _psychologistName(Map<String, dynamic> a) {
    final p = a['psychologistId'];
    if (p is Map) {
      final name = (p['name'] ?? '').toString().trim();
      if (name.isNotEmpty) return name;
      final email = (p['email'] ?? '').toString().trim();
      if (email.isNotEmpty) return email;
    }
    return 'Психолог';
  }

  String _psychologistSubtitle(Map<String, dynamic> a) {
    final dt = _formatDateTime((a['dateTime'] ?? '').toString());
    final format = (a['format'] ?? '').toString().toLowerCase();
    final f = format.contains('online')
        ? 'Онлайн'
        : format.contains('offline')
            ? 'Офлайн'
            : (a['format'] ?? '—').toString();
    return '$dt • $f';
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

    return Scaffold(
      appBar: AppBar(
        leading: sezimBackButton(context),
        title: Text('Психологпен чат', style: sezimTitleStyle(context)),
        centerTitle: true,
        actions: [
          IconButton(
            onPressed: load,
            icon: const Icon(Icons.refresh),
          )
        ],
      ),
      body: error != null
          ? Center(child: Text('Қате: $error'))
          : items.isEmpty
              ? const Center(child: Text('Сізде әзірге жазба жоқ'))
              : ListView.separated(
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (c, i) {
                    final a = items[i];
                    final title = _psychologistName(a);
                    final subtitle = _psychologistSubtitle(a);

                    return ListTile(
                      leading: const CircleAvatar(child: Icon(Icons.person)),
                      title: Text(title,
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(subtitle),
                      trailing: const Icon(Icons.chat_bubble_outline),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => SessionChatPage(
                              appointmentId: (a['_id'] ?? '').toString(),
                              title:
                                  title, // ✅ чат будет с конкретным психологом
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
    );
  }
}
