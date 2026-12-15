import 'dart:async';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'alerts.dart';
import 'content.dart';
import 'model.dart';
import 'planner.dart';
import 'quran.dart';
import 'ui.dart';

class QiblaPage extends StatelessWidget {
  const QiblaPage(this.state, {super.key});
  final AppState state;
  @override
  Widget build(BuildContext context) {
    final bearing = state.day(state.now)?.qibla;
    return DetailPage(
      title: 'Kıble',
      children: [
        if (bearing == null)
          const Surface(
            child: Text(
              'Kıble açısı için önce seçili konumun vakitlerini yükle.',
            ),
          )
        else
          Surface(
            child: StreamBuilder<CompassEvent>(
              stream: FlutterCompass.events,
              builder: (context, snapshot) {
                final heading = snapshot.data?.heading;
                final angle = bearing - (heading ?? 0);
                return Column(
                  children: [
                    Text(
                      '${bearing.toStringAsFixed(0)}°',
                      style: Theme.of(context).textTheme.displayMedium,
                    ),
                    const Text('Kuzeye göre kıble açısı'),
                    const SizedBox(height: 18),
                    Semantics(
                      label: heading == null
                          ? 'Kuzeye göre sabit yön'
                          : 'Telefon yönüne göre kıble',
                      child: SizedBox(
                        height: 206,
                        width: 206,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: mint,
                            shape: BoxShape.circle,
                            border: Border.all(color: line),
                          ),
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              const Positioned(
                                top: 12,
                                child: Text(
                                  '↑',
                                  style: TextStyle(color: muted, fontSize: 22),
                                ),
                              ),
                              Transform.rotate(
                                angle: angle * math.pi / 180,
                                child: const Icon(
                                  Icons.navigation_rounded,
                                  size: 90,
                                  color: pine,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 15),
                    Text(
                      heading == null
                          ? 'Pusula verisi yok. Ok, kuzeye göre sabit açıyı gösteriyor.'
                          : 'Telefonu düz tut. Metal ve manyetik cisimlerden uzaklaş.',
                      textAlign: TextAlign.center,
                    ),
                  ],
                );
              },
            ),
          ),
      ],
    );
  }
}

class ZikrPage extends StatelessWidget {
  const ZikrPage(this.state, {super.key});
  final AppState state;
  static const phrases = [
    'Sübhanallah',
    'Elhamdülillah',
    'Allahu ekber',
    'Estağfirullah',
  ];
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) {
      final phrase = state.string('zikr', phrases.first);
      final key = 'zikr:$phrase';
      final count = state.number(key);
      return DetailPage(
        title: 'Zikirmatik',
        children: [
          Surface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: phrase,
                  decoration: const InputDecoration(labelText: 'Zikir'),
                  items: [
                    for (final item in phrases)
                      DropdownMenuItem(value: item, child: Text(item)),
                  ],
                  onChanged: (value) {
                    if (value != null) state.putText('zikr', value);
                  },
                ),
                const SizedBox(height: 20),
                Text(
                  '$count',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.displayLarge,
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () => state.putNumber(key, state.number(key) + 1),
                  icon: const Icon(Icons.add),
                  label: const Text('Bir artır'),
                ),
                TextButton(
                  onPressed: count == 0 ? null : () => state.putNumber(key, 0),
                  child: const Text('Sayacı sıfırla'),
                ),
              ],
            ),
          ),
        ],
      );
    },
  );
}

class DuaPage extends StatefulWidget {
  const DuaPage(this.state, {super.key});
  final AppState state;
  @override
  State<DuaPage> createState() => _DuaPageState();
}

class _DuaPageState extends State<DuaPage> {
  String category = 'Tümü';
  Dua? _activeDua;
  Completer<void>? _stop;

  void _stopPlayback() {
    final stop = _stop;
    if (stop != null && !stop.isCompleted) stop.complete();
  }

