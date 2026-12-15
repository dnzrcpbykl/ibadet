import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'alerts.dart';
import 'dini_takvim.dart';
import 'model.dart';
import 'planner.dart';
import 'privacy.dart';
import 'ui.dart';

const methods = {
  13: 'Diyanet hesaplama yöntemi',
  3: 'Dünya İslam Birliği',
  2: 'Kuzey Amerika İslam Cemiyeti',
  5: 'Mısır Genel Araştırma Kurumu',
  1: 'Karaçi İslami İlimler Üniversitesi',
};

class PlacePage extends StatefulWidget {
  const PlacePage(this.state, this.alerts, {super.key});
  final AppState state;
  final Alerts alerts;
  @override
  State<PlacePage> createState() => _PlacePageState();
}

class _PlacePageState extends State<PlacePage> {
  final _form = GlobalKey<FormState>();
  late String _city = widget.state.city;
  late String _district = widget.state.district;
  late String _country = widget.state.country;
  late int _method = widget.state.method;
  bool _saving = false;
  @override
  Widget build(BuildContext context) => DetailPage(
    title: 'Vakit konumu',
    children: [
      Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              initialValue: _country,
              decoration: const InputDecoration(labelText: 'Ülke'),
              validator: _required,
              onChanged: (text) {
                final countryWasLocal = isTurkiye(_country);
                _country = text.trim();
                if (countryWasLocal != isTurkiye(_country)) {
                  setState(() => _method = isTurkiye(_country) ? 13 : 3);
                }
              },
            ),
            const SizedBox(height: 10),
            TextFormField(
              initialValue: _city,
              decoration: const InputDecoration(labelText: 'İl veya şehir'),
              validator: _required,
              onChanged: (text) => _city = text.trim(),
            ),
            const SizedBox(height: 10),
            TextFormField(
              initialValue: _district,
              decoration: const InputDecoration(
                labelText: 'İlçe (isteğe bağlı)',
              ),
              onChanged: (text) => _district = text.trim(),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<int>(
              key: ValueKey(_method),
              initialValue: _method,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Hesaplama yöntemi'),
              items: [
                for (final method in methods.entries)
                  DropdownMenuItem(
                    value: method.key,
                    child: Text(
                      method.value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _method = value);
              },
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Vakitler yükleniyor…' : 'Konumu kaydet'),
            ),
            if (widget.state.error != null && !_saving)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(widget.state.error!),
              ),
          ],
        ),
      ),
    ],
  );

  String? _required(String? value) =>
      (value ?? '').trim().isEmpty ? 'Bu alanı doldur.' : null;

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final saved = await widget.state.setPlace(
      _city,
      _district,
      _country,
      _method,
    );
    if (!mounted) return;
    if (!saved) {
      setState(() => _saving = false);
      return;
    }
    await syncAlerts(context, widget.state, widget.alerts);
    if (!mounted) return;
    Navigator.pop(context);
  }
}

