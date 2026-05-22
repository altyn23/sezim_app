import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'api/api_error.dart';
import 'chat.dart';
import 'config.dart';
import 'ui/app_chrome.dart';
import 'ui/app_toast.dart';

class AppointmentScreen extends StatefulWidget {
  const AppointmentScreen({super.key});

  @override
  State<AppointmentScreen> createState() => _AppointmentScreenState();
}

class _AvailableSlot {
  final String start;
  final String end;
  final String format;
  final String? isoUtc;

  const _AvailableSlot({
    required this.start,
    required this.end,
    required this.format,
    this.isoUtc,
  });

  String get label => end.isEmpty ? start : '$start-$end';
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

  List<_AvailableSlot> availableSlots = const [];

  _AvailableSlot? get selectedSlot {
    final time = selectedTime;
    if (time == null) return null;
    for (final slot in availableSlots) {
      if (slot.start == time &&
          _formatUiFromApi(slot.format) == selectedFormat) {
        return slot;
      }
    }
    return null;
  }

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

  String _formatUiFromApi(String value) {
    final v = value.toLowerCase().trim();
    if (v == 'offline' || v == 'офлайн') return 'Офлайн';
    return 'Онлайн';
  }

  String _formatApiLabel(String value) {
    final ui = _formatUiFromApi(value);
    return _formatKk[ui] ?? ui;
  }

