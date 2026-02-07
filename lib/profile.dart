import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import 'config.dart';

const _kCachedUserKey = 'cached_user_json';

final List<String> _profilePaths = [
  '/api/user/me',
  '/api/users/me',
  '/api/user',
  '/api/users/me/',
];

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Map<String, dynamic>? _user;
  bool _loading = true;
  bool _saving = false;
  bool _hasToken = false;
  String? _token;

  DateTime? _lastSyncedAt;

  // ✅ appointments (client)
  bool _apLoading = false;
  List<Map<String, dynamic>> _myAppointments = [];
  String? _apError;

  @override
  void initState() {
    super.initState();
    _initAndLoad();
  }

  Future<void> _initAndLoad() async {
    final prefs = await SharedPreferences.getInstance();
    final storage = const FlutterSecureStorage();

    final token = await storage.read(key: 'auth_token');
    final raw = prefs.getString(_kCachedUserKey);

    Map<String, dynamic>? cached;
    if (raw != null && raw.isNotEmpty) {
      try {
        final parsed = jsonDecode(raw);
        if (parsed is Map<String, dynamic>) cached = parsed;
      } catch (_) {}
    }

    if (!mounted) return;

    if (token != null && token.isNotEmpty) {
      _token = token;
      _hasToken = true;

      if (cached != null) {
        setState(() {
          _user = cached;
          _loading = false;
        });
      }

      await _fetchProfileFromServer(silentIfHasUser: true);

      // ✅ load my appointments (client)
      await _loadMyAppointments(silent: true);
      return;
    }

    if (cached != null) {
      setState(() {
        _user = cached;
        _loading = false;
        _hasToken = false;
      });
      return;
    }

    Navigator.of(context).pushNamedAndRemoveUntil('/login', (r) => false);
  }

  Future<void> _fetchProfileFromServer({bool silentIfHasUser = false}) async {
    if (_token == null) return;

    if (!silentIfHasUser || _user == null) {
      if (mounted) setState(() => _loading = true);
    }

    http.Response? lastResp;
    Exception? lastEx;

    for (final p in _profilePaths) {
      try {
        final uri = Uri.parse('${AppConfig.apiBaseUrl}$p');
        final res = await http.get(uri, headers: {
          'Authorization': 'Bearer $_token',
        }).timeout(const Duration(seconds: 10));

        lastResp = res;

        if (res.statusCode == 200) {
          final parsed = _safeDecode(res.body);
          final userData = parsed == null ? null : _extractUserObject(parsed);
          if (userData == null) continue;

          final user = {
            'id': (userData['_id'] ?? userData['id'])?.toString(),
            'name': userData['name'] ?? '',
            'email': userData['email'] ?? '',
            'phone': userData['phone'] ?? '',
            'city': userData['city'] ?? '',
            'avatarUrl': userData['avatarUrl'] ?? userData['avatar'] ?? '',
          };

          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(_kCachedUserKey, jsonEncode(user));

          if (mounted) {
            setState(() {
              _user = user;
              _loading = false;
              _hasToken = true;
              _lastSyncedAt = DateTime.now();
            });
          }
          return;
        }

        if (res.statusCode == 401) {
          await _forceLogout();
          return;
        }
      } catch (e) {
        lastEx = e is Exception ? e : Exception(e.toString());
        continue;
      }
    }

    if (!mounted) return;
    setState(() => _loading = false);
    final msg = (lastResp != null)
        ? 'Профиль жүктелмеді (код: ${lastResp.statusCode}).'
        : 'Желі қатесі: ${lastEx?.toString() ?? "белгісіз"}';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Map<String, dynamic>? _safeDecode(String body) {
    if (body.trim().isEmpty) return null;
    try {
      final x = jsonDecode(body);
      if (x is Map<String, dynamic>) return x;
      if (x is List) return {'list': x};
      return null;
    } catch (_) {
      return null;
    }
  }

  Map<String, dynamic>? _extractUserObject(Map<String, dynamic> parsed) {
    if (parsed['user'] is Map<String, dynamic>) return parsed['user'];
    if (parsed['data'] is Map<String, dynamic>) {
      final d = parsed['data'] as Map<String, dynamic>;
      if (d['user'] is Map<String, dynamic>) return d['user'];
      return d;
    }
    if (parsed.containsKey('email') || parsed.containsKey('id') || parsed.containsKey('_id')) {
      return parsed;
    }
    return null;
  }

  Future<void> _forceLogout() async {
    final prefs = await SharedPreferences.getInstance();
    final storage = const FlutterSecureStorage();
    await storage.delete(key: 'auth_token');
    await prefs.remove(_kCachedUserKey);
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil('/login', (r) => false);
  }

  Future<void> _logout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Аккаунттан шығу керек пе?'),
        content: const Text('Сессия аяқталады. Қайта кіре аласыз.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Болдырмау')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Шығу')),
        ],
      ),
    );
    if (ok == true) await _forceLogout();
  }

  Future<void> _editProfile() async {
    if (!_hasToken) {
      final go = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Авторизация қажет'),
          content: const Text('Профильді өзгерту үшін аккаунтқа кіріңіз.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Болдырмау')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Кіру')),
          ],
        ),
      );
      if (go == true && mounted) Navigator.of(context).pushNamed('/login');
      return;
    }

    final nameC = TextEditingController(text: _user?['name'] ?? '');
    final emailC = TextEditingController(text: _user?['email'] ?? '');
    final phoneC = TextEditingController(text: _user?['phone'] ?? '');
    final cityC = TextEditingController(text: _user?['city'] ?? '');

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        return Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 14,
            bottom: 16 + MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 52,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: cs.onSurface.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              const Text('Профильді өңдеу', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
              const SizedBox(height: 12),
              _Field(controller: nameC, label: 'Аты-жөні'),
              _Field(controller: emailC, label: 'Email', keyboard: TextInputType.emailAddress),
              _Field(controller: phoneC, label: 'Телефон', keyboard: TextInputType.phone),
              _Field(controller: cityC, label: 'Қала'),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Сақтау'),
                ),
              ),
              const SizedBox(height: 6),
            ],
          ),
        );
      },
    );

    if (saved == true) {
      final updated = <String, String>{
        'name': nameC.text.trim(),
        'email': emailC.text.trim(),
        'phone': phoneC.text.trim(),
        'city': cityC.text.trim(),
      };
      await _saveProfileToServerAndVerify(updated);
    }
  }

  Future<void> _saveProfileToServerAndVerify(Map<String, String> updated) async {
    if (_token == null) {
      await _forceLogout();
      return;
    }

    setState(() => _saving = true);

    http.Response? lastResp;

    for (final p in _profilePaths) {
      try {
        final uri = Uri.parse('${AppConfig.apiBaseUrl}$p');
        final res = await http.patch(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $_token',
          },
          body: jsonEncode(updated),
        ).timeout(const Duration(seconds: 10));

        lastResp = res;

        if (res.statusCode == 200) {
          final merged = {
            ...?_user,
            ...updated,
          };
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(_kCachedUserKey, jsonEncode(merged));
          if (mounted) setState(() => _user = merged);

          await _fetchProfileFromServer(silentIfHasUser: true);

          if (!mounted) return;
          setState(() => _saving = false);

          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Сақталды және сервермен синхрондалды ✅')),
          );
          return;
        }

        if (res.statusCode == 401) {
          await _forceLogout();
          return;
        }

        if (res.statusCode == 404 || res.statusCode == 405) {
          continue;
        }

        break;
      } catch (_) {
        continue;
      }
    }

    if (!mounted) return;
    setState(() => _saving = false);
    final msg = (lastResp != null)
        ? 'Сақтау қатесі (код: ${lastResp.statusCode}).'
        : 'Желі қатесі: серверге қосыла алмады.';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  // ===========================
  // ✅ APPOINTMENTS (mine + cancel)
  // ===========================

  Future<void> _loadMyAppointments({bool silent = false}) async {
    if (_token == null) return;

    if (!silent) {
      setState(() {
        _apLoading = true;
        _apError = null;
      });
    } else {
      _apLoading = true;
      _apError = null;
    }

    try {
      final uri = Uri.parse('${AppConfig.apiBaseUrl}/api/appointment/mine');
      final res = await http.get(uri, headers: {
        'Authorization': 'Bearer $_token',
      }).timeout(const Duration(seconds: 12));

      if (res.statusCode == 401) {
        await _forceLogout();
        return;
      }

      if (res.statusCode != 200) {
        setState(() {
          _apLoading = false;
          _apError = 'Код: ${res.statusCode}';
        });
        return;
      }

      final decoded = jsonDecode(res.body);
      final List list = (decoded is Map && decoded['items'] is List) ? decoded['items'] as List : <dynamic>[];

      final items = <Map<String, dynamic>>[];
      for (final it in list) {
        if (it is Map) items.add(it.cast<String, dynamic>());
      }

      if (!mounted) return;
      setState(() {
        _myAppointments = items;
        _apLoading = false;
        _apError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _apLoading = false;
        _apError = e.toString();
      });
    }
  }

  String _formatApDateTime(Map<String, dynamic> a) {
    // backend field: dateTime
    final raw = (a['dateTime'] ?? '').toString();
    if (raw.isEmpty) return '—';

    try {
      // DateTime.parse works for ISO
      final dt = DateTime.parse(raw).toLocal();
      return DateFormat('dd.MM.yyyy HH:mm').format(dt);
    } catch (_) {
      return raw;
    }
  }

  String _formatApFormat(Map<String, dynamic> a) {
    final f = (a['format'] ?? '').toString().toLowerCase();
    if (f.contains('online')) return 'Онлайн';
    if (f.contains('offline')) return 'Офлайн';
    return (a['format'] ?? '—').toString();
  }

  String _formatApStatus(Map<String, dynamic> a) {
    final s = (a['status'] ?? '').toString().toLowerCase();
    if (s == 'pending') return 'Күтілуде';
    if (s == 'confirmed') return 'Расталды';
    if (s == 'cancelled') return 'Болдырылд��';
    if (s.isEmpty) return '—';
    return s;
  }

  Color _statusColor(BuildContext context, String statusLabel) {
    final cs = Theme.of(context).colorScheme;
    if (statusLabel == 'Расталды') return cs.primary;
    if (statusLabel == 'Күтілуде') return cs.tertiary;
    if (statusLabel == 'Болдырылды') return cs.error;
    return cs.onSurface.withOpacity(0.6);
  }

  String _psychologistName(Map<String, dynamic> a) {
    final p = a['psychologistId'];
    if (p is Map) {
      final name = (p['name'] ?? '').toString().trim();
      if (name.isNotEmpty) return name;
    }
    return 'Психолог';
  }

  Future<void> _cancelAppointment(Map<String, dynamic> a) async {
    if (_token == null) return;

    final id = (a['_id'] ?? a['id'] ?? '').toString();
    if (id.isEmpty) return;

    final status = (a['status'] ?? '').toString().toLowerCase();
    if (!(status == 'pending' || status == 'confirmed')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Бұл жазбаны болдырмауға болмайды')),
      );
      return;
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Жазбаны болдырмау?'),
        content: Text('Кеңес беру уақыты: ${_formatApDateTime(a)}\n\nБұл жазбаны болдырмаймыз ба?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Жоқ')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Иә, болдырмау')),
        ],
      ),
    );

    if (ok != true) return;

    try {
      setState(() => _apLoading = true);

      final uri = Uri.parse('${AppConfig.apiBaseUrl}/api/appointment/$id/cancel');
      final res = await http.patch(uri, headers: {
        'Authorization': 'Bearer $_token',
      }).timeout(const Duration(seconds: 12));

      if (res.statusCode == 401) {
        await _forceLogout();
        return;
      }

      if (res.statusCode == 200) {
        // ✅ refresh list
        await _loadMyAppointments(silent: true);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Жазба болдырылды ✅')),
        );
        return;
      }

      String msg = 'Қате: ${res.statusCode}';
      try {
        final m = jsonDecode(res.body);
        if (m is Map && m['message'] is String) msg = m['message'];
      } catch (_) {}
      if (!mounted) return;
      setState(() => _apLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } catch (e) {
      if (!mounted) return;
      setState(() => _apLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Желі қатесі: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final name = (_user?['name'] ?? 'Қолданушы').toString();
    final email = (_user?['email'] ?? 'email@example.com').toString();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Жеке кабинет'),
        actions: [
          IconButton(
            tooltip: 'Өңдеу',
            onPressed: (_loading || _saving) ? null : _editProfile,
            icon: const Icon(Icons.edit_outlined),
          ),
          IconButton(
            tooltip: 'Шығу',
            onPressed: (_loading || _saving) ? null : _logout,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () async {
                await _fetchProfileFromServer(silentIfHasUser: false);
                if (_hasToken) await _loadMyAppointments(silent: true);
              },
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                children: [
                  if (!_hasToken)
                    _InfoBanner(
                      title: 'Сіз жүйеге кірмедіңіз',
                      subtitle: 'Профильді өзгерту және қызметтерді қолдану үшін аккаунтқа кіріңіз.',
                      actionText: 'Кіру',
                      onAction: () => Navigator.of(context).pushNamed('/login'),
                    ),

                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 28,
                            backgroundColor: cs.primaryContainer,
                            backgroundImage: (_user?['avatarUrl'] ?? '').toString().isNotEmpty
                                ? NetworkImage(_user!['avatarUrl'])
                                : null,
                            child: (_user?['avatarUrl'] ?? '').toString().isEmpty
                                ? Icon(Icons.person, color: cs.onPrimaryContainer, size: 30)
                                : null,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
                                const SizedBox(height: 4),
                                Text(email, style: TextStyle(color: cs.onSurface.withOpacity(0.7))),
                                if (_lastSyncedAt != null) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    'Синхрон: ${_lastSyncedAt!.toLocal().toString().substring(0, 16)}',
                                    style: TextStyle(fontSize: 12, color: cs.onSurface.withOpacity(0.55)),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  _SectionTitle('Ақпарат'),
                  Card(
                    child: Column(
                      children: [
                        _InfoTile(icon: Icons.call_outlined, label: 'Телефон', value: (_user?['phone'] ?? '—').toString()),
                        const Divider(height: 1),
                        _InfoTile(icon: Icons.location_city_outlined, label: 'Қала', value: (_user?['city'] ?? '—').toString()),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),

                  // ✅ MY APPOINTMENTS SECTION (client)
                  _SectionTitle('Менің жазбаларым'),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.event_note),
                              const SizedBox(width: 8),
                              const Expanded(
                                child: Text('Кеңес берулер тізімі', style: TextStyle(fontWeight: FontWeight.w700)),
                              ),
                              IconButton(
                                tooltip: 'Жаңарту',
                                onPressed: !_hasToken || _apLoading ? null : () => _loadMyAppointments(silent: false),
                                icon: const Icon(Icons.refresh),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (!_hasToken)
                            Text(
                              'Жазбаларды көру үшін аккаунтқа кіріңіз.',
                              style: TextStyle(color: cs.onSurface.withOpacity(0.7)),
                            )
                          else if (_apLoading)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 10),
                              child: Center(child: CircularProgressIndicator()),
                            )
                          else if (_apError != null)
                            Text('Қате: $_apError', style: TextStyle(color: cs.error))
                          else if (_myAppointments.isEmpty)
                            Text('Әзірге жазба жоқ', style: TextStyle(color: cs.onSurface.withOpacity(0.7)))
                          else
                            Column(
                              children: _myAppointments.map((a) {
                                final dt = _formatApDateTime(a);
                                final f = _formatApFormat(a);
                                final statusLabel = _formatApStatus(a);
                                final psyName = _psychologistName(a);

                                final rawStatus = (a['status'] ?? '').toString().toLowerCase();
                                final canCancel = rawStatus == 'pending' || rawStatus == 'confirmed';

                                return Container(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  decoration: BoxDecoration(
                                    color: cs.surfaceContainerHighest,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: cs.outlineVariant.withOpacity(0.55)),
                                  ),
                                  child: ListTile(
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                    title: Text('$psyName • $dt', style: const TextStyle(fontWeight: FontWeight.w700)),
                                    subtitle: Padding(
                                      padding: const EdgeInsets.only(top: 6),
                                      child: Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: [
                                          _Chip(text: f, icon: Icons.videocam_outlined),
                                          _Chip(
                                            text: statusLabel,
                                            icon: Icons.info_outline,
                                            color: _statusColor(context, statusLabel),
                                          ),
                                        ],
                                      ),
                                    ),
                                    trailing: canCancel
                                        ? TextButton(
                                            onPressed: _apLoading ? null : () => _cancelAppointment(a),
                                            child: const Text('Болдырмау'),
                                          )
                                        : null,
                                  ),
                                );
                              }).toList(),
                            ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  _SectionTitle('Қауіпсіздік'),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.lock_reset),
                      title: const Text('Құпиясөзді өзгерту'),
                      subtitle: const Text('Жақында қосамыз'),
                      onTap: () => ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Бұл функция кейін қосылады')),
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  FilledButton.icon(
                    icon: const Icon(Icons.logout),
                    label: const Text('Аккаунттан шығу'),
                    onPressed: (_saving) ? null : _logout,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(double.infinity, 52),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                    ),
                  ),

                  if (_saving)
                    const Padding(
                      padding: EdgeInsets.only(top: 12),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                ],
              ),
            ),
      floatingActionButton: (_loading || _saving)
          ? null
          : FloatingActionButton.extended(
              onPressed: _editProfile,
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Өңдеу'),
            ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(text, style: TextStyle(fontWeight: FontWeight.w700, color: cs.onSurface)),
    );
  }
}

