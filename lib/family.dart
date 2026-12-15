import 'dart:convert';

import 'package:flutter/material.dart';

import 'content.dart';
import 'model.dart';
import 'quran.dart';
import 'ui.dart';
import 'utilities.dart';

class FamilyPage extends StatelessWidget {
  const FamilyPage(this.state, this.openStory, {super.key});
  final AppState state;
  final void Function(Lesson) openStory;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) {
      final groups = state.map('groups');
      return DetailPage(
        title: 'Aile ve paylaşım',
        children: [
          Surface(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ActionTile(
                  icon: Icons.menu_book_outlined,
                  title: 'Kişisel hatim planı',
                  onTap: () => openPage(context, ReadingPlan(state)),
                ),
                ActionTile(
                  icon: Icons.dinner_dining_outlined,
                  title: 'İftar daveti oluştur',
                  onTap: () =>
                      openPage(context, ShareCard(state, 'İftar daveti')),
                ),
                ActionTile(
                  icon: Icons.nights_stay_outlined,
                  title: 'İlk oruç hatıra kartı',
                  onTap: () =>
                      openPage(context, ShareCard(state, 'İlk oruç hatıram')),
                ),
                ActionTile(
                  icon: Icons.record_voice_over_outlined,
                  title: 'Birlikte dua öğren',
                  onTap: () => openPage(context, DuaPage(state)),
                ),
              ],
            ),
          ),
          const Section('Hatim grupları'),
          Surface(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final item in groups.entries)
                  ActionTile(
                    icon: Icons.group_outlined,
                    title: item.value['name'] as String,
                    onTap: () => openPage(context, GroupPage(state, item.key)),
                  ),
                ActionTile(
                  icon: Icons.group_add_outlined,
                  title: 'Yeni hatim grubu',
                  onTap: () async {
                    final name = await askText(context, 'Grup adı');
                    if (name == null || name.isEmpty || !context.mounted) {
                      return;
                    }
                    final id = DateTime.now().microsecondsSinceEpoch
                        .toRadixString(36);
                    await state.putMap(
                      'groups',
                      state.map('groups')..[id] = {'name': name, 'parts': {}},
                    );
                    if (context.mounted) {
                      openPage(context, GroupPage(state, id));
                    }
                  },
                ),
                ActionTile(
                  icon: Icons.input_outlined,
                  title: 'Paylaşılan planı içe aktar',
                  onTap: () => _import(context),
                ),
              ],
            ),
          ),
          const Section('Çocuklar'),
          for (final lesson in lessons.where(
            (lesson) => lesson.category == 'Çocuklar',
          ))
            ActionTile(
              icon: lesson.icon,
              title: lesson.title,
              subtitle: lesson.summary,
              onTap: () => openStory(lesson),
            ),
        ],
      );
    },
  );

  Future<void> _import(BuildContext context) async {
    final code = await askText(
      context,
      'Hatim kodu',
      label: 'Paylaşılan kodu yapıştır',
      multiline: true,
    );
    if (code == null || !context.mounted) return;
    try {
      if (!code.startsWith('hatim:') || code.length > 35000) {
        throw const FormatException();
      }
      final json =
          jsonDecode(utf8.decode(base64Url.decode(code.substring(6)))) as Map;
      final id = json['id'] as String;
      final name = json['name'] as String;
      final incoming = (json['parts'] as Map).cast<String, dynamic>();
      if (!RegExp(r'^[a-z0-9]{5,24}$').hasMatch(id) ||
          name.trim().isEmpty ||
          name.length > 100 ||
          incoming.length > 30) {
        throw const FormatException();
      }
      final groups = state.map('groups');
      final base = groups[id] as Map? ?? {'name': name, 'parts': {}};
      final entries = Map<String, dynamic>.from(base['parts'] as Map);
      for (final item in incoming.entries) {
        final part = int.tryParse(item.key);
        final record = item.value as Map;
        if (part == null ||
            part < 1 ||
            part > 30 ||
            record['name'] is! String ||
            (record['name'] as String).length > 100 ||
            record['done'] is! bool ||
            record['at'] is! int) {
          throw const FormatException();
        }
        final prior = entries[item.key]?['at'] as int? ?? 0;
        if ((record['at'] as int) > prior) {
          entries[item.key] = {
            'name': record['name'],
            'done': record['done'],
            'at': record['at'],
          };
        }
      }
      groups[id] = {'name': base['name'], 'parts': entries};
      await state.putMap('groups', groups);
      if (context.mounted) openPage(context, GroupPage(state, id));
    } catch (_) {
      if (context.mounted) notice(context, 'Geçerli bir hatim kodu yapıştır.');
    }
  }
}

