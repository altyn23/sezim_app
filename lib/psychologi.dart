import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'config.dart';

class AppointmentScreen extends StatefulWidget {
  const AppointmentScreen({super.key});

  @override
  State<AppointmentScreen> createState() => _AppointmentScreenState();
}

class _AppointmentScreenState extends State<AppointmentScreen> {
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  DateTime selectedDate = DateTime.now();
  String? selectedTime;
  String selectedFormat = 'Онлайн';
  Set<String> selectedIssues = {};

  bool _isSending = false;
  bool _loadingSlots = false;

  // ✅ выбор психолога
  bool _loadingPsychologists = false;
  String? _psychologistId;
  String? _psyError;
  List<Map<String, dynamic>> _psychologists = [];

  List<String> availableTimes = const [];

  final Map<String, String> _formatKk = const {
    'Онлайн': 'Онлайн',
    'Офлайн': 'Оффлайн',
  };

  final Map<String, String> _issueKk = const {
    'Тревога': 'Мазасыздық',
    'Депрессия': 'Күйзеліс',
    'Стресс': 'Стресс',
    'Самооценка': 'Өзін-өзі бағалау',
    'Отношения': 'Қарым-қатынас',
    'Проблемы с учебой': 'Оқуға байланысты қиындықтар',
  };

  @override
  void initState() {
    super.initState();
    _loadPsychologists();
  }