class _InfoBanner extends StatelessWidget {
  final String title;
  final String subtitle;
  final String actionText;
  final VoidCallback onAction;

  const _InfoBanner({
    required this.title,
    required this.subtitle,
    required this.actionText,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        color: cs.tertiaryContainer,
        child: ListTile(
          leading: Icon(Icons.info_outline, color: cs.onTertiaryContainer),
          title: Text(title, style: TextStyle(color: cs.onTertiaryContainer, fontWeight: FontWeight.w700)),
          subtitle: Text(subtitle, style: TextStyle(color: cs.onTertiaryContainer.withOpacity(0.8))),
          trailing: TextButton(onPressed: onAction, child: Text(actionText)),
        ),
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _InfoTile({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListTile(
      leading: Icon(icon, color: cs.onSurface.withOpacity(0.85)),
      title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(value),
    );
  }
}

class _Field extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final TextInputType? keyboard;
  const _Field({required this.controller, required this.label, this.keyboard});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: TextField(
        controller: controller,
        keyboardType: keyboard,
        decoration: InputDecoration(labelText: label),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String text;
  final IconData icon;
  final Color? color;
  const _Chip({required this.text, required this.icon, this.color});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final c = color ?? cs.onSurface.withOpacity(0.75);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: cs.outlineVariant.withOpacity(0.55)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: c),
          const SizedBox(width: 6),
          Text(text, style: TextStyle(color: c, fontWeight: FontWeight.w600, fontSize: 12)),
        ],
      ),
    );
  }
}
