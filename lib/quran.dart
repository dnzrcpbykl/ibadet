import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import 'model.dart';
import 'ui.dart';

Future<File> recitationFile(int verse) async {
  final base = await getApplicationSupportDirectory();
  final folder = await Directory(
    '${base.path}/recitation',
  ).create(recursive: true);
  return File('${folder.path}/alafasy-$verse.mp3');
}

Future<Source> recitationSource(int verse, String url) async {
  final file = await recitationFile(verse);
  return await file.exists() ? DeviceFileSource(file.path) : UrlSource(url);
}

const editions = {
  'tr.diyanet': 'Diyanet İşleri',
  'tr.yazir': 'Elmalılı Hamdi Yazır',
};

String surahTitle(int number, String fallback) => switch (number) {
  1 => 'Fâtiha',
  2 => 'Bakara',
  36 => 'Yâsîn',
  55 => 'Rahmân',
  67 => 'Mülk',
  112 => 'İhlâs',
  113 => 'Felak',
  114 => 'Nâs',
  _ => fallback,
};

class QuranLibrary extends StatefulWidget {
  const QuranLibrary(this.state, {super.key});
  final AppState state;
  @override
  State<QuranLibrary> createState() => _QuranLibraryState();
}

class _QuranLibraryState extends State<QuranLibrary> {
  late Future<dynamic> _surahs = _load();
  String _filter = '';
  Future<dynamic> _load({bool force = false}) => widget.state.fetch(
    'quran-surahs',
    Uri.parse('https://api.alquran.cloud/v1/surah'),
    force: force,
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.state,
    builder: (context, _) {
      final state = widget.state;
      final progress = state.map('reading');
      final bookmarks = state.map('bookmarks');
      final read = state.list('readSurahs').length;
      return FutureBuilder<dynamic>(
        future: _surahs,
        builder: (context, snapshot) {
          final list = (snapshot.data as List? ?? []).cast<Map>();
          final result = list.where((surah) {
            final label = surahTitle(
              surah['number'] as int,
              surah['englishName'] as String,
            );
            return '${surah['number']} ${surah['englishName']} ${surah['name']} $label'
                .toLowerCase()
                .contains(_filter.toLowerCase());
          });
          return DetailPage(
            title: 'Kur’an',
            actions: [
              IconButton(
                tooltip: 'Okuma planı',
                icon: const Icon(Icons.flag_outlined),
                onPressed: () => openPage(context, ReadingPlan(state)),
              ),
            ],
            children: [
              if (progress['surah'] != null)
                Surface(
                  padding: EdgeInsets.zero,
                  child: ActionTile(
                    icon: Icons.menu_book_outlined,
                    title: 'Kaldığın yerden devam et',
                    subtitle:
                        '${progress['name']} · ${progress['verse']}. ayet',
                    onTap: () => openPage(
                      context,
                      QuranReader(
                        state,
                        progress['surah'] as int,
                        start: progress['verse'] as int,
                      ),
                    ),
                  ),
                ),
              if (bookmarks.isNotEmpty) ...[
                const Section('Yer imleri'),
                Surface(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (final bookmark in bookmarks.entries)
                        ListTile(
                          leading: const Icon(Icons.bookmark_outline),
                          title: Text(bookmark.value as String),
                          trailing: IconButton(
                            tooltip: 'Yer imini sil',
                            icon: const Icon(Icons.close),
                            onPressed: () {
                              final updated = state.map('bookmarks')
                                ..remove(bookmark.key);
                              state.putMap('bookmarks', updated);
                            },
                          ),
                          onTap: () {
                            final point = bookmark.key
                                .split(':')
                                .map(int.parse)
                                .toList();
                            openPage(
                              context,
                              QuranReader(
                                state,
                                point.first,
                                start: point.last,
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ),
              ],
              Section(
                'Sureler',
                action: Text(
                  '$read / 114',
                  style: const TextStyle(color: muted),
                ),
              ),
              TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Sure ara',
                ),
                onChanged: (value) => setState(() => _filter = value.trim()),
              ),
              if (snapshot.connectionState == ConnectionState.waiting)
                const LinearProgressIndicator(),
              if (snapshot.hasError)
                ListTile(
                  title: const Text('Sure listesi yüklenemedi.'),
                  trailing: TextButton(
                    onPressed: () =>
                        setState(() => _surahs = _load(force: true)),
                    child: const Text('Tekrar dene'),
                  ),
                ),
              for (final surah in result)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  leading: CircleAvatar(
                    backgroundColor: mint,
                    foregroundColor: pine,
                    child: Text('${surah['number']}'),
                  ),
                  title: Text(
                    surahTitle(
                      surah['number'] as int,
                      surah['englishName'] as String,
                    ),
                  ),
                  subtitle: Text('${surah['numberOfAyahs']} ayet'),
                  trailing: Text(
                    surah['name'] as String,
                    textDirection: TextDirection.rtl,
                    style: const TextStyle(
                      fontFamily: 'NotoNaskhArabic',
                      fontSize: 20,
                      color: pine,
                    ),
                  ),
                  onTap: () => openPage(
                    context,
                    QuranReader(state, surah['number'] as int),
                  ),
                ),
              if (list.isNotEmpty && result.isEmpty)
                const ListTile(title: Text('Sure bulunamadı.')),
              TextButton(
                onPressed: () =>
                    external(context, Uri.parse('https://alquran.cloud/api')),
                child: const Text('Metin ve ses kaynağı · Al Quran Cloud'),
              ),
            ],
          );
        },
      );
    },
  );
}

class QuranReader extends StatefulWidget {
  const QuranReader(this.state, this.surah, {super.key, this.start = 1});
  final AppState state;
  final int surah;
  final int start;
  @override
  State<QuranReader> createState() => _QuranReaderState();
}

class _QuranReaderState extends State<QuranReader> {
  final _player = AudioPlayer();
  final _verseKey = GlobalKey();
  final _downloads = <int>{};
  late String _edition = widget.state.string('edition', 'tr.diyanet');
  late Future<dynamic> _content = _load();
  int? _playing;
  List<dynamic>? _playlist;
  int _track = 0;
  bool _audioBusy = false;
  StreamSubscription<void>? _completed;
  bool _repeat = false;
  bool _jumped = false;

