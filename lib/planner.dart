import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import 'alerts.dart';
import 'dini_takvim.dart';
import 'model.dart';
import 'ui.dart';

Future<void> syncAlerts(
  BuildContext context,
  AppState state,
  Alerts alerts,
) async {
  try {
    await alerts.sync(state);
  } catch (_) {
    if (context.mounted) {
      notice(context, 'Telefon bildirimleri güncellenemedi.');
    }
  }
}

Future<void> fastSheet(
  BuildContext context,
  AppState state,
  Alerts alerts,
  DateTime day,
) async {
  final key = dateKey(day);
  final future = key.compareTo(dateKey(state.now)) > 0;
  final selection = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 8),
            child: Text(
              dateLabel(day),
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          for (final entry in fastLabels.entries)
            if (!future || entry.key == 'planned')
              ListTile(
                title: Text(entry.value),
                leading: const Icon(Icons.nights_stay_outlined),
                trailing: state.fasts[key] == entry.key
                    ? const Icon(Icons.check)
                    : null,
                onTap: () => Navigator.pop(context, entry.key),
              ),
          if (state.fasts.containsKey(key))
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded),
              title: const Text('Kaydı kaldır'),
              onTap: () => Navigator.pop(context, ''),
            ),
        ],
      ),
    ),
  );
  if (selection == null) return;
  await state.setFast(day, selection);
  if (context.mounted) await syncAlerts(context, state, alerts);
}

class Planner extends StatefulWidget {
  const Planner(this.state, this.alerts, {super.key});
  final AppState state;
  final Alerts alerts;
  @override
  State<Planner> createState() => _PlannerState();
}

class _PlannerState extends State<Planner> {
  late DateTime selected = widget.state.now;
  late DateTime month = DateTime(selected.year, selected.month);
  Future<List<PrayerDay>>? _days;
  String _address = '';
  int _method = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  void _load() {
    _address = widget.state.address;
    _method = widget.state.method;
    _days = widget.state.month(month);
  }