  Future<List<Map<String, dynamic>>> _recordings(Dua dua) async {
    final last = dua.lastVerse;
    final path = last == null
        ? 'ayah/${dua.surah}:${dua.verse}'
        : 'surah/${dua.surah}';
    final data =
        await widget.state.fetch(
              'recitation:$path',
              Uri.parse('https://api.alquran.cloud/v1/$path/ar.alafasy'),
            )
            as Map<String, dynamic>;
    if (last == null) return [data];
    return (data['ayahs'] as List).cast<Map<String, dynamic>>().sublist(
      dua.verse - 1,
      last,
    );
  }

  Future<void> _playDua(Dua dua) async {
    if (_activeDua != null) {
      _stopPlayback();
      return;
    }
    final stop = Completer<void>();
    final player = AudioPlayer();
    setState(() {
      _stop = stop;
      _activeDua = dua;
    });
    try {
      final recordings = await Future.any([
        _recordings(dua),
        stop.future.then((_) => <Map<String, dynamic>>[]),
      ]);
      await player.setReleaseMode(ReleaseMode.stop);
      for (final recording in recordings) {
        final source = await recitationSource(
          recording['number'] as int,
          recording['audio'] as String,
        );
        if (stop.isCompleted) break;

        final finished = Completer<void>();
        final subscription = player.onPlayerComplete.listen((_) {
          if (!finished.isCompleted) finished.complete();
        });
        try {
          await player.play(source);
          await Future.any([
            finished.future,
            stop.future,
          ]).timeout(const Duration(minutes: 2));
        } finally {
          await subscription.cancel();
        }
      }
    } catch (_) {
      if (!stop.isCompleted && mounted) {
        notice(context, 'Dua sesi oynatılamadı. Bağlantını kontrol et.');
      }
    } finally {
      try {
        await player.dispose();
      } finally {
        if (mounted) {
          setState(() {
            _stop = null;
            _activeDua = null;
          });
        }
      }
    }
  }