class NotificationPage extends StatelessWidget {
  const NotificationPage(this.state, this.alerts, {super.key});
  final AppState state;
  final Alerts alerts;
  static const _sounds = {
    'off': 'Kapalı',
    'tone': 'Telefon sesi',
    'silent': 'Sessiz',
    'azan': 'Kısa ezan',
  };

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) {
      final alarm = state.alarms;
      return DetailPage(
        title: 'Bildirimler',
        children: [
          const FeatureBanner(
            icon: Icons.notifications_active_outlined,
            title: 'Her vakte ayrı hatırlatma',
            subtitle: 'Kısa ezan, telefon sesi veya sessiz bildirim',
            tint: lilac,
            foreground: iris,
          ),
          const SizedBox(height: 12),
          Surface(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('İş ve okul için sessiz mod'),
                  subtitle: const Text('Bildirimler sessiz gösterilir.'),
                  value: state.string('quiet') == 'on',
                  onChanged: (value) => _change(
                    context,
                    false,
                    () => state.putText('quiet', value ? 'on' : 'off'),
                  ),
                ),
                if (defaultTargetPlatform == TargetPlatform.android)
                  ActionTile(
                    icon: Icons.alarm_outlined,
                    title: 'Dakik bildirim izni',
                    subtitle: 'Android alarm ayarını aç',
                    onTap: () async {
                      try {
                        await alerts.exactPermission();
                        if (context.mounted) {
                          await syncAlerts(context, state, alerts);
                        }
                      } catch (_) {
                        if (context.mounted) {
                          notice(context, 'Alarm ayarı açılamadı.');
                        }
                      }
                    },
                  ),
              ],
            ),
          ),
          const Section('Namaz vakitleri'),
          for (final key in trackedPrayers)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Surface(
                child: Column(
                  children: [
                    DropdownButtonFormField<String>(
                      key: ValueKey('$key-${alarm[key]}'),
                      initialValue: alarm[key] as String? ?? 'off',
                      decoration: InputDecoration(labelText: prayers[key]),
                      items: [
                        for (final sound in _sounds.entries)
                          DropdownMenuItem(
                            value: sound.key,
                            child: Text(sound.value),
                          ),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          _change(
                            context,
                            value != 'off',
                            () => state.putMap(
                              'alarms',
                              state.alarms..[key] = value,
                            ),
                          );
                        }
                      },
                    ),
                    if ((alarm[key] ?? 'off') != 'off') ...[
                      const SizedBox(height: 8),
                      DropdownButtonFormField<int>(
                        initialValue: state.number('lead-$key'),
                        decoration: const InputDecoration(
                          labelText: 'Hatırlatma zamanı',
                        ),
                        items: [
                          for (final minutes in [0, 5, 10, 15, 30, 45, 60])
                            DropdownMenuItem(
                              value: minutes,
                              child: Text(
                                minutes == 0
                                    ? 'Tam vaktinde'
                                    : '$minutes dk önce',
                              ),
                            ),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            _change(
                              context,
                              false,
                              () => state.putNumber('lead-$key', value),
                            );
                          }
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),
          const Section('Sahur ve iftar'),
          Surface(
            child: Column(
              children: [
                DropdownButtonFormField<int>(
                  key: ValueKey('sahur-${state.number('sahur')}'),
                  initialValue: state.number('sahur'),
                  decoration: const InputDecoration(labelText: 'Sahur alarmı'),
                  items: [
                    for (final minutes in [0, 15, 30, 45, 60, 90, 120])
                      DropdownMenuItem(
                        value: minutes,
                        child: Text(
                          minutes == 0 ? 'Kapalı' : 'İmsaktan $minutes dk önce',
                        ),
                      ),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      _change(
                        context,
                        value > 0,
                        () => state.putNumber('sahur', value),
                      );
                    }
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('İftar vaktinde bildir'),
                  value: state.string('iftar') == 'on',
                  onChanged: (value) => _change(
                    context,
                    value,
                    () => state.putText('iftar', value ? 'on' : 'off'),
                  ),
                ),
                const Text(
                  'Ramazan günlerinde ve oruç planladığın günlerde kullanılır.',
                ),
              ],
            ),
          ),
          const Section('Kişisel hatırlatıcılar'),
          for (final item in state.map('reminders').entries)
            ListTile(
              title: Text(item.value['title'] as String),
              subtitle: Text(_dateTime(item.value['at'] as String)),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                tooltip: 'Hatırlatıcıyı sil',
                onPressed: () => _change(
                  context,
                  false,
                  () => state.putMap(
                    'reminders',
                    state.map('reminders')..remove(item.key),
                  ),
                ),
              ),
            ),
          if (state.map('reminders').isEmpty)
            const Surface(child: Text('Takvimden hatırlatıcı ekleyebilirsin.')),
          const SizedBox(height: 10),
          const Text(
            'Vakit bildirimleri, uygulamayı açtığında önümüzdeki günler için yenilenir.',
            style: TextStyle(color: muted),
          ),
        ],
      );
    },
  );

  String _dateTime(String iso) {
    final date = DateTime.parse(iso).toLocal();
    return '${dateLabel(date)} · ${clockText(date)}';
  }

  Future<void> _change(
    BuildContext context,
    bool request,
    Future<void> Function() update,
  ) async {
    try {
      if (request && !await alerts.request()) {
        if (context.mounted) {
          notice(
            context,
            'Bildirim izni verilmedi. Telefon ayarından açabilirsin.',
          );
        }
        return;
      }
      await update();
      if (context.mounted) await syncAlerts(context, state, alerts);
    } catch (_) {
      if (context.mounted) notice(context, 'Bildirim ayarı kaydedilemedi.');
    } finally {
      if (context.mounted) (context as Element).markNeedsBuild();
    }
  }
}

