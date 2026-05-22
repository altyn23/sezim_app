import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:table_calendar/table_calendar.dart';

import 'config.dart';

class PsyCalendarPage extends StatefulWidget {
  const PsyCalendarPage({super.key});

  @override
  State<PsyCalendarPage> createState() => _PsyCalendarPageState();
}

class _PsyCalendarPageState extends State<PsyCalendarPage> {
  final _storage = const FlutterSecureStorage();
  DateTime _focusedDay = DateTime.now();
  DateTime _selectedDay = DateTime.now();

  final Map<String, List<_Slot>> _slotsByDate = {};
  bool _loading = false;
  bool _saving = false;

  String _key(DateTime d) =>
      "${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}";

  @override
  void initState() {
    super.initState();
    _loadSlots();
  }

  Future<String> _token() async =>
      (await _storage.read(key: 'auth_token')) ?? '';

  Future<void> _loadSlots() async {
    final token = await _token();
    if (token.isEmpty) return;

    setState(() => _loading = true);
    try {
      final dateKey = _key(_selectedDay);
      final res = await http.get(
        Uri.parse(
          '${AppConfig.apiBaseUrl}/api/appointment/availability/my?date=$dateKey',
        ),
        headers: {'Authorization': 'Bearer $token'},
      );

      if (!mounted) return;
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final items = (data['items'] as List?) ?? [];
        final slots = items.map((raw) {
          final item = (raw as Map).cast<String, dynamic>();
          return _Slot(
            id: (item['_id'] ?? item['id']).toString(),
            start: (item['start'] ?? '').toString(),
            end: (item['end'] ?? '').toString(),
            format: (item['format'] ?? 'online').toString(),
            isBooked: false,
          );
        }).toList();
        setState(() => _slotsByDate[dateKey] = slots);
      } else {
        _showMessage('Бос уақыт жүктелмеді (${res.statusCode})');
      }
    } catch (_) {
      if (mounted) _showMessage('Серверге қосылу қатесі');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _createSlot({
    required String start,
    required String end,
    required String format,
  }) async {
    final token = await _token();
    if (token.isEmpty) {
      _showMessage('Авторизация жоқ. Қайта кіріңіз.');
      return;
    }

    setState(() => _saving = true);
    try {
      final res = await http.post(
        Uri.parse('${AppConfig.apiBaseUrl}/api/appointment/availability'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'dateKey': _key(_selectedDay),
          'start': start,
          'end': end,
          'format': format,
        }),
      );

      if (res.statusCode == 201 || res.statusCode == 200) {
        await _loadSlots();
      } else {
        _showMessage('Сақтау қатесі (${res.statusCode})');
      }
    } catch (_) {
      _showMessage('Серверге қосылу қатесі');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _deleteSlot(_Slot slot) async {
    if (slot.id.isEmpty) return;

    final token = await _token();
    if (token.isEmpty) {
      _showMessage('Авторизация жоқ. Қайта кіріңіз.');
      return;
    }

    try {
      final res = await http.delete(
        Uri.parse(
          '${AppConfig.apiBaseUrl}/api/appointment/availability/${slot.id}',
        ),
        headers: {'Authorization': 'Bearer $token'},
      );

      if (res.statusCode == 200) {
        await _loadSlots();
      } else {
        _showMessage('Өшіру қатесі (${res.statusCode})');
      }
    } catch (_) {
      _showMessage('Серверге қосылу қатесі');
    }
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final key = _key(_selectedDay);
    final slots = _slotsByDate[key] ?? [];
    final cs = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          margin: EdgeInsets.zero,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: TableCalendar(
              firstDay: DateTime.utc(2020, 1, 1),
              lastDay: DateTime.utc(2035, 12, 31),
              focusedDay: _focusedDay,
              selectedDayPredicate: (day) => isSameDay(day, _selectedDay),
              calendarStyle: CalendarStyle(
                outsideTextStyle:
                    TextStyle(color: cs.onSurface.withValues(alpha: 0.35)),
                defaultTextStyle: TextStyle(color: cs.onSurface),
                todayDecoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(99),
                  color: cs.primary.withValues(alpha: 0.16),
                ),
                selectedDecoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(99),
                  color: cs.primary,
                ),
                selectedTextStyle: TextStyle(color: cs.onPrimary),
              ),
              headerStyle: HeaderStyle(
                titleCentered: false,
                formatButtonVisible: false,
                titleTextStyle: TextStyle(
                  color: cs.onSurface,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              onDaySelected: (selected, focused) {
                setState(() {
                  _selectedDay = selected;
                  _focusedDay = focused;
                });
                _loadSlots();
              },
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            icon: const Icon(Icons.add),
            label: const Text("Бос уақыт қосу"),
            onPressed: _saving ? null : () => _openAddSlotDialog(context),
          ),
        ),
        const SizedBox(height: 12),
        if (_loading)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(18),
              child: CircularProgressIndicator(),
            ),
          )
        else if (slots.isEmpty)
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: cs.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: cs.outlineVariant),
            ),
            child: Text(
              "Бұл күнге бос уақыт жоқ",
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: cs.onSurface.withValues(alpha: 0.72),
                  fontWeight: FontWeight.w600),
            ),
          )
        else
          ...List.generate(slots.length, (i) {
            final s = slots[i];
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                margin: EdgeInsets.zero,
                child: ListTile(
                  title: Text("${s.start} - ${s.end} • ${s.format}"),
                  subtitle: Text(s.isBooked ? "Бронь қойылған" : "Бос"),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: s.isBooked ? null : () => _deleteSlot(s),
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }

  Future<void> _openAddSlotDialog(BuildContext context) async {
    String start = "09:00";
    String end = "10:00";
    String format = "online";

    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Бос уақыт қосу"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _timeField(
              label: "Басталуы (HH:mm)",
              initial: start,
              onChanged: (v) => start = v,
            ),
            _timeField(
              label: "Аяқталуы (HH:mm)",
              initial: end,
              onChanged: (v) => end = v,
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: format,
              items: const [
                DropdownMenuItem(value: "online", child: Text("Online")),
                DropdownMenuItem(value: "offline", child: Text("Offline")),
              ],
              onChanged: (v) => format = v ?? "online",
              decoration: const InputDecoration(labelText: "Формат"),
            )
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Жабу")),
          ElevatedButton(
            onPressed: () {
              _createSlot(start: start, end: end, format: format);
              Navigator.pop(context);
            },
            child: const Text("Сақтау"),
          ),
        ],
      ),
    );
  }

  Widget _timeField({
    required String label,
    required String initial,
    required ValueChanged<String> onChanged,
  }) {
    return TextFormField(
      initialValue: initial,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      onChanged: onChanged,
    );
  }
}

class _Slot {
  final String id;
  final String start;
  final String end;
  final String format;
  final bool isBooked;

  _Slot({
    required this.id,
    required this.start,
    required this.end,
    required this.format,
    required this.isBooked,
  });
}