  String _dateYmd(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

  Future<String> _token() async =>
      (await _storage.read(key: 'auth_token')) ?? '';

  // ✅ загружаем психологов
  Future<void> _loadPsychologists() async {
    setState(() {
      _loadingPsychologists = true;
      _psyError = null;
      _psychologists = [];
      _psychologistId = null;
    });

    try {
      // endpoint должен быть на backend: GET /api/users/psychologists
      final uri = Uri.parse('${AppConfig.apiBaseUrl}/api/users/psychologists');
      final res = await http.get(uri).timeout(const Duration(seconds: 10));

      if (res.statusCode != 200) {
        setState(() {
          _psyError = 'Психологтар тізімі жүктелмеді (HTTP ${res.statusCode})';
          _loadingPsychologists = false;
        });
        return;
      }

      final data = jsonDecode(res.body);
      final list = (data is Map && data['items'] is List)
          ? (data['items'] as List)
          : <dynamic>[];

      final items = <Map<String, dynamic>>[];
      for (final x in list) {
        if (x is Map) items.add(x.cast<String, dynamic>());
      }

      setState(() {
        _psychologists = items;
        _loadingPsychologists = false;

        if (_psychologists.isNotEmpty) {
          _psychologistId =
              (_psychologists.first['_id'] ?? _psychologists.first['id'])
                  ?.toString();
        }
      });

      // после выбора психолога — грузим слоты
      if (_psychologistId != null) {
        await _loadAvailableTimesForDate(selectedDate);
      }
    } catch (e) {
      setState(() {
        _psyError = 'Психологтар тізімі қатесі: $e';
        _loadingPsychologists = false;
      });
    }
  }

  // ✅ слоты по дате + психологу
  Future<void> _loadAvailableTimesForDate(DateTime date) async {
    setState(() {
      _loadingSlots = true;
      selectedTime = null;
      availableTimes = const [];
    });

    final psyId = _psychologistId;
    if (psyId == null || psyId.isEmpty) {
      setState(() {
        availableTimes = const [];
        _loadingSlots = false;
      });
      return;
    }

    try {
      final ymd = _dateYmd(date);

      // ✅ важно: добавили psychologistId (backend должен учитывать)
      final uriA = Uri.parse(
        '${AppConfig.apiBaseUrl}/api/appointment/available?date=$ymd&psychologistId=$psyId',
      );

      final resA = await http.get(uriA).timeout(const Duration(seconds: 10));

      if (resA.statusCode == 200) {
        final data = jsonDecode(resA.body);
        List<String> times;

        if (data is Map && data['availableLocal'] is List) {
          // "dd.MM.yyyy HH:mm" → берём HH:mm
          times = (data['availableLocal'] as List)
              .map((e) => e.toString())
              .map((s) => s.split(' ').last)
              .toList();
        } else if (data is Map && data['times'] is List) {
          times = (data['times'] as List).map((e) => e.toString()).toList();
        } else if (data is List) {
          times = data.map((e) => e.toString()).toList();
        } else {
          times = const [];
        }

        if (mounted) {
          setState(() {
            availableTimes = times;
            _loadingSlots = false;
          });
        }
        return;
      }

      // fallback (если available не работает)
      if (mounted) {
        setState(() {
          availableTimes = const [];
          _loadingSlots = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          availableTimes = const [];
          _loadingSlots = false;
        });
      }
    }
  }

  String _normalizeFormat(String uiValue) {
    final v = uiValue.toLowerCase();
    if (v.contains('онлайн')) return 'online';
    if (v.contains('офлайн')) return 'offline';
    return 'online';
  }

  // ✅ формируем date_time корректно: local → utc iso
  String _buildUtcIso(DateTime day, String hhmm) {
    final parts = hhmm.split(':');
    final h = int.parse(parts[0]);
    final m = int.parse(parts[1]);

    final local = DateTime(day.year, day.month, day.day, h, m);
    return local.toUtc().toIso8601String(); // server сохранит как Date
  }

  Future<void> _makeAppointment() async {
    if (_psychologistId == null || _psychologistId!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Психологты таңдаңыз')),
      );
      return;
    }

    if (selectedTime == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Уақытты таңдаңыз')),
      );
      return;
    }
    if (selectedIssues.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Кемінде бір мәселені таңдаңыз')),
      );
      return;
    }

    setState(() => _isSending = true);

    try {
      final authToken = await _token();
      if (authToken.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Авторизация жоқ. Қайта кіріңіз.')),
        );
        return;
      }

      final url = Uri.parse('${AppConfig.apiBaseUrl}/api/appointment');

      final fullDateTimeUtcIso = _buildUtcIso(selectedDate, selectedTime!);

      // ✅ ОБЯЗАТЕЛЬНО psychologist_id
      final body = {
        'date_time': fullDateTimeUtcIso,
        'format': _normalizeFormat(selectedFormat),
        'issues': selectedIssues.toList(),
        'psychologist_id': _psychologistId,
      };

      final headers = <String, String>{
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $authToken',
      };

      final res = await http
          .post(url, headers: headers, body: jsonEncode(body))
          .timeout(const Duration(seconds: 15));

      if (res.statusCode == 200 || res.statusCode == 201) {
        await _loadAvailableTimesForDate(selectedDate);

        if (!mounted) return;
        final niceDate = DateFormat('dd MMMM yyyy', 'kk').format(selectedDate);

        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Жазылу расталды'),
            content: Text(
              '${_formatKk[selectedFormat] ?? selectedFormat} кеңес беру $niceDate күні, $selectedTime уақытқа жоспарланды.\n\nЕске салуды алдын ала жібереміз.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('ОК'),
              ),
            ],
          ),
        );
      } else if (res.statusCode == 401) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Авторизация жоқ. Қайта кіріңіз.')),
        );
      } else if (res.statusCode == 409) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Бұл уақыт бос емес. Басқа уақыт таңдаңыз.')),
        );
        await _loadAvailableTimesForDate(selectedDate);
      } else {
        throw Exception('API қатесі: ${res.statusCode}. ${res.body}');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Жазылу кезінде қате: ${e.toString()}')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  String _psyLabel(Map<String, dynamic> p) {
    final name = (p['name'] ?? '').toString().trim();
    final phone = (p['phone'] ?? '').toString().trim();
    if (name.isEmpty) return phone.isEmpty ? 'Психолог' : 'Психолог ($phone)';
    return phone.isEmpty ? name : '$name ($phone)';
  }

  Map<String, dynamic>? get _selectedPsychologist {
    final id = _psychologistId;
    if (id == null) return null;
    for (final p in _psychologists) {
      final pid = (p['_id'] ?? p['id']).toString();
      if (pid == id) return p;
    }
    return null;
  }

  void _showPsychologistInfo() {
    final p = _selectedPsychologist;
    if (p == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Алдымен психологты таңдаңыз')),
      );
      return;
    }

    final cs = Theme.of(context).colorScheme;
    final name = (p['name'] ?? 'Психолог').toString();
    final city = (p['city'] ?? 'Қала көрсетілмеген').toString();
    final phone = (p['phone'] ?? 'Телефон көрсетілмеген').toString();
    final email = (p['email'] ?? 'Email көрсетілмеген').toString();
    final avatar = (p['avatarUrl'] ?? '').toString();
    final about =
        (p['about'] ?? 'Психолог туралы қосымша ақпарат әлі толтырылмаған.')
            .toString();
    final specialty =
        (p['specialty'] ?? 'Жалпы психологиялық кеңес').toString();
    final experience =
        (p['experienceYears'] ?? p['experience'] ?? 'Көрсетілмеген').toString();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: cs.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) {
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: cs.primary.withOpacity(0.12),
                      backgroundImage:
                          avatar.isNotEmpty ? NetworkImage(avatar) : null,
                      child: avatar.isEmpty
                          ? Icon(Icons.person, color: cs.primary)
                          : null,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(name,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w900, fontSize: 19)),
                          const SizedBox(height: 4),
                          Text(specialty,
                              style: TextStyle(
                                  color: cs.onSurface.withOpacity(0.72))),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text('Тәжірибе: $experience'),
                const SizedBox(height: 6),
                Text('Қала: $city'),
                const SizedBox(height: 6),
                Text('Телефон: $phone'),
                const SizedBox(height: 6),
                Text('Email: $email'),
                const SizedBox(height: 14),
                const Text('Өзі туралы',
                    style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text(about,
                    style: TextStyle(
                        color: cs.onSurface.withOpacity(0.8), height: 1.35)),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    final formats = const ['Онлайн', 'Офлайн'];
    final issues = _issueKk.keys.toList();

    return Scaffold(
      backgroundColor: cs.surface,
      body: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0.9, -0.9),
                    radius: 1.1,
                    colors: [
                      cs.primary.withOpacity(0.18),
                      cs.surface.withOpacity(0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 10),
                if (Navigator.canPop(context))
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back_ios_new),
                  ),
                Text('Психологқа жазылу',
                    style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: cs.onSurface)),
                const SizedBox(height: 6),
                Text(
                    'Психологты, күнді, уақытты және кеңес беру форматын таңдаңыз.',
                    style: TextStyle(color: cs.onSurface.withOpacity(0.7))),
                const SizedBox(height: 14),

                // ✅ Психолог таңдау
                Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: cs.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(18),
                    border:
                        Border.all(color: cs.outlineVariant.withOpacity(0.55)),
                  ),
                  padding: const EdgeInsets.all(12),
                  child: _loadingPsychologists
                      ? Row(
                          children: [
                            CircularProgressIndicator(color: cs.primary),
                            const SizedBox(width: 12),
                            const Text('Психологтар жүктелуде...'),
                          ],
                        )
                      : (_psyError != null)
                          ? Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    _psyError!,
                                    style: const TextStyle(color: Colors.red),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                IconButton(
                                  onPressed: _loadPsychologists,
                                  icon: const Icon(Icons.refresh),
                                )
                              ],
                            )
                          : DropdownButtonFormField<String>(
                              value: _psychologistId,
                              decoration: const InputDecoration(
                                labelText: 'Психолог',
                                border: OutlineInputBorder(),
                              ),
                              items: _psychologists.map((p) {
                                final id = (p['_id'] ?? p['id']).toString();
                                return DropdownMenuItem(
                                  value: id,
                                  child: Text(_psyLabel(p)),
                                );
                              }).toList(),
                              onChanged: (v) async {
                                setState(() => _psychologistId = v);
                                await _loadAvailableTimesForDate(selectedDate);
                              },
                            ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _showPsychologistInfo,
                    icon: const Icon(Icons.badge_outlined),
                    label: const Text('Психолог туралы ақпарат'),
                  ),
                ),

                const SizedBox(height: 16),

                Container(
                  decoration: BoxDecoration(
                    color: cs.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(18),
                    border:
                        Border.all(color: cs.outlineVariant.withOpacity(0.55)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: CalendarDatePicker(
                      initialDate: selectedDate,
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 30)),
                      onDateChanged: (date) {
                        setState(() => selectedDate = date);
                        _loadAvailableTimesForDate(date);
                      },
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                Text('Бос уақыт',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: cs.onSurface)),
                const SizedBox(height: 8),

                if (_loadingSlots)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: CircularProgressIndicator(color: cs.primary),
                    ),
                  )
                else if (_psychologistId == null)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                          color: cs.outlineVariant.withOpacity(0.55)),
                    ),
                    child: Text('Алдымен психологты таңдаңыз.',
                        style:
                            TextStyle(color: cs.onSurface.withOpacity(0.75))),
                  )
                else if (availableTimes.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                          color: cs.outlineVariant.withOpacity(0.55)),
                    ),
                    child: Text(
                        'Бұл күнге бос уақыт қалмады. Басқа күн таңдаңыз.',
                        style:
                            TextStyle(color: cs.onSurface.withOpacity(0.75))),
                  )
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: availableTimes.map((time) {
                      final isSelected = selectedTime == time;
                      return ChoiceChip(
                        label: Text(time),
                        selected: isSelected,
                        onSelected: (_) => setState(() => selectedTime = time),
                      );
                    }).toList(),
                  ),

                const SizedBox(height: 16),

                Text('Кеңес беру форматы',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: cs.onSurface)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: formats.map((format) {
                    final isSelected = selectedFormat == format;
                    return ChoiceChip(
                      label: Text(_formatKk[format] ?? format),
                      selected: isSelected,
                      onSelected: (_) =>
                          setState(() => selectedFormat = format),
                    );
                  }).toList(),
                ),

                const SizedBox(height: 16),

                Text('Не мазалайды?',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: cs.onSurface)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: issues.map((issueKey) {
                    final isSelected = selectedIssues.contains(issueKey);
                    return FilterChip(
                      label: Text(_issueKk[issueKey] ?? issueKey),
                      selected: isSelected,
                      onSelected: (selected) {
                        setState(() {
                          if (selected) {
                            selectedIssues.add(issueKey);
                          } else {
                            selectedIssues.remove(issueKey);
                          }
                        });
                      },
                    );
                  }).toList(),
                ),

                const SizedBox(height: 24),

                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _isSending ? null : _makeAppointment,
                    icon: _isSending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.check),
                    label: Text(_isSending ? 'Жіберілуде...' : 'Жазылу'),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 18, vertical: 16),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                    ),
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