class Profile extends StatelessWidget {
  const Profile(this.state, this.alerts, {super.key});
  final AppState state;
  final Alerts alerts;
  @override
  Widget build(BuildContext context) => PageList(
    children: [
      const Section('Tercihler'),
      Surface(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            ActionTile(
              icon: Icons.place_outlined,
              title: 'Vakit konumu',
              subtitle: state.address,
              onTap: () => openPage(context, PlacePage(state, alerts)),
            ),
            ActionTile(
              icon: Icons.notifications_outlined,
              title: 'Bildirimler',
              onTap: () => openPage(context, NotificationPage(state, alerts)),
            ),
            ActionTile(
              icon: Icons.dashboard_customize_outlined,
              title: 'Bugün ekranı',
              onTap: () => openPage(context, HomePreferences(state)),
            ),
            ActionTile(
              icon: Icons.widgets_outlined,
              title: 'Ana ekran widget’ı',
              onTap: () => openPage(
                context,
                const DetailPage(
                  title: 'Ana ekran widget’ı',
                  children: [
                    Surface(
                      child: Text(
                        'Telefonun ana ekranına basılı tut. Widget ekleme menüsünden İbadet’i seç. Uygulamada konumu ayarladığında sıradaki namaz vakti widget’a aktarılır.',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      const Section('Veriler ve kaynaklar'),
      Surface(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            ActionTile(
              icon: Icons.lock_outline,
              title: 'Verilerim',
              onTap: () => openPage(context, PrivacyPage(state, alerts)),
            ),
            ActionTile(
              icon: Icons.info_outline,
              title: 'Veri ve ses kaynakları',
              onTap: () => openPage(
                context,
                DetailPage(
                  title: 'Kaynaklar',
                  children: [
                    ActionTile(
                      icon: Icons.schedule_outlined,
                      title: 'Vakit hesaplaması · AlAdhan',
                      onTap: () => external(
                        context,
                        Uri.parse('https://aladhan.com/prayer-times-api'),
                      ),
                    ),
                    ActionTile(
                      icon: Icons.calendar_month_outlined,
                      title: 'Türkiye dinî günleri · Diyanet',
                      onTap: () => external(context, Uri.parse(calendarSource)),
                    ),
                    ActionTile(
                      icon: Icons.menu_book_outlined,
                      title: 'Kur’an · Al Quran Cloud',
                      onTap: () => external(
                        context,
                        Uri.parse('https://alquran.cloud/api'),
                      ),
                    ),
                    ActionTile(
                      icon: Icons.volume_up_outlined,
                      title: 'Ezan kaydı · Adam-synagda (CC0)',
                      subtitle: 'Başlangıcından 24 saniyelik bildirim sesi',
                      onTap: () => external(
                        context,
                        Uri.parse(
                          'https://commons.wikimedia.org/wiki/File:Beautiful_adhan.ogg',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

class HomePreferences extends StatelessWidget {
  const HomePreferences(this.state, {super.key});
  final AppState state;
  static const cards = {
    'fast': 'Oruç kartı',
    'quran': 'Kur’an kısayolu',
    'friday': 'Cuma modu',
  };
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) => DetailPage(
      title: 'Bugün ekranı',
      children: [
        Surface(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (final card in cards.entries)
                SwitchListTile(
                  title: Text(card.value),
                  value: !state.list('hiddenCards').contains(card.key),
                  onChanged: (_) => state.toggle('hiddenCards', card.key),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}