  @override
  void dispose() {
    _stopPlayback();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.state,
    builder: (context, _) {
      final state = widget.state;
      return DetailPage(
        title: 'Dualar',
        children: [
          const FeatureBanner(
            icon: Icons.headphones_rounded,
            title: 'Oku veya dinle',
            subtitle: 'Arapça metin, okunuş ve Türkçe anlam',
            tint: sand,
            foreground: clay,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            children: [
              for (final item in [
                'Tümü',
                ...duas.map((dua) => dua.category).toSet(),
              ])
                ChoiceChip(
                  label: Text(item),
                  selected: item == category,
                  onSelected: (_) => setState(() => category = item),
                ),
            ],
          ),
          for (final dua in duas.where(
            (item) => category == 'Tümü' || item.category == category,
          ))
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Surface(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      dua.title,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xfffaf3e6),
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: Text(
                        dua.arabic,
                        textDirection: TextDirection.rtl,
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          fontFamily: 'NotoNaskhArabic',
                          fontSize: 29,
                          height: 1.63,
                          color: pine,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      dua.reading,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      dua.meaning,
                      style: const TextStyle(color: muted, height: 1.5),
                    ),
                    const SizedBox(height: 13),
                    FilledButton.icon(
                      onPressed: _activeDua == null || _activeDua == dua
                          ? () => _playDua(dua)
                          : null,
                      icon: Icon(
                        _activeDua == dua ? Icons.stop : Icons.play_arrow,
                      ),
                      label: Text(_activeDua == dua ? 'Durdur' : 'Duayı dinle'),
                    ),
                    Wrap(
                      children: [
                        TextButton.icon(
                          onPressed: () {
                            _stopPlayback();
                            openPage(
                              context,
                              QuranReader(state, dua.surah, start: dua.verse),
                            );
                          },
                          icon: const Icon(Icons.menu_book_outlined),
                          label: Text('Ayet ${dua.surah}:${dua.verse}'),
                        ),
                        TextButton.icon(
                          onPressed: () => state.toggle('savedDuas', dua.title),
                          icon: Icon(
                            state.list('savedDuas').contains(dua.title)
                                ? Icons.bookmark
                                : Icons.bookmark_outline,
                          ),
                          label: const Text('Dua defterim'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );
}

class PrivateNotes extends StatelessWidget {
  const PrivateNotes(this.state, this.kind, this.title, {super.key});
  final AppState state;
  final String kind;
  final String title;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) {
      final notes = state.map(kind).entries.toList().reversed;
      return DetailPage(
        title: title,
        children: [
          FilledButton.icon(
            onPressed: () => _edit(context),
            icon: const Icon(Icons.add),
            label: const Text('Yeni not'),
          ),
          if (kind == 'duanotes' && state.list('savedDuas').isNotEmpty) ...[
            const Section('Kaydettiğin dualar'),
            for (final item in duas.where(
              (dua) => state.list('savedDuas').contains(dua.title),
            ))
              ListTile(title: Text(item.title), subtitle: Text(item.reading)),
          ],
          const Section('Kişisel notlar'),
          if (notes.isEmpty) const Surface(child: Text('Henüz not eklemedin.')),
          for (final entry in notes)
            ListTile(
              title: Text(entry.value as String),
              onTap: () => _edit(context, entry),
              trailing: IconButton(
                tooltip: 'Notu sil',
                icon: const Icon(Icons.delete_outline),
                onPressed: () =>
                    state.putMap(kind, state.map(kind)..remove(entry.key)),
              ),
            ),
        ],
      );
    },
  );

  Future<void> _edit(
    BuildContext context, [
    MapEntry<String, dynamic>? entry,
  ]) async {
    final text = await askText(
      context,
      title,
      initial: entry?.value as String? ?? '',
      multiline: true,
    );
    if (text == null || text.isEmpty) return;
    await state.putMap(
      kind,
      state.map(kind)..[entry?.key ?? DateTime.now().toIso8601String()] = text,
    );
  }
}

String searchText(String text) => text
    .replaceAll('İ', 'i')
    .toLowerCase()
    .replaceAll('ı', 'i')
    .replaceAll('â', 'a')
    .replaceAll('ü', 'u')
    .replaceAll('ö', 'o')
    .replaceAll('ç', 'c')
    .replaceAll('ş', 's')
    .replaceAll('ğ', 'g')
    .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ');

class Guide extends StatefulWidget {
  const Guide(this.state, this.alerts, {super.key, this.initialQuery = ''});
  final AppState state;
  final Alerts alerts;
  final String initialQuery;
  @override
  State<Guide> createState() => _GuideState();
}

class _GuideState extends State<Guide> {
  late String query = widget.initialQuery;
  String category = 'Tümü';
  @override
  Widget build(BuildContext context) {
    final tokens = searchText(
      query,
    ).split(' ').where((word) => word.length > 2);
    final keyword = searchText(query).trim();
    final hits = <({Lesson lesson, int rank})>[];
    for (final lesson in lessons) {
      if (category != 'Tümü' && category != lesson.category) continue;
      final text = searchText(
        '${lesson.title} ${lesson.tags} ${lesson.summary}',
      );
      final score =
          tokens.where(text.contains).length +
          (keyword.isNotEmpty && text.contains(keyword) ? 3 : 0);
      if (query.trim().isEmpty || score > 0) {
        hits.add((lesson: lesson, rank: score));
      }
    }
    hits.sort((left, right) => right.rank.compareTo(left.rank));
    return PageList(
      children: [
        TextFormField(
          initialValue: widget.initialQuery,
          textInputAction: TextInputAction.search,
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search_rounded),
            hintText: 'Neye ihtiyacın var?',
          ),
          onChanged: (value) => setState(() => query = value),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 7,
          children: [
            for (final item in [
              'Tümü',
              ...lessons.map((lesson) => lesson.category).toSet(),
            ])
              ChoiceChip(
                label: Text(item),
                selected: item == category,
                onSelected: (_) => setState(() => category = item),
              ),
          ],
        ),
        if (query.isEmpty) ...[
          const Section('Günlük rehber'),
          Surface(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ActionTile(
                  icon: Icons.mosque_outlined,
                  title: 'Cuma, camiler ve seyahat',
                  onTap: () => openPage(
                    context,
                    FridayPage(widget.state, widget.alerts),
                  ),
                ),
                ActionTile(
                  icon: Icons.fact_check_outlined,
                  title: 'Helal gıda ve belge sorgulama',
                  onTap: () => openPage(context, HalalPage(widget.state)),
                ),
                ActionTile(
                  icon: Icons.volunteer_activism_outlined,
                  title: 'Zekât ve dayanışma',
                  onTap: () => openPage(
                    context,
                    GivingPage(widget.state, widget.alerts),
                  ),
                ),
              ],
            ),
          ),
        ],
        const Section('Konular'),
        if (hits.isEmpty) const Surface(child: Text('Uygun konu bulunamadı.')),
        for (final hit in hits)
          ActionTile(
            icon: hit.lesson.icon,
            title: hit.lesson.title,
            subtitle: hit.lesson.summary,
            onTap: () => openPage(
              context,
              LessonPage(widget.state, widget.alerts, hit.lesson),
            ),
          ),
        TextButton(
          onPressed: () => external(context, Uri.parse(board)),
          child: const Text('Din İşleri Yüksek Kurulu'),
        ),
      ],
    );
  }
}

class LessonPage extends StatefulWidget {
  const LessonPage(this.state, this.alerts, this.lesson, {super.key});
  final AppState state;
  final Alerts alerts;
  final Lesson lesson;
  @override
  State<LessonPage> createState() => _LessonPageState();
}

class _LessonPageState extends State<LessonPage> {
  final voice = FlutterTts();
  bool _speaking = false;
  @override
  void dispose() {
    if (_speaking) voice.stop().catchError((Object _) => 0);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.state,
    builder: (context, _) {
      final lesson = widget.lesson;
      final checkKey = 'lesson:${lesson.title}';
      return DetailPage(
        title: lesson.title,
        children: [
          Surface(
            child: Text(
              lesson.summary,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          const SizedBox(height: 12),
          Surface(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final (index, step) in lesson.steps.indexed)
                  CheckboxListTile(
                    title: Text(step),
                    subtitle: Text('${index + 1}. adım'),
                    value: widget.state.list(checkKey).contains('$index'),
                    onChanged: (_) => widget.state.toggle(checkKey, '$index'),
                  ),
              ],
            ),
          ),
          if (lesson.category == 'Çocuklar')
            OutlinedButton.icon(
              onPressed: () async {
                try {
                  if (_speaking) {
                    await voice.stop();
                    if (mounted) setState(() => _speaking = false);
                    return;
                  }
                  await voice.setLanguage('tr-TR');
                  await voice.setSpeechRate(.42);
                  await voice.awaitSpeakCompletion(true);
                  if (!mounted) return;
                  setState(() => _speaking = true);
                  await voice.speak(lesson.steps.join(' '));
                } catch (_) {
                  if (context.mounted) {
                    notice(
                      context,
                      'Cihazda Türkçe sesli okuma kullanılamıyor.',
                    );
                  }
                } finally {
                  if (mounted) setState(() => _speaking = false);
                }
              },
              icon: Icon(_speaking ? Icons.stop : Icons.volume_up_outlined),
              label: Text(_speaking ? 'Durdur' : 'Hikâyeyi dinle'),
            ),
          if (lesson.title == 'Namazı öğren')
            OutlinedButton(
              onPressed: () => openPage(context, QuranReader(widget.state, 1)),
              child: const Text('Fâtiha’yı oku ve dinle'),
            ),
          if (lesson.category == 'Ramazan')
            OutlinedButton(
              onPressed: () =>
                  openPage(context, FastHistory(widget.state, widget.alerts)),
              child: const Text('Oruç günlüğünü aç'),
            ),
          if (lesson.category == 'Hac ve umre')
            OutlinedButton(
              onPressed: () => openPage(context, DuaPage(widget.state)),
              child: const Text('Duaları aç'),
            ),
          TextButton.icon(
            onPressed: () => external(context, Uri.parse(lesson.source)),
            icon: const Icon(Icons.open_in_new),
            label: const Text('Kaynağı aç'),
          ),
        ],
      );
    },
  );
}

