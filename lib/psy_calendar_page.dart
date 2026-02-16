import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';

class PsyCalendarPage extends StatefulWidget {
  const PsyCalendarPage({super.key});

  @override
  State<PsyCalendarPage> createState() => _PsyCalendarPageState();
}

class _PsyCalendarPageState extends State<PsyCalendarPage> {
  DateTime _focusedDay = DateTime.now();
  DateTime _selectedDay = DateTime.now();

  // временно локально, потом заменим на API
  final Map<String, List<_Slot>> _slotsByDate = {};

  String _key(DateTime d) =>
      "${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}";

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
                    TextStyle(color: cs.onSurface.withOpacity(0.35)),
                defaultTextStyle: TextStyle(color: cs.onSurface),
                todayDecoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(99),
                  color: cs.primary.withOpacity(0.16),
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
                // TODO: тут дергаем API GET /api/availability?date=...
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
            onPressed: () => _openAddSlotDialog(context),
          ),
        ),
        const SizedBox(height: 12),
        if (slots.isEmpty)
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE4E7EC)),
            ),
            child: Text(
              "Бұл күнге бос уақыт жоқ",
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: cs.onSurface.withOpacity(0.72),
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
                    onPressed: s.isBooked
                        ? null
                        : () {
                            setState(() {
                              slots.removeAt(i);
                              _slotsByDate[key] = slots;
                            });
                            // TODO: API DELETE /api/availability/:id
                          },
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
    String end = "09:30";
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
              value: format,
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
              final key = _key(_selectedDay);
              final list = _slotsByDate[key] ?? [];
              list.add(_Slot(
                  start: start, end: end, format: format, isBooked: false));
              setState(() => _slotsByDate[key] = list);

              // TODO: API POST /api/availability (date,start,end,format)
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
  final String start;
  final String end;
  final String format;
  final bool isBooked;

  _Slot({
    required this.start,
    required this.end,
    required this.format,
    required this.isBooked,
  });
}