  IconData _formatIcon(String value) {
    return _formatUiFromApi(value) == 'Онлайн'
        ? Icons.videocam_outlined
        : Icons.location_on_outlined;
  }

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
        _psyError = 'Психологтар тізімі қатесі: ${humanizeApiError(e)}';
        _loadingPsychologists = false;
      });
    }
  }

  // ✅ слоты по дате + психологу
  Future<void> _loadAvailableTimesForDate(DateTime date) async {
    setState(() {
      _loadingSlots = true;
      selectedTime = null;
      availableSlots = const [];
    });

    final psyId = _psychologistId;
    if (psyId == null || psyId.isEmpty) {
      setState(() {
        availableSlots = const [];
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
        List<_AvailableSlot> slots;

        if (data is Map && data['slots'] is List) {
          slots = (data['slots'] as List)
              .whereType<Map>()
              .map((raw) {
                final slot = raw.cast<String, dynamic>();
                return _AvailableSlot(
                  start: (slot['start'] ?? '').toString(),
                  end: (slot['end'] ?? '').toString(),
                  format: (slot['format'] ?? 'online').toString(),
                  isoUtc: slot['isoUtc']?.toString(),
                );
              })
              .where((slot) => slot.start.isNotEmpty)
              .toList();
        } else if (data is Map && data['availableLocal'] is List) {
          slots = (data['availableLocal'] as List)
              .map((e) => e.toString().split(' ').last)
              .map(
                (time) => _AvailableSlot(
                  start: time,
                  end: '',
                  format: 'online',
                ),
              )
              .toList();
        } else if (data is Map && data['times'] is List) {
          slots = (data['times'] as List)
              .map(
                (e) => _AvailableSlot(
                  start: e.toString(),
                  end: '',
                  format: 'online',
                ),
              )
              .toList();
        } else if (data is List) {
          slots = data
              .map(
                (e) => _AvailableSlot(
                  start: e.toString(),
                  end: '',
                  format: 'online',
                ),
              )
              .toList();
        } else {
          slots = const [];
        }

        if (mounted) {
          setState(() {
            availableSlots = slots;
            _loadingSlots = false;
          });
        }
        return;
      }

      // fallback (если available не работает)
      if (mounted) {
        setState(() {
          availableSlots = const [];
          _loadingSlots = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          availableSlots = const [];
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
      showAppToast(
        context,
        title: 'Психологты таңдаңыз',
        type: AppToastType.info,
      );
      return;
    }

    if (selectedTime == null) {
      showAppToast(
        context,
        title: 'Уақытты таңдаңыз',
        type: AppToastType.info,
      );
      return;
    }
    if (selectedIssues.isEmpty) {
      showAppToast(
        context,
        title: 'Тақырып таңдаңыз',
        message: 'Кемінде бір мәселені белгілеңіз',
        type: AppToastType.info,
      );
      return;
    }

    setState(() => _isSending = true);

    try {
      final authToken = await _token();
      if (authToken.isEmpty) {
        if (!mounted) return;
        showAppToast(
          context,
          title: 'Авторизация жоқ',
          message: 'Қайта кіріңіз',
          type: AppToastType.error,
        );
        return;
      }

      final url = Uri.parse('${AppConfig.apiBaseUrl}/api/appointment');

      final slotBeforeSubmit = selectedSlot;
      final selectedTimeBeforeSubmit = selectedTime!;
      final selectedFormatBeforeSubmit = selectedFormat;
      final fullDateTimeUtcIso =
          slotBeforeSubmit?.isoUtc ?? _buildUtcIso(selectedDate, selectedTime!);

      // ✅ ОБЯЗАТЕЛЬНО psychologist_id
      final body = {
        'date_time': fullDateTimeUtcIso,
        'format': _normalizeFormat(selectedFormatBeforeSubmit),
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

      if (!mounted) return;

      if (res.statusCode == 200 || res.statusCode == 201) {
        await _loadAvailableTimesForDate(selectedDate);
        setState(() {
          selectedTime = null;
          selectedIssues.clear();
        });

        if (!mounted) return;
        final niceDate = DateFormat('dd MMMM yyyy', 'kk').format(selectedDate);

        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Жазылу расталды'),
            content: Text(
              '${_formatKk[selectedFormatBeforeSubmit] ?? selectedFormatBeforeSubmit} кеңес беру $niceDate күні, $selectedTimeBeforeSubmit уақытқа жоспарланды.\n\nЕске салуды алдын ала жібереміз.',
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
        showAppToast(
          context,
          title: 'Авторизация жоқ',
          message: 'Қайта кіріңіз',
          type: AppToastType.error,
        );
      } else if (res.statusCode == 409) {
        showAppToast(
          context,
          title: 'Бұл уақыт бос емес',
          message: 'Басқа уақыт таңдаңыз',
          type: AppToastType.info,
        );
        await _loadAvailableTimesForDate(selectedDate);
      } else {
        throw Exception('API қатесі: ${res.statusCode}. ${res.body}');
      }
    } catch (e) {
      if (mounted) {
        showAppToast(
          context,
          title: 'Жазылу қатесі',
          message: humanizeApiError(e),
          type: AppToastType.error,
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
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
      showAppToast(
        context,
        title: 'Алдымен психологты таңдаңыз',
        type: AppToastType.info,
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
                      backgroundColor: cs.primary.withValues(alpha: 0.12),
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
                                  color: cs.onSurface.withValues(alpha: 0.72))),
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
                        color: cs.onSurface.withValues(alpha: 0.8),
                        height: 1.35)),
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

    final issues = _issueKk.keys.toList();
    final currentSlot = selectedSlot;

    return Scaffold(
      backgroundColor: cs.surface,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Text('Психологқа жазылу', style: sezimTitleStyle(context, size: 24)),
          const SizedBox(height: 6),
          Text(
            'Маманды таңдаңыз, бос уақытты белгілеңіз және кеңес форматын растаңыз.',
            style: TextStyle(
              color: cs.onSurface.withValues(alpha: 0.68),
              fontWeight: FontWeight.w700,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const ChatScreen()),
                  ),
                  icon: const Icon(Icons.chat_bubble_outline),
                  label: const Text('Чаттар'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _loadPsychologists,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Жаңарту'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const _PsySectionTitle(
            icon: Icons.psychology_alt_outlined,
            title: 'Маман таңдаңыз',
          ),
          if (_loadingPsychologists)
            const _PsyLoadingCard(text: 'Психологтар жүктелуде...')
          else if (_psyError != null)
            _PsyInfoCard(
              icon: Icons.error_outline,
              text: _psyError!,
              actionText: 'Қайталау',
              onAction: _loadPsychologists,
            )
          else if (_psychologists.isEmpty)
            const _PsyInfoCard(
              icon: Icons.person_off_outlined,
              text: 'Әзірге психологтар жоқ',
            )
          else
            SizedBox(
              height: 154,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _psychologists.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (context, index) {
                  final p = _psychologists[index];
                  final id = (p['_id'] ?? p['id']).toString();
                  return _PsychologistCard(
                    data: p,
                    selected: id == _psychologistId,
                    onTap: () async {
                      setState(() => _psychologistId = id);
                      await _loadAvailableTimesForDate(selectedDate);
                    },
                    onInfo: () {
                      setState(() => _psychologistId = id);
                      _showPsychologistInfo();
                    },
                  );
                },
              ),
            ),
          const SizedBox(height: 18),
          const _PsySectionTitle(
            icon: Icons.calendar_month_outlined,
            title: 'Күн таңдаңыз',
          ),
          _PsyPanel(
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
          const SizedBox(height: 18),
          const _PsySectionTitle(
            icon: Icons.schedule_outlined,
            title: 'Бос уақыт',
          ),
          if (_loadingSlots)
            const _PsyLoadingCard(text: 'Бос уақыт тексерілуде...')
          else if (_psychologistId == null)
            const _PsyInfoCard(
              icon: Icons.touch_app_outlined,
              text: 'Алдымен психологты таңдаңыз.',
            )
          else if (availableSlots.isEmpty)
            const _PsyInfoCard(
              icon: Icons.event_busy_outlined,
              text: 'Бұл күнге бос уақыт жоқ. Басқа күн таңдаңыз.',
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: availableSlots.map((slot) {
                final slotFormat = _formatUiFromApi(slot.format);
                final isSelected =
                    selectedTime == slot.start && selectedFormat == slotFormat;
                return ChoiceChip(
                  label:
                      Text('${slot.label} · ${_formatApiLabel(slot.format)}'),
                  avatar: Icon(_formatIcon(slot.format), size: 18),
                  selected: isSelected,
                  onSelected: (_) {
                    setState(() {
                      selectedTime = slot.start;
                      selectedFormat = slotFormat;
                    });
                  },
                );
              }).toList(),
            ),
          const SizedBox(height: 18),
          const _PsySectionTitle(
            icon: Icons.video_camera_front_outlined,
            title: 'Кеңес беру форматы',
          ),
          _PsyInfoCard(
            icon: currentSlot == null
                ? Icons.touch_app_outlined
                : _formatIcon(currentSlot.format),
            text: currentSlot == null
                ? 'Формат бос уақытпен бірге таңдалады.'
                : '${currentSlot.label} уақытына ${_formatApiLabel(currentSlot.format).toLowerCase()} кеңес қолжетімді.',
          ),
          const SizedBox(height: 18),
          const _PsySectionTitle(
            icon: Icons.favorite_border,
            title: 'Не мазалайды?',
          ),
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
          FilledButton.icon(
            onPressed: _isSending ? null : _makeAppointment,
            icon: _isSending
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.check_circle_outline),
            label: Text(_isSending ? 'Жіберілуде...' : 'Жазылу'),
            style: FilledButton.styleFrom(
              minimumSize: const Size(double.infinity, 54),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PsySectionTitle extends StatelessWidget {
  final IconData icon;
  final String title;

  const _PsySectionTitle({
    required this.icon,
    required this.title,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 19, color: cs.primary),
          const SizedBox(width: 8),
          Text(
            title,
            style: TextStyle(
              color: cs.onSurface,
              fontWeight: FontWeight.w900,
              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }
}

class _PsyPanel extends StatelessWidget {
  final Widget child;

  const _PsyPanel({required this.child});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.55)),
      ),
      padding: const EdgeInsets.all(8),
      child: child,
    );
  }
}

class _PsyLoadingCard extends StatelessWidget {
  final String text;

  const _PsyLoadingCard({required this.text});

  @override
  Widget build(BuildContext context) {
    return _PsyPanel(
      child: Row(
        children: [
          const SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 12),
          Text(text, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _PsyInfoCard extends StatelessWidget {
  final IconData icon;
  final String text;
  final String? actionText;
  final VoidCallback? onAction;

  const _PsyInfoCard({
    required this.icon,
    required this.text,
    this.actionText,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return _PsyPanel(
      child: Row(
        children: [
          Icon(icon, color: cs.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: cs.onSurface.withValues(alpha: 0.78),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (actionText != null && onAction != null)
            TextButton(onPressed: onAction, child: Text(actionText!)),
        ],
      ),
    );
  }
}

class _PsychologistCard extends StatelessWidget {
  final Map<String, dynamic> data;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onInfo;

  const _PsychologistCard({
    required this.data,
    required this.selected,
    required this.onTap,
    required this.onInfo,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final name = (data['name'] ?? 'Психолог').toString();
    final specialty = (data['specialty'] ?? 'Психологиялық кеңес').toString();
    final city = (data['city'] ?? 'Қала көрсетілмеген').toString();
    final avatar = (data['avatarUrl'] ?? '').toString();
    final years = (data['experienceYears'] ?? 0).toString();

    return SizedBox(
      width: 246,
      child: Material(
        color: selected ? cs.primaryContainer : cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: selected
                    ? cs.primary.withValues(alpha: 0.7)
                    : cs.outlineVariant.withValues(alpha: 0.55),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: cs.primary.withValues(alpha: 0.12),
                      backgroundImage:
                          avatar.isNotEmpty ? NetworkImage(avatar) : null,
                      child: avatar.isEmpty
                          ? Icon(Icons.person, color: cs.primary)
                          : null,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '$city • $years жыл',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: cs.onSurface.withValues(alpha: 0.62),
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  specialty,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: cs.onSurface.withValues(alpha: 0.78),
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Spacer(),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: onInfo,
                    icon: const Icon(Icons.info_outline, size: 18),
                    label: const Text('Ақпарат'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