class FridayPage extends StatelessWidget {
  const FridayPage(this.state, this.alerts, {super.key});
  final AppState state;
  final Alerts alerts;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) {
      final data = state.map('friday');
      final mosque = data['place'] as String? ?? '';
      final time = data['time'] as String?;
      final area = state.string('fridayArea', state.address);
      final lead = data['lead'] as int? ?? 20;
      final selected = time == null ? null : localTime(state.now, time);
      final depart = selected?.subtract(Duration(minutes: lead));
      return DetailPage(
        title: 'Cuma ve camiler',
        children: [
          Surface(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ActionTile(
                  icon: Icons.place_outlined,
                  title: 'Cami ve mescit ara',
                  subtitle: area,
                  onTap: () =>
                      external(context, mapSearch('cami mescit $area')),
                ),
                ActionTile(
                  icon: Icons.edit_location_alt_outlined,
                  title: 'İş veya okul bölgesi',
                  onTap: () async {
                    final value = await askText(
                      context,
                      'Cami aranacak bölge',
                      initial: area,
                    );
                    if (value != null && value.isNotEmpty) {
                      await state.putText('fridayArea', value);
                    }
                  },
                ),
              ],
            ),
          ),
          const Section('Cuma çıkış planı'),
          Surface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  time == null
                      ? 'Caminin duyurduğu saati ekle.'
                      : '$mosque · $time',
                ),
                if (depart != null)
                  Text('Çıkış hatırlatıcısı ${clockText(depart)}'),
                FilledButton.tonal(
                  onPressed: () => _setFriday(context, mosque, selected, lead),
                  child: const Text('Cami, saat ve yol süresini düzenle'),
                ),
                if (mosque.isNotEmpty)
                  TextButton.icon(
                    onPressed: () => external(
                      context,
                      Uri.https('www.google.com', '/maps/dir/', {
                        'api': '1',
                        'destination': '$mosque $area',
                        'travelmode': 'walking',
                      }),
                    ),
                    icon: const Icon(Icons.directions_walk),
                    label: const Text('Yürüyüş rotası ve süre'),
                  ),
                if (time != null)
                  TextButton(
                    onPressed: () async {
                      await state.putMap('friday', {});
                      if (context.mounted) {
                        await syncAlerts(context, state, alerts);
                      }
                    },
                    child: const Text('Cuma hatırlatıcısını kaldır'),
                  ),
              ],
            ),
          ),
        ],
      );
    },
  );

  Future<void> _setFriday(
    BuildContext context,
    String mosque,
    DateTime? selected,
    int lead,
  ) async {
    final label = await askText(context, 'Cami adı', initial: mosque);
    if (label == null || label.isEmpty || !context.mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: selected == null
          ? const TimeOfDay(hour: 13, minute: 0)
          : TimeOfDay.fromDateTime(selected),
    );
    if (time == null || !context.mounted) return;
    final input = await askText(
      context,
      'Yol ve hazırlık süresi',
      initial: '$lead',
      label: 'Dakika',
      numeric: true,
    );
    if (input == null || !context.mounted) return;
    final minutes = int.tryParse(input);
    if (minutes == null || minutes < 0 || minutes > 240) {
      return notice(context, '0–240 arası dakika gir.');
    }
    try {
      if (!await alerts.request()) {
        if (context.mounted) notice(context, 'Bildirim izni verilmedi.');
        return;
      }
      await state.putMap('friday', {
        'place': label,
        'time': clockText(DateTime(2000, 1, 1, time.hour, time.minute)),
        'lead': minutes,
      });
      if (context.mounted) await syncAlerts(context, state, alerts);
    } catch (_) {
      if (context.mounted) notice(context, 'Cuma hatırlatıcısı planlanamadı.');
    }
  }
}

