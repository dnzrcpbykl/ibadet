import 'package:flutter/material.dart';

import 'alerts.dart';
import 'model.dart';
import 'planner.dart';
import 'quran.dart';
import 'ui.dart';

class DailyPlanPage extends StatelessWidget {
  const DailyPlanPage(this.state, this.alerts, {super.key});

  final AppState state;
  final Alerts alerts;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) {
      final now = state.now;
      final beginning = addDays(now, 1 - now.weekday);
      final days = List.generate(7, (index) => addDays(beginning, index));
      final prayerCount = state.prayersOn(now);
      final pages = state.pagesOn(now);
      final goal = state.number('readingGoal', 1).clamp(1, 604);
      final reminder = state.string('readingReminder');
      final totals = days.where(
        (day) => dateKey(day).compareTo(dateKey(now)) <= 0,
      );
      final weeklyPages = totals.fold(
        0,
        (sum, day) => sum + state.pagesOn(day),
      );
      final weeklyPrayers = totals.fold(
        0,
        (sum, day) => sum + state.prayersOn(day),
      );
      final reading = state.map('reading');

      return DetailPage(
        title: 'Günlük planım',
        children: [
          FeatureBanner(
            icon: Icons.today_outlined,
            title: dateLabel(now),
            subtitle: 'Namaz kayıtların ve seçtiğin Kur’an okuma hedefi',
          ),
          const Section('Bugünkü adımlar'),
          Surface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _progress(
                  context,
                  'Namaz kaydı',
                  prayerCount,
                  trackedPrayers.length,
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => openPage(context, PrayerJournal(state)),
                    icon: const Icon(Icons.edit_note_rounded),
                    label: const Text('Namaz günlüğünü aç'),
                  ),
                ),
                const Divider(height: 20),
                _progress(context, 'Kur’an okuma', pages, goal),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    TextButton.icon(
                      onPressed: () => state.putNumber(
                        'reading-${dateKey(now)}',
                        state.pagesOn(now) + 1,
                      ),
                      icon: const Icon(Icons.add),
                      label: const Text('Bir sayfa ekle'),
                    ),
                    TextButton(
                      onPressed: () => openPage(context, ReadingPlan(state)),
                      child: const Text('Hedefi düzenle'),
                    ),
                  ],
                ),
                if (reading['surah'] != null)
                  FilledButton.tonalIcon(
                    onPressed: () => openPage(
                      context,
                      QuranReader(
                        state,
                        reading['surah'] as int,
                        start: reading['verse'] as int,
                      ),
                    ),
                    icon: const Icon(Icons.menu_book_outlined),
                    label: const Text('Kaldığın yerden devam et'),
                  ),
              ],
            ),
          ),
          const Section('Bu hafta'),
          Surface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '$weeklyPrayers namaz kaydı  ·  $weeklyPages sayfa',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                for (final day in days)
                  if (dateKey(day).compareTo(dateKey(now)) <= 0)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${day.day} ${weekdays[day.weekday - 1]}',
                            ),
                          ),
                          Text(
                            '${state.prayersOn(day)}/5 vakit · ${state.pagesOn(day)} sayfa',
                            style: const TextStyle(color: muted),
                          ),
                        ],
                      ),
                    ),
              ],
            ),
          ),
          const Section('Hatırlatma'),
          Surface(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ActionTile(
                  icon: Icons.notifications_none_rounded,
                  title: 'Günlük Kur’an hatırlatıcısı',
                  subtitle: reminder.isEmpty
                      ? 'Bir saat seç'
                      : 'Her gün $reminder',
                  onTap: () => _setReminder(context, reminder),
                  tint: lilac,
                  iconColor: iris,
                ),
                if (reminder.isNotEmpty)
                  TextButton(
                    onPressed: () async {
                      await state.putText('readingReminder', '');
                      if (context.mounted) {
                        await syncAlerts(context, state, alerts);
                      }
                    },
                    child: const Text('Hatırlatıcıyı kapat'),
                  ),
              ],
            ),
          ),
        ],
      );
    },
  );

  Widget _progress(
    BuildContext context,
    String title,
    int value,
    int target,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Expanded(
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
          Text(
            '$value / $target',
            style: const TextStyle(color: pine, fontWeight: FontWeight.w800),
          ),
        ],
      ),
      const SizedBox(height: 8),
      LinearProgressIndicator(
        value: (value / target).clamp(0.0, 1.0),
        minHeight: 7,
        borderRadius: BorderRadius.circular(10),
        semanticsLabel: title,
      ),
    ],
  );

  Future<void> _setReminder(BuildContext context, String clock) async {
    final existing = localTime(DateTime.now(), clock);
    final chosen = await showTimePicker(
      context: context,
      initialTime: existing == null
          ? const TimeOfDay(hour: 20, minute: 0)
          : TimeOfDay.fromDateTime(existing),
    );
    if (chosen == null || !context.mounted) return;
    try {
      if (!await alerts.request()) {
        if (context.mounted) notice(context, 'Bildirim izni verilmedi.');
        return;
      }
      await state.putText(
        'readingReminder',
        clockText(DateTime(2000, 1, 1, chosen.hour, chosen.minute)),
      );
      if (context.mounted) await syncAlerts(context, state, alerts);
    } catch (_) {
      if (context.mounted) {
        notice(context, 'Okuma hatırlatıcısı kaydedilemedi.');
      }
    }
  }
}