  Future<dynamic> _load({bool force = false}) {
    final query = 'quran-uthmani,$_edition,ar.alafasy';
    return widget.state.fetch(
      'quran-${widget.surah}-$_edition',
      Uri.parse(
        'https://api.alquran.cloud/v1/surah/${widget.surah}/editions/$query',
      ),
      force: force,
    );
  }

  Future<void> _play(int verse, String url) async {
    if (_audioBusy || _playlist != null) return;
    setState(() => _audioBusy = true);
    try {
      if (_playing == verse) {
        await _player.stop();
        if (mounted) setState(() => _playing = null);
        return;
      }
      await _player.setReleaseMode(
        _repeat ? ReleaseMode.loop : ReleaseMode.stop,
      );
      final source = await recitationSource(verse, url);
      if (!mounted) return;
      await _player.play(source);
      if (mounted) setState(() => _playing = verse);
    } catch (_) {
      if (mounted) notice(context, 'Ayet sesi oynatılamadı.');
    } finally {
      if (mounted) setState(() => _audioBusy = false);
    }
  }

  Future<void> _playSurah(List<dynamic> audio) async {
    if (_audioBusy) return;
    if (_playlist != null) {
      setState(() {
        _playlist = null;
        _playing = null;
        _audioBusy = true;
      });
      try {
        await _player.stop();
      } finally {
        if (mounted) setState(() => _audioBusy = false);
      }
      return;
    }
    setState(() => _playlist = audio);
    _track = 0;
    if (_playing != null) {
      setState(() => _audioBusy = true);
      try {
        await _player.stop();
      } catch (_) {
        if (mounted) {
          setState(() {
            _playlist = null;
            _playing = null;
            _audioBusy = false;
          });
          notice(context, 'Önceki ayet sesi durdurulamadı.');
        }
        return;
      }
      if (!mounted) return;
    }
    await _playNext();
  }