class HalalPage extends StatelessWidget {
  const HalalPage(this.state, {super.key});
  final AppState state;
  @override
  Widget build(BuildContext context) => DetailPage(
    title: 'Helal gıda rehberi',
    children: [
      Surface(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            ActionTile(
              icon: Icons.restaurant_outlined,
              title: 'Yakındaki mekânları ara',
              subtitle: 'Harita sonuçları',
              onTap: () => external(
                context,
                mapSearch('helal restoran ${state.address}'),
              ),
            ),
            ActionTile(
              icon: Icons.verified_outlined,
              title: 'TSE belge sorgulama',
              subtitle: 'Varsa işletmenin belge numarasını sorgula',
              onTap: () => external(
                context,
                Uri.parse(
                  'https://basvuruportal.tse.org.tr/genel/firmaarama.aspx',
                ),
              ),
            ),
            ActionTile(
              icon: Icons.open_in_new,
              title: 'Helal Akreditasyon Kurumu',
              onTap: () =>
                  external(context, Uri.parse('https://www.hak.gov.tr/')),
            ),
          ],
        ),
      ),
    ],
  );
}

class GivingPage extends StatelessWidget {
  const GivingPage(this.state, this.alerts, {super.key});
  final AppState state;
  final Alerts alerts;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) {
      return DetailPage(
        title: 'Zekât ve dayanışma',
        children: [
          Surface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  state.string('zakatPlan', 'Henüz bir zekât planı eklemedin.'),
                ),
                TextButton(
                  onPressed: () async {
                    final value = await askText(
                      context,
                      'Zekât planım',
                      label: 'Kendi belirlediğin tutar, tarih veya not',
                      initial: state.string('zakatPlan'),
                      multiline: true,
                    );
                    if (value != null) await state.putText('zakatPlan', value);
                  },
                  child: const Text('Planı düzenle'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _reminder(context),
                  icon: const Icon(Icons.notifications_outlined),
                  label: const Text('Fitre veya zekât hatırlatıcısı'),
                ),
              ],
            ),
          ),
          const Section('Yardım ve gönüllülük'),
          Surface(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ActionTile(
                  icon: Icons.edit_note_rounded,
                  title: 'Sadaka günlüğü',
                  onTap: () => openPage(
                    context,
                    PrivateNotes(state, 'givingNotes', 'Sadaka günlüğü'),
                  ),
                ),
                ActionTile(
                  icon: Icons.open_in_new,
                  title: 'Türkiye Diyanet Vakfı',
                  onTap: () => external(context, Uri.parse('https://tdv.org/')),
                ),
                ActionTile(
                  icon: Icons.open_in_new,
                  title: 'Türk Kızılay gönüllülük',
                  onTap: () =>
                      external(context, Uri.parse('https://gonulluol.org/')),
                ),
                ActionTile(
                  icon: Icons.open_in_new,
                  title: 'Zekât ve fitre hakkında',
                  onTap: () => external(context, Uri.parse(board)),
                ),
              ],
            ),
          ),
        ],
      );
    },
  );

  Future<void> _reminder(BuildContext context) async {
    final title = await askText(context, 'Hatırlatıcı adı', initial: 'Fitre');
    if (title == null || title.isEmpty || !context.mounted) return;
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      firstDate: now,
      lastDate: DateTime(now.year + 4),
      initialDate: now,
    );
    if (date == null || !context.mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 12, minute: 0),
    );
    if (time == null || !context.mounted) return;
    final at = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    if (!at.isAfter(now)) return notice(context, 'Gelecekte bir zaman seç.');
    try {
      if (!await alerts.request()) {
        if (context.mounted) notice(context, 'Bildirim izni verilmedi.');
        return;
      }
      final reminders = state.map('reminders')
        ..[now.toIso8601String()] = {
          'at': at.toUtc().toIso8601String(),
          'title': title,
        };
      await state.putMap('reminders', reminders);
      if (context.mounted) await syncAlerts(context, state, alerts);
    } catch (_) {
      if (context.mounted) notice(context, 'Hatırlatıcı planlanamadı.');
    }
  }
}
