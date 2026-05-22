import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import 'config.dart';
import 'login.dart';
import 'session_chat_page.dart';

class PsySessionsPage extends StatefulWidget {
  const PsySessionsPage({super.key});

  @override
  State<PsySessionsPage> createState() => _PsySessionsPageState();
}

class _PsySessionsPageState extends State<PsySessionsPage> {
  final _storage = const FlutterSecureStorage();

  bool loading = true;
  String? error;
  List items = [];

  Future<String> _token() async => (await _storage.read(key: 'auth_token')) ?? '';

  void _goLogin() {
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginPage()),
      (_) => false,
    );
  }

  String _clientName(Map<String, dynamic> a) {
    final userObj = a['userId'];
    final name = (userObj is Map && userObj['name'] != null) ? userObj['name'].toString().trim() : '';
    return name.isEmpty ? 'Клиент' : name;
  }

  String _clientPhone(Map<String, dynamic> a) {
    final userObj = a['userId'];
    return (userObj is Map && userObj['phone'] != null) ? userObj['phone'].toString() : '';
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });

    final token = await _token();
    if (token.isEmpty) {
      setState(() {
        loading = false;
        error = 'Токен табылмады. Қайта кіріңіз.';
      });
      return;
    }

    try {
      // ✅ ТОЛЬКО записи психолога
      final res = await http.get(
        Uri.parse('${AppConfig.apiBaseUrl}/api/appointment/my'),
        headers: {'Authorization': 'Bearer $token'},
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
          loading = false;
          error = 'Сервер қатесі: ${res.statusCode}';
        });
        return;
      }

      final data = jsonDecode(res.body);
      final list = (data is Map && data['items'] is List) ? (data['items'] as List) : <dynamic>[];

      setState(() {
        items = list;
        loading = false;
      });
    } catch (e) {
      setState(() {
        loading = false;
        error = 'Жүктеу қатесі: $e';
      });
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
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (error != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Чаттар')),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              ElevatedButton(onPressed: load, child: const Text('Қайта жүктеу')),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Чаттар')),
      body: items.isEmpty
          ? const Center(child: Text('Әзірге чат жоқ'))
          : RefreshIndicator(
              onRefresh: load,
              child: ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: items.length,
                itemBuilder: (c, i) {
                  final a = items[i] as Map<String, dynamic>;
                  final id = (a['_id'] ?? '').toString();
                  final dateTime = (a['dateTime'] ?? '').toString();

                  final name = _clientName(a);
                  final phone = _clientPhone(a);

                  return Card(
                    elevation: 1.5,
                    margin: const EdgeInsets.only(bottom: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () {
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
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            const CircleAvatar(child: Icon(Icons.person)),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    name,
                                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    dateTime,
                                    style: TextStyle(color: Colors.black.withValues(alpha: 0.55)),
                                  ),
                                  if (phone.isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    Row(
                                      children: [
                                        const Icon(Icons.phone, size: 16),
                                        const SizedBox(width: 6),
                                        Text(phone),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const Icon(Icons.chat_bubble_outline),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }
}