class GroupPage extends StatelessWidget {
  const GroupPage(this.state, this.id, {super.key});
  final AppState state;
  final String id;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) {
      final group = state.map('groups')[id] as Map;
      final parts = Map<String, dynamic>.from(group['parts'] as Map);
      final done = parts.values
          .where((record) => record['done'] == true)
          .length;
      return DetailPage(
        title: group['name'] as String,
        children: [
          Surface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '$done / 30 cüz tamamlandı',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 10),
                LinearProgressIndicator(value: done / 30),
                const SizedBox(height: 8),
                const Text(
                  'Grup üyeleri değişiklikleri hatim kodunu paylaşarak birleştirebilir.',
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: () {
                    final code = base64Url.encode(
                      utf8.encode(
                        jsonEncode({
                          'id': id,
                          'name': group['name'],
                          'parts': parts,
                        }),
                      ),
                    );
                    shareText(context, 'hatim:$code');
                  },
                  icon: const Icon(Icons.ios_share),
                  label: const Text('Hatim kodunu paylaş'),
                ),
              ],
            ),
          ),
          const Section('Cüz dağılımı'),
          for (int index = 1; index <= 30; index++)
            ListTile(
              title: Text('$index. cüz'),
              subtitle: Text(parts['$index']?['name'] as String? ?? 'Atanmadı'),
              trailing: Checkbox(
                value: parts['$index']?['done'] == true,
                semanticLabel: '$index. cüz tamamlandı',
                onChanged: (value) => _update(
                  index,
                  parts['$index']?['name'] as String? ?? '',
                  value ?? false,
                ),
              ),
              onTap: () async {
                final name = await askText(
                  context,
                  '$index. cüz · Okuyacak kişi',
                  initial: parts['$index']?['name'] as String? ?? '',
                );
                if (name != null) {
                  await _update(index, name, parts['$index']?['done'] == true);
                }
              },
            ),
        ],
      );
    },
  );

  Future<void> _update(int index, String name, bool done) {
    final groups = state.map('groups');
    final group = Map<String, dynamic>.from(groups[id] as Map);
    final parts = Map<String, dynamic>.from(group['parts'] as Map);
    parts['$index'] = {
      'name': name.length <= 100 ? name : name.substring(0, 100),
      'done': done,
      'at': DateTime.now().microsecondsSinceEpoch,
    };
    groups[id] = {...group, 'parts': parts};
    return state.putMap('groups', groups);
  }
}

class ShareCard extends StatefulWidget {
  const ShareCard(this.state, this.title, {super.key});
  final AppState state;
  final String title;
  @override
  State<ShareCard> createState() => _ShareCardState();
}

class _ShareCardState extends State<ShareCard> {
  late String name = widget.state.map(widget.title)['name'] as String? ?? '';
  late String note = widget.state.map(widget.title)['note'] as String? ?? '';
  late DateTime date =
      DateTime.tryParse(
        widget.state.map(widget.title)['date'] as String? ?? '',
      ) ??
      widget.state.now;

  @override
  Widget build(BuildContext context) {
    final card = [
      widget.title,
      if (name.isNotEmpty) name,
      dateLabel(date),
      if (note.isNotEmpty) note,
    ].join('\n');
    return DetailPage(
      title: widget.title,
      children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: pine,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            children: [
              const BrandMark(size: 66),
              Text(
                widget.title,
                style: const TextStyle(
                  color: gold,
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              if (name.isNotEmpty)
                Text(
                  name,
                  style: const TextStyle(color: Colors.white, fontSize: 18),
                ),
              Text(dateLabel(date), style: const TextStyle(color: mint)),
              if (note.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    note,
                    style: const TextStyle(color: Colors.white),
                    textAlign: TextAlign.center,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        TextFormField(
          initialValue: name,
          decoration: const InputDecoration(
            labelText: 'İsim veya davet başlığı',
          ),
          onChanged: (value) => setState(() => name = value.trim()),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () async {
            final value = await showDatePicker(
              context: context,
              initialDate: date,
              firstDate: DateTime(1900),
              lastDate: DateTime(DateTime.now().year + 10),
            );
            if (value != null && mounted) setState(() => date = value);
          },
          child: Text(dateLabel(date)),
        ),
        const SizedBox(height: 8),
        TextFormField(
          initialValue: note,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Adres, saat veya hatıra notu',
          ),
          onChanged: (value) => setState(() => note = value.trim()),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () async {
            await widget.state.putMap(widget.title, {
              'name': name,
              'date': dateKey(date),
              'note': note,
            });
            if (context.mounted) notice(context, 'Kart bu cihaza kaydedildi.');
          },
          icon: const Icon(Icons.save_outlined),
          label: const Text('Kartı kaydet'),
        ),
        TextButton.icon(
          onPressed: () => shareText(context, card),
          icon: const Icon(Icons.ios_share),
          label: const Text('Metni paylaş'),
        ),
      ],
    );
  }
}