  Future<void> _playNext() async {
    final list = _playlist;
    if (list == null || _track >= list.length) {
      if (mounted) {
        setState(() {
          _playlist = null;
          _playing = null;
        });
      }
      return;
    }
    final ayah = list[_track++] as Map;
    setState(() => _audioBusy = true);
    try {
      final number = ayah['number'] as int;
      final source = await recitationSource(number, ayah['audio'] as String);
      if (!mounted || _playlist == null) return;
      await _player.setReleaseMode(ReleaseMode.stop);
      await _player.play(source);
      if (mounted) setState(() => _playing = number);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _playlist = null;
        _playing = null;
      });
      notice(context, 'Sure sesi oynatılamadı.');
    } finally {
      if (mounted) setState(() => _audioBusy = false);
    }
  }

  Future<void> _download(int verse, String url) async {
    if (_downloads.contains(verse)) return;
    setState(() => _downloads.add(verse));
    try {
      final file = await recitationFile(verse);
      if (!await file.exists()) {
        final data = await widget.state.client
            .get(Uri.parse(url))
            .timeout(const Duration(seconds: 25));
        if (data.statusCode != 200 || data.bodyBytes.isEmpty) {
          throw const FormatException();
        }
        final part = await File(
          '${file.path}.part',
        ).writeAsBytes(data.bodyBytes, flush: true);
        await part.rename(file.path);
      }
      if (mounted) notice(context, 'Ayet sesi çevrimdışı dinlemeye hazır.');
    } catch (_) {
      if (mounted) notice(context, 'Ses indirilemedi.');
    } finally {
      if (mounted) setState(() => _downloads.remove(verse));
    }
  }

  @override
  void initState() {
    super.initState();
    _completed = _player.onPlayerComplete.listen((_) {
      if (!mounted) return;
      if (_playlist != null) {
        unawaited(_playNext());
      } else if (!_repeat) {
        setState(() => _playing = null);
      }
    });
  }

  @override
  void dispose() {
    _completed?.cancel();
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.state,
    builder: (context, _) {
      final state = widget.state;
      return FutureBuilder<dynamic>(
        future: _content,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const DetailPage(
              title: 'Kur’an',
              children: [LinearProgressIndicator()],
            );
          }
          if (snapshot.hasError ||
              snapshot.data is! List ||
              (snapshot.data as List).length != 3) {
            return DetailPage(
              title: 'Kur’an',
              children: [
                const Surface(
                  child: Text(
                    'Sure yüklenemedi. İnternet bağlantını kontrol et.',
                  ),
                ),
                TextButton(
                  onPressed: () =>
                      setState(() => _content = _load(force: true)),
                  child: const Text('Tekrar dene'),
                ),
              ],
            );
          }
          final data = snapshot.data as List;
          final name = surahTitle(
            widget.surah,
            data[0]['englishName'] as String,
          );
          final arabic = data[0]['ayahs'] as List;
          final translations = data[1]['ayahs'] as List;
          final audio = data[2]['ayahs'] as List;
          final bookmarks = state.map('bookmarks');
          if (!_jumped && widget.start > 1) {
            _jumped = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              final target = _verseKey.currentContext;
              if (target != null) Scrollable.ensureVisible(target);
            });
          }
          return DetailPage(
            title: name,
            children: [
              Surface(
                tint: const Color(0xfff2f7ef),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DropdownButtonFormField<String>(
                      initialValue: _edition,
                      decoration: const InputDecoration(
                        labelText: 'Türkçe meal',
                      ),
                      items: [
                        for (final item in editions.entries)
                          DropdownMenuItem(
                            value: item.key,
                            child: Text(item.value),
                          ),
                      ],
                      onChanged: (value) {
                        if (value == null || value == _edition) return;
                        setState(() {
                          _edition = value;
                          _content = _load();
                        });
                        state.putText('edition', value);
                      },
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Ayeti tekrarla'),
                      value: _repeat,
                      onChanged: _playlist != null
                          ? null
                          : (value) {
                              setState(() => _repeat = value);
                              _player.setReleaseMode(
                                value ? ReleaseMode.loop : ReleaseMode.stop,
                              );
                            },
                    ),
                    FilledButton.tonalIcon(
                      onPressed: _audioBusy ? null : () => _playSurah(audio),
                      icon: Icon(
                        _playlist == null
                            ? Icons.play_arrow_rounded
                            : Icons.stop_rounded,
                      ),
                      label: Text(
                        _playlist == null ? 'Sureyi dinle' : 'Sureyi durdur',
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () =>
                          state.toggle('readSurahs', '${widget.surah}'),
                      icon: Icon(
                        state.list('readSurahs').contains('${widget.surah}')
                            ? Icons.check_circle
                            : Icons.check_circle_outline,
                      ),
                      label: Text(
                        state.list('readSurahs').contains('${widget.surah}')
                            ? 'Sure okundu'
                            : 'Sureyi okundu işaretle',
                      ),
                    ),
                  ],
                ),
              ),
              for (final (index, verse) in arabic.indexed)
                Padding(
                  key: index + 1 == widget.start ? _verseKey : null,
                  padding: const EdgeInsets.only(top: 12),
                  child: Surface(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          '${index + 1}. ayet',
                          style: const TextStyle(
                            color: pine,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          verse['text'] as String,
                          textAlign: TextAlign.right,
                          textDirection: TextDirection.rtl,
                          style: const TextStyle(
                            fontFamily: 'NotoNaskhArabic',
                            color: pine,
                            fontSize: 30,
                            height: 1.7,
                          ),
                        ),
                        const Divider(height: 18),
                        Text(
                          translations[index]['text'] as String,
                          style: const TextStyle(height: 1.5),
                        ),
                        Wrap(
                          children: [
                            IconButton(
                              tooltip: 'Sesli dinle',
                              icon: Icon(
                                _playing == verse['number']
                                    ? Icons.stop_circle_outlined
                                    : Icons.play_circle_outline,
                              ),
                              onPressed: () => _play(
                                verse['number'] as int,
                                audio[index]['audio'] as String,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Ayet sesini indir',
                              icon: const Icon(Icons.download_outlined),
                              onPressed: _downloads.contains(verse['number'])
                                  ? null
                                  : () => _download(
                                      verse['number'] as int,
                                      audio[index]['audio'] as String,
                                    ),
                            ),
                            IconButton(
                              tooltip: 'Yer imi',
                              icon: Icon(
                                bookmarks.containsKey(
                                      '${widget.surah}:${index + 1}',
                                    )
                                    ? Icons.bookmark
                                    : Icons.bookmark_outline,
                              ),
                              onPressed: () {
                                final key = '${widget.surah}:${index + 1}';
                                final values = state.map('bookmarks');
                                if (values.containsKey(key)) {
                                  values.remove(key);
                                } else {
                                  values[key] = '$name · ${index + 1}. ayet';
                                }
                                state.putMap('bookmarks', values);
                              },
                            ),
                            IconButton(
                              tooltip: 'Buradan devam et',
                              icon: const Icon(Icons.flag_outlined),
                              onPressed: () async {
                                await state.putMap('reading', {
                                  'surah': widget.surah,
                                  'verse': index + 1,
                                  'name': name,
                                });
                                if (context.mounted) {
                                  notice(context, 'Okuma yeri kaydedildi.');
                                }
                              },
                            ),
                            IconButton(
                              tooltip: 'Tefsiri aç',
                              icon: const Icon(Icons.open_in_new),
                              onPressed: () => external(
                                context,
                                Uri.https('kuran.diyanet.gov.tr', '/kuran', {
                                  'mode': 'tefsir',
                                  'sure': '${widget.surah}',
                                  'ayet': '${index + 1}',
                                }),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              TextButton(
                onPressed: () => external(
                  context,
                  Uri.https('corpus.quran.com', '/wordbyword.jsp', {
                    'chapter': '${widget.surah}',
                    'verse': '1',
                  }),
                ),
                child: const Text('Kelime kelime Kur’an · İngilizce'),
              ),
            ],
          );
        },
      );
    },
  );
}

class ReadingPlan extends StatelessWidget {
  const ReadingPlan(this.state, {super.key});
  final AppState state;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) {
      final goal = state.number('readingGoal', 1);
      final key = 'reading-${dateKey(state.now)}';
      final read = state.number(key);
      final juz = state.list('personalJuz');
      return DetailPage(
        title: 'Okuma planı',
        children: [
          Surface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Bugünkü okuma · $read / $goal sayfa',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 10),
                LinearProgressIndicator(value: (read / goal).clamp(0.0, 1.0)),
                Wrap(
                  children: [
                    TextButton(
                      onPressed: () => state.putNumber(key, read + 1),
                      child: const Text('Sayfa ekle'),
                    ),
                    TextButton(
                      onPressed: read == 0
                          ? null
                          : () => state.putNumber(key, read - 1),
                      child: const Text('Sayfa çıkar'),
                    ),
                    TextButton(
                      onPressed: () async {
                        final value = int.tryParse(
                          await askText(
                                context,
                                'Günlük sayfa hedefi',
                                initial: '$goal',
                                numeric: true,
                              ) ??
                              '',
                        );
                        if (value != null && value > 0 && value <= 604) {
                          await state.putNumber('readingGoal', value);
                        }
                      },
                      child: const Text('Hedefi değiştir'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Section('Hatim takibi', action: Text('${juz.length} / 30')),
          Surface(
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (var index = 1; index <= 30; index++)
                  FilterChip(
                    label: Text('$index. cüz'),
                    selected: juz.contains('$index'),
                    onSelected: (_) => state.toggle('personalJuz', '$index'),
                  ),
              ],
            ),
          ),
        ],
      );
    },
  );
}