  void move(int direction) => setState(() {
    month = DateTime(month.year, month.month + direction);
    selected = month;
    _load();
  });

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.state,
    builder: (context, _) {
      final state = widget.state;
      if (_address != state.address || _method != state.method) _load();
      return FutureBuilder<List<PrayerDay>>(
        future: _days,
        builder: (context, snapshot) {
          final date = dateKey(selected);
          final fasting = state.fasts;
          final day = state.day(selected);
          final isLocal = isTurkiye(state.country);
          final event = state.religiousDay(selected);
          final ramadan = state.ramadan(selected, day);
          final first = month.weekday - 1;
          final count = DateTime(month.year, month.month + 1, 0).day;
          return PageList(
            children: [
              Surface(
                child: Column(
                  children: [
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Önceki ay',
                          icon: const Icon(Icons.chevron_left),
                          onPressed: () => move(-1),
                        ),
                        Expanded(
                          child: Text(
                            '${months[month.month - 1]} ${month.year}',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Sonraki ay',
                          icon: const Icon(Icons.chevron_right),
                          onPressed: () => move(1),
                        ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: Row(
                        children: [
                          for (final weekday in [
                            'Pt',
                            'Sa',
                            'Ça',
                            'Pe',
                            'Cu',
                            'Ct',
                            'Pa',
                          ])
                            Expanded(
                              child: Text(
                                weekday,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: muted,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 7,
                            mainAxisExtent: 45,
                          ),
                      itemCount: first + count,
                      itemBuilder: (context, index) {
                        if (index < first) return const SizedBox();
                        final value = DateTime(
                          month.year,
                          month.month,
                          index - first + 1,
                        );
                        final key = dateKey(value);
                        final active = key == date;
                        final status = fasting[key] as String?;
                        final event = isLocal && specialDays.containsKey(key);
                        final fill = switch (status) {
                          'kept' || 'optional' => mint,
                          'missed' => sand,
                          'makeup' => lilac,
                          _ =>
                            event
                                ? const Color(0xfffff4df)
                                : Colors.transparent,
                        };
                        final marker = switch (status) {
                          'kept' || 'optional' => Icons.check_rounded,
                          'missed' => Icons.remove_rounded,
                          'makeup' => Icons.replay_rounded,
                          'planned' => Icons.event_outlined,
                          _ => event ? Icons.circle : null,
                        };
                        return Semantics(
                          selected: active,
                          button: true,
                          label: [
                            dateLabel(value),
                            ?fastLabels[status],
                          ].join(', '),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(13),
                            onTap: () => setState(() => selected = value),
                            child: Container(
                              margin: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                color: active ? pine : fill,
                                borderRadius: BorderRadius.circular(12),
                                border: status == 'planned' && !active
                                    ? Border.all(color: const Color(0xffb5c8b9))
                                    : null,
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    '${value.day}',
                                    style: TextStyle(
                                      color: active ? Colors.white : ink,
                                      fontWeight: key == dateKey(state.now)
                                          ? FontWeight.w800
                                          : FontWeight.w500,
                                    ),
                                  ),
                                  if (marker != null)
                                    Icon(
                                      marker,
                                      size: marker == Icons.circle ? 5 : 12,
                                      color: active ? gold : pine,
                                    ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 8),
                    const Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 12,
                      runSpacing: 5,
                      children: [
                        _CalendarKey(Icons.check_rounded, 'Tutuldu', mint),
                        _CalendarKey(Icons.remove_rounded, 'Tutulamadı', sand),
                        _CalendarKey(Icons.replay_rounded, 'Kaza', lilac),
                      ],
                    ),
                  ],
                ),
              ),
              if (snapshot.connectionState == ConnectionState.waiting)
                const LinearProgressIndicator(),
              Section(
                dateLabel(selected),
                action: ramadan
                    ? const Text(
                        'Ramazan',
                        style: TextStyle(
                          color: clay,
                          fontWeight: FontWeight.w800,
                        ),
                      )
                    : null,
              ),
              Surface(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (event != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          event,
                          style: const TextStyle(
                            color: pine,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    if (day != null) ...[
                      if (!isLocal) Text(day.hijriLabel),
                      Text(
                        'İmsak ${day.timing['Fajr']}  ·  İftar ${day.timing['Maghrib']}',
                      ),
                    ] else if (snapshot.hasError)
                      const Text('Bu ayın vakitleri alınamadı.'),
                    const SizedBox(height: 10),
                    FilledButton.tonalIcon(
                      onPressed: () =>
                          fastSheet(context, state, widget.alerts, selected),
                      icon: const Icon(Icons.edit_calendar_outlined),
                      label: Text(
                        fastLabels[fasting[date]] ?? 'Oruç durumunu işaretle',
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _reminder(context, event),
                      icon: const Icon(Icons.notifications_none),
                      label: const Text('Hatırlatıcı ekle'),
                    ),
                    if (event != null)
                      TextButton(
                        onPressed: () => _export(context, event),
                        child: const Text('Takvim dosyası paylaş'),
                      ),
                  ],
                ),
              ),
              if (isLocal) ...[
                const Section('Bu ayın dinî günleri'),
                Surface(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (final item in specialDays.entries)
                        if (item.key.startsWith(dateKey(month).substring(0, 7)))
                          ListTile(
                            title: Text(item.value),
                            trailing: Text(item.key.substring(8)),
                            onTap: () => setState(
                              () => selected = DateTime.parse(item.key),
                            ),
                          ),
                      ListTile(
                        leading: const Icon(Icons.open_in_new),
                        title: const Text('Diyanet dinî günler takvimi'),
                        onTap: () =>
                            external(context, Uri.parse(calendarSource)),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      );
    },
  );

  Future<void> _reminder(BuildContext context, String? title) async {
    final messenger = ScaffoldMessenger.of(context);
    final selectedDate = selected;
    final time = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 18, minute: 0),
    );
    if (time == null || !context.mounted) return;
    final name = await askText(
      context,
      'Hatırlatıcı',
      initial: title ?? '',
      label: 'Başlık',
    );
    if (name == null || name.isEmpty || !context.mounted) return;
    final now = DateTime.now();
    final at = DateTime(
      selectedDate.year,
      selectedDate.month,
      selectedDate.day,
      time.hour,
      time.minute,
    );
    if (!at.isAfter(now)) return notice(context, 'Gelecekte bir zaman seç.');
    try {
      if (!await widget.alerts.request()) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Bildirim izni verilmedi.')),
        );
        return;
      }
      final saved = widget.state.map('reminders');
      saved['${at.toIso8601String()}-${now.microsecondsSinceEpoch}'] = {
        'at': at.toUtc().toIso8601String(),
        'title': name,
      };
      await widget.state.putMap('reminders', saved);
      await widget.alerts.sync(widget.state);
      messenger.showSnackBar(
        const SnackBar(content: Text('Hatırlatıcı kaydedildi.')),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Hatırlatıcı planlanamadı.')),
      );
    }
  }

  Future<void> _export(BuildContext context, String title) async {
    final date = dateKey(selected).replaceAll('-', '');
    final next = dateKey(addDays(selected, 1)).replaceAll('-', '');
    final stamp = DateTime.now()
        .toUtc()
        .toIso8601String()
        .split('.')
        .first
        .replaceAll('-', '')
        .replaceAll(':', '');
    final data = [
      'BEGIN:VCALENDAR',
      'VERSION:2.0',
      'PRODID:-//Ibadet//Dini Takvim//TR',
      'BEGIN:VEVENT',
      'UID:dinigun-$date@ibadet.local',
      'DTSTAMP:${stamp}Z',
      'DTSTART;VALUE=DATE:$date',
      'DTEND;VALUE=DATE:$next',
      'SUMMARY:$title',
      'END:VEVENT',
      'END:VCALENDAR',
      '',
    ].join('\r\n');
    final box = context.findRenderObject() as RenderBox?;
    final origin = box != null && box.hasSize
        ? box.localToGlobal(Offset.zero) & box.size
        : null;
    try {
      await Share.shareXFiles(
        [
          XFile.fromData(
            Uint8List.fromList(utf8.encode(data)),
            mimeType: 'text/calendar',
          ),
        ],
        fileNameOverrides: ['dini-gun.ics'],
        sharePositionOrigin: origin,
      );
    } catch (_) {
      if (context.mounted) notice(context, 'Takvim dosyası paylaşılamadı.');
    }
  }
}

class _CalendarKey extends StatelessWidget {
  const _CalendarKey(this.icon, this.label, this.color);
  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(5),
          color: color,
        ),
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: Icon(icon, size: 12, color: pine),
        ),
      ),
      const SizedBox(width: 4),
      Text(
        label,
        style: const TextStyle(
          color: muted,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    ],
  );
}

class FastHistory extends StatelessWidget {
  const FastHistory(this.state, this.alerts, {super.key});
  final AppState state;
  final Alerts alerts;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) {
      final entries = state.fasts.entries.toList()
        ..sort((a, b) => b.key.compareTo(a.key));
      return DetailPage(
        title: 'Oruç günlüğü',
        children: [
          Surface(
            tint: const Color(0xfffff6e6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${state.fastingDebt} gün',
                        style: Theme.of(context).textTheme.displaySmall
                            ?.copyWith(
                              color: clay,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ),
                    const Icon(
                      Icons.nights_stay_outlined,
                      color: clay,
                      size: 34,
                    ),
                  ],
                ),
                const Text('Kalan kaza orucu'),
                TextButton(
                  onPressed: () async {
                    final input = await askText(
                      context,
                      'Önceki dönemden kalan kaza',
                      label: 'Gün',
                      initial: '${state.number('oldDebt')}',
                      numeric: true,
                    );
                    if (input == null || !context.mounted) return;
                    final value = int.tryParse(input);
                    if (value == null || value < 0 || value > 50000) {
                      return notice(context, 'Geçerli bir gün sayısı gir.');
                    }
                    await state.putNumber('oldDebt', value);
                  },
                  child: const Text('Önceki dönem borcunu düzenle'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () async {
              final now = state.now;
              final date = await showDatePicker(
                context: context,
                firstDate: DateTime(1900),
                lastDate: DateTime(now.year + 5),
                initialDate: now,
              );
              if (date != null && context.mounted) {
                await fastSheet(context, state, alerts, date);
              }
            },
            icon: const Icon(Icons.add),
            label: const Text('Gün ekle'),
          ),
          const Section('Kayıtlar'),
          if (entries.isEmpty)
            const Surface(child: Text('Henüz bir gün işaretlemedin.')),
          for (final entry in entries)
            ListTile(
              leading: Icon(switch (entry.value) {
                'missed' => Icons.remove_circle_outline,
                'makeup' => Icons.replay_rounded,
                'planned' => Icons.event_outlined,
                _ => Icons.check_circle_outline,
              }, color: entry.value == 'missed' ? clay : pine),
              title: Text(dateLabel(DateTime.parse(entry.key))),
              subtitle: Text(
                [
                  fastLabels[entry.value] ?? '',
                  if (state.fastNotes[entry.key] case final String note) note,
                ].join(' · '),
              ),
              onTap: () =>
                  fastSheet(context, state, alerts, DateTime.parse(entry.key)),
              trailing: IconButton(
                tooltip: 'Gün notu',
                icon: const Icon(Icons.edit_note),
                onPressed: () async {
                  final input = await askText(
                    context,
                    'Oruç notu',
                    multiline: true,
                    initial: state.fastNotes[entry.key] as String? ?? '',
                  );
                  if (input == null) return;
                  final notes = state.fastNotes;
                  if (input.isEmpty) {
                    notes.remove(entry.key);
                  } else {
                    notes[entry.key] = input;
                  }
                  await state.putMap('fastNotes', notes);
                },
              ),
            ),
        ],
      );
    },
  );
}

class PrayerJournal extends StatefulWidget {
  const PrayerJournal(this.state, {super.key});
  final AppState state;
  @override
  State<PrayerJournal> createState() => _PrayerJournalState();
}

class _PrayerJournalState extends State<PrayerJournal> {
  late DateTime selected = widget.state.now;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.state,
    builder: (context, _) {
      final state = widget.state;
      final key = dateKey(selected);
      final journal = state.list('prayer-$key');
      return DetailPage(
        title: 'Namaz günlüğü',
        children: [
          OutlinedButton.icon(
            onPressed: () async {
              final value = await showDatePicker(
                context: context,
                initialDate: selected,
                firstDate: DateTime(1900),
                lastDate: state.now,
              );
              if (value != null && mounted) setState(() => selected = value);
            },
            icon: const Icon(Icons.calendar_today_outlined),
            label: Text(dateLabel(selected)),
          ),
          Surface(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final prayer in trackedPrayers)
                  CheckboxListTile(
                    title: Text(prayers[prayer]!),
                    value: journal.contains(prayer),
                    onChanged: (_) => state.toggle('prayer-$key', prayer),
                  ),
              ],
            ),
          ),
          const Section('Kaza namazı'),
          Surface(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final prayer in trackedPrayers)
                  ListTile(
                    title: Text(prayers[prayer]!),
                    subtitle: Text('${state.number('qada-$prayer')} kayıt'),
                    trailing: Wrap(
                      children: [
                        IconButton(
                          tooltip: 'Bir kaza tamamla',
                          icon: const Icon(Icons.remove_circle_outline),
                          onPressed: state.number('qada-$prayer') == 0
                              ? null
                              : () => state.putNumber(
                                  'qada-$prayer',
                                  state.number('qada-$prayer') - 1,
                                ),
                        ),
                        IconButton(
                          tooltip: 'Bir kaza ekle',
                          icon: const Icon(Icons.add_circle_outline),
                          onPressed: () => state.putNumber(
                            'qada-$prayer',
                            state.number('qada-$prayer') + 1,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      );
    },
  );
}
