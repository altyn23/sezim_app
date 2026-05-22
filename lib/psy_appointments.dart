import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import 'config.dart';
import 'login.dart';
import 'session_chat_page.dart';

class PsyAppointmentsPage extends StatefulWidget {
  const PsyAppointmentsPage({super.key});

  @override
  State<PsyAppointmentsPage> createState() => _PsyAppointmentsPageState();
}

class _PsyAppointmentsPageState extends State<PsyAppointmentsPage> {
  final _storage = const FlutterSecureStorage();

  List items = [];
  bool loading = true;
  String? error;

  Future<String> _token() async =>
      (await _storage.read(key: 'auth_token')) ?? '';

  void _goLogin() {
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginPage()),
      (_) => false,
    );
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });

    try {
      final tok = await _token();
      if (tok.isEmpty) {
        setState(() {
          error = 'Токен табылмады. Қайта кіріңіз.';
          loading = false;
        });
        return;
      }

      // ✅ ТОЛЬКО записи психолога
      final res = await http.get(
        Uri.parse('${AppConfig.apiBaseUrl}/api/appointment/my'),
        headers: {'Authorization': 'Bearer $tok'},
      );

      if (res.statusCode == 401) {
        await _storage.delete(key: 'auth_token');
        await _storage.delete(key: 'role');
        if (!mounted) return;
        _goLogin();
        return;
      }

      if (res.statusCode != 200) {
        setState(() {
          error = 'Сервер қатесі: ${res.statusCode}';
          loading = false;
        });
        return;
      }

      final data = jsonDecode(res.body);

      final list = (data is Map && data['items'] is List)
          ? (data['items'] as List)
          : <dynamic>[];

      setState(() {
        items = list;
        loading = false;
      });
    } catch (e) {
      setState(() {
        error = 'Жүктеу қатесі: $e';
        loading = false;
      });
    }
  }

  Future<void> _createJitsi(String appointmentId) async {
    final tok = await _token();
    if (tok.isEmpty) return;

    // ✅ правильный endpoint
    final res = await http.post(
      Uri.parse('${AppConfig.apiBaseUrl}/api/appointment/$appointmentId/jitsi'),
      headers: {'Authorization': 'Bearer $tok'},
    );

    if (res.statusCode == 401) {
      await _storage.delete(key: 'auth_token');
      await _storage.delete(key: 'role');
      if (!mounted) return;
      _goLogin();
      return;
    }

    if (res.statusCode == 200) {
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final link = (data['jitsiLink'] ?? '').toString();

      if (!mounted) return;
      showDialog(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Jitsi сілтеме'),
          content: Text(link.isEmpty ? 'Сілтеме жоқ' : link),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('OK')),
          ],
        ),
      );
    } else {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Jitsi құру қатесі: ${res.statusCode}')),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    load();
  }

  String _clientName(Map<String, dynamic> a) {
    final userObj = a['userId'];
    final name = (userObj is Map && userObj['name'] != null)
        ? userObj['name'].toString().trim()
        : '';
    return name.isEmpty ? 'Клиент' : name;
  }

  String _clientPhone(Map<String, dynamic> a) {
    final userObj = a['userId'];
    return (userObj is Map && userObj['phone'] != null)
        ? userObj['phone'].toString()
        : '';
  }

  String _formatDateTime(String raw) {
    final dt = DateTime.tryParse(raw);
    if (dt == null) return raw;
    return DateFormat('dd.MM.yyyy HH:mm').format(dt.toLocal());
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(error!, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            ElevatedButton(onPressed: load, child: const Text('Қайта жүктеу')),
          ],
        ),
      );
    }

    return items.isEmpty
        ? const Center(child: Text('Әзірге жазба жоқ'))
        : RefreshIndicator(
            onRefresh: load,
            child: ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: items.length,
              itemBuilder: (c, i) {
                final a = items[i] as Map<String, dynamic>;
                final id = (a['_id'] ?? '').toString();
                final dt = _formatDateTime((a['dateTime'] ?? '').toString());

                final name = _clientName(a);
                final phone = _clientPhone(a);

                return Card(
                  elevation: 1.5,
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const CircleAvatar(child: Icon(Icons.person)),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    name,
                                    style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    dt,
                                    style: TextStyle(
                                        color: Colors.black.withValues(alpha: 0.62)),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Чат',
                              icon: const Icon(Icons.chat_bubble_outline),
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => SessionChatPage(
                                      appointmentId: id,
                                      title: 'Чат: $name',
                                    ),
                                  ),
                                );
                              },
                            ),
                            IconButton(
                              tooltip: 'Jitsi',
                              icon: const Icon(Icons.video_call),
                              onPressed: () => _createJitsi(id),
                            ),
                          ],
                        ),
                        if (phone.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              const Icon(Icons.phone, size: 18),
                              const SizedBox(width: 6),
                              Text(phone),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          );
  }
}
