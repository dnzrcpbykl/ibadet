import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz;

import 'alerts.dart';
import 'daily_plan.dart';
import 'dini_takvim.dart';
import 'family.dart';
import 'model.dart';
import 'planner.dart';
import 'quran.dart';
import 'settings.dart';
import 'ui.dart';
import 'utilities.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  tz.initializeTimeZones();
  final state = AppState(await SharedPreferences.getInstance());
  runApp(IbadetApp(state: state, alerts: Alerts()));
}

class IbadetApp extends StatelessWidget {
  const IbadetApp({super.key, required this.state, required this.alerts});
  final AppState state;
  final Alerts alerts;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: appTitle,
    theme: makeTheme(),
    debugShowCheckedModeBanner: false,
    locale: const Locale('tr', 'TR'),
    supportedLocales: const [Locale('tr', 'TR')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: _Home(state, alerts),
  );
}

class _Home extends StatefulWidget {
  const _Home(this.state, this.alerts);
  final AppState state;
  final Alerts alerts;

  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> with WidgetsBindingObserver {
  int selected = 0;
  String _date = '';
  Timer? _calendarTick;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.alerts.readingOpened.addListener(_openReading);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
    _calendarTick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (dateKey(widget.state.now) != _date &&
          mounted &&
          !widget.state.loading) {
        _load();
      }
    });
  }

  @override
  void dispose() {
    _calendarTick?.cancel();
    widget.alerts.readingOpened.removeListener(_openReading);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _openReading() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        openPage(context, DailyPlanPage(widget.state, widget.alerts));
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !widget.state.loading) _load();
  }

  Future<void> _load({bool force = false}) async {
    _date = dateKey(widget.state.now);
    await widget.state.refresh(force: force);
    if (!mounted) return;
    _date = dateKey(widget.state.now);
    await syncAlerts(context, widget.state, widget.alerts);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.state,
    builder: (context, _) {
      final state = widget.state;
      final alerts = widget.alerts;
      final titles = ['Bugün', 'Takvim', 'İbadet', 'Rehber', 'Ben'];
      const icons = [
        (Icons.today_outlined, Icons.today),
        (Icons.calendar_month_outlined, Icons.calendar_month),
        (Icons.mosque_outlined, Icons.mosque),
        (Icons.explore_outlined, Icons.explore),
        (Icons.person_outline, Icons.person),
      ];
      final wide = MediaQuery.sizeOf(context).width >= 760;
      final pages = IndexedStack(
        index: selected,
        children: [
          _Today(state, alerts, () => _load(force: true)),
          Planner(state, alerts),
          _Worship(state, alerts),
          Guide(state, alerts),
          Profile(state, alerts),
        ],
      );
      void select(int index) => setState(() => selected = index);
      return Scaffold(
        appBar: AppBar(
          titleSpacing: 20,
          title: selected == 0
              ? const Row(
                  children: [
                    BrandMark(),
                    SizedBox(width: 10),
                    Text(
                      appTitle,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        letterSpacing: -.5,
                      ),
                    ),
                  ],
                )
              : Text(
                  titles[selected],
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
          actions: selected == 0
              ? [
                  IconButton(
                    tooltip: 'Bildirimler',
                    icon: const Icon(Icons.notifications_outlined),
                    onPressed: () =>
                        openPage(context, NotificationPage(state, alerts)),
                  ),
                  const SizedBox(width: 7),
                ]
              : null,
        ),
        body: wide
            ? Row(
                children: [
                  NavigationRail(
                    backgroundColor: const Color(0xfffdfcf8),
                    indicatorColor: mint,
                    labelType: NavigationRailLabelType.all,
                    selectedIndex: selected,
                    onDestinationSelected: select,
                    destinations: [
                      for (final (index, pair) in icons.indexed)
                        NavigationRailDestination(
                          icon: Icon(pair.$1),
                          selectedIcon: Icon(pair.$2),
                          label: Text(titles[index]),
                        ),
                    ],
                  ),
                  const VerticalDivider(width: 1),
                  Expanded(child: pages),
                ],
              )
            : pages,
        bottomNavigationBar: wide
            ? null
            : NavigationBar(
                selectedIndex: selected,
                onDestinationSelected: select,
                destinations: [
                  for (final (index, pair) in icons.indexed)
                    NavigationDestination(
                      icon: Icon(pair.$1),
                      selectedIcon: Icon(pair.$2),
                      label: titles[index],
                    ),
                ],
              ),
      );
    },
  );
}

class _Today extends StatelessWidget {
  const _Today(this.state, this.alerts, this.refresh);
  final AppState state;
  final Alerts alerts;
  final Future<void> Function() refresh;

  @override
  Widget build(BuildContext context) {
    final today = state.now;
    final day = state.day(today);
    final ramadan = state.ramadan(today, day);
    final seasonal = state.threeMonths(today);
    final nextRamadan = ramadanStarts
        .where((date) => date.compareTo(dateKey(today)) > 0)
        .firstOrNull;
    final hidden = state.list('hiddenCards');
    final fast = state.fasts[dateKey(today)];
    final reading = state.map('reading');
    final showFriday =
        today.weekday == DateTime.friday || state.map('friday').isNotEmpty;
    final fastAction = ActionTile(
      icon: Icons.nights_stay_outlined,
      tint: sand,
      iconColor: clay,
      title: fastLabels[fast] ?? 'Orucu işaretle',
      subtitle: state.fastingDebt > 0
          ? '${state.fastingDebt} kaza günü kaldı'
          : 'Bugünkü kayıt',
      onTap: () => fastSheet(context, state, alerts, today),
    );
    return PageList(
      onRefresh: refresh,
      children: [
        if (state.showPlaceSetup) ...[
          Surface(
            tint: const Color(0xfffffaf1),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Vakitlerini ayarla',
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 5),
                const Text(
                  'İmsak, iftar ve namaz saatlerini yaşadığın yere göre gör.',
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    FilledButton.icon(
                      onPressed: () =>
                          openPage(context, PlacePage(state, alerts)),
                      icon: const Icon(Icons.place_outlined),
                      label: const Text('Konum seç'),
                    ),
                    TextButton(
                      onPressed: () =>
                          state.putText('skippedPlaceSetup', 'yes'),
                      child: const Text('Şimdilik geç'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
        InkWell(
          onTap: () => openPage(context, PlacePage(state, alerts)),
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 2),
            child: Row(
              children: [
                const Icon(Icons.place_outlined, color: muted, size: 18),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    state.confirmedPlace
                        ? state.address
                        : 'Örnek konum · ${state.address}',
                    style: const TextStyle(
                      color: muted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const Icon(Icons.expand_more_rounded, color: muted),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '${today.day} ${months[today.month - 1]} ${weekdays[today.weekday - 1]}',
          style: const TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w700,
            letterSpacing: -1.3,
          ),
        ),
        if (seasonal || (!isTurkiye(state.country) && day != null))
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: sand,
                  borderRadius: BorderRadius.circular(50),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  child: Text(
                    ramadan
                        ? 'Ramazan'
                        : (seasonal ? 'Üç aylar' : day!.hijriLabel),
                    style: const TextStyle(
                      fontSize: 12,
                      color: clay,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
          ),
        const SizedBox(height: 14),
        _PrayerHero(state, ramadan: ramadan),
        if (state.loading && day == null)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: LinearProgressIndicator(),
          ),
        if (state.error != null && day == null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Surface(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(state.error!),
                  TextButton(
                    onPressed: refresh,
                    child: const Text('Tekrar dene'),
                  ),
                ],
              ),
            ),
          ),
        if (seasonal && !hidden.contains('fast')) ...[
          const SizedBox(height: 12),
          Surface(
            tint: const Color(0xfffffaf1),
            padding: EdgeInsets.zero,
            child: fastAction,
          ),
        ],
        const Section('Namaz vakitleri'),
        Surface(
          padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 15),
          child: Column(
            children: [
              for (final (index, entry) in prayers.entries.indexed) ...[
                if (index > 0) const Divider(height: 1, color: line),
                Row(
                  children: [
                    const SizedBox(width: 2),
                    Icon(
                      [
                        Icons.brightness_2_outlined,
                        Icons.wb_twilight,
                        Icons.light_mode_outlined,
                        Icons.sunny,
                        Icons.wb_twilight,
                        Icons.dark_mode_outlined,
                      ][index],
                      color: muted,
                      size: 19,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        child: Text(entry.value),
                      ),
                    ),
                    Text(
                      day?.timing[entry.key] ?? '–',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        if (seasonal &&
            isTurkiye(state.country) &&
            !ramadan &&
            nextRamadan != null) ...[
          const Section('Ramazan’a hazırlık'),
          Surface(
            padding: EdgeInsets.zero,
            child: ActionTile(
              icon: Icons.event_outlined,
              tint: sand,
              iconColor: clay,
              title: 'Ramazan · ${dateLabel(DateTime.parse(nextRamadan))}',
              subtitle: 'Sahur ve iftar hatırlatıcılarını ayarla',
              onTap: () => openPage(context, NotificationPage(state, alerts)),
            ),
          ),
        ],
        const Section('Kısayollar'),
        Surface(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              ActionTile(
                icon: Icons.today_outlined,
                title: 'Günlük planım',
                subtitle:
                    '${state.prayersOn(today)}/5 namaz kaydı · ${state.pagesOn(today)} sayfa',
                onTap: () => openPage(context, DailyPlanPage(state, alerts)),
              ),
              if (!seasonal && !hidden.contains('fast')) fastAction,
              if (!hidden.contains('quran'))
                ActionTile(
                  icon: Icons.menu_book_outlined,
                  title: reading['surah'] == null
                      ? 'Kur’an’ı aç'
                      : 'Kur’an’a devam et',
                  subtitle: reading['surah'] == null
                      ? null
                      : '${reading['name']} · ${reading['verse']}. ayet',
                  onTap: () => openPage(
                    context,
                    reading['surah'] == null
                        ? QuranLibrary(state)
                        : QuranReader(
                            state,
                            reading['surah'] as int,
                            start: reading['verse'] as int,
                          ),
                  ),
                ),
              if (showFriday && !hidden.contains('friday'))
                ActionTile(
                  icon: Icons.mosque_outlined,
                  title: 'Cuma modu',
                  onTap: () => openPage(context, FridayPage(state, alerts)),
                ),
              ActionTile(
                icon: Icons.explore_outlined,
                title: 'Kıbleyi bul',
                onTap: () => openPage(context, QiblaPage(state)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PrayerHero extends StatefulWidget {
  const _PrayerHero(this.state, {required this.ramadan});
  final AppState state;
  final bool ramadan;
  @override
  State<_PrayerHero> createState() => _PrayerHeroState();
}

class _PrayerHeroState extends State<_PrayerHero> {
  late final Timer timer;

  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final now = state.now;
    final day = state.day(now);
    final prayer = state.nextPrayer();
    final trackingFast =
        widget.ramadan ||
        [
          'planned',
          'kept',
          'makeup',
          'optional',
        ].contains(state.fasts[dateKey(now)]);
    final dawn = day?.at('Fajr');
    final sunset = day?.at('Maghrib');
    final countToIftar =
        trackingFast &&
        dawn != null &&
        !now.isBefore(dawn) &&
        sunset != null &&
        now.isBefore(sunset);
    final countToDawn = trackingFast && dawn != null && now.isBefore(dawn);
    final target = countToIftar ? sunset : (countToDawn ? dawn : prayer?.at);
    final name = countToIftar
        ? 'İftar'
        : (countToDawn ? 'İmsak' : (prayers[prayer?.key] ?? 'Namaz vakitleri'));
    final difference = target?.difference(now);
    String number(int value) => value.toString().padLeft(2, '0');
    final remaining = difference == null
        ? '––:––'
        : '${number(difference.inHours)}:${number(difference.inMinutes.remainder(60))}:${number(difference.inSeconds.remainder(60))}';
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xff0c312a), Color(0xff1b5748)],
          begin: Alignment.bottomLeft,
          end: Alignment.topRight,
        ),
        border: Border.all(color: const Color(0xff286353)),
        borderRadius: BorderRadius.circular(28),
        boxShadow: const [
          BoxShadow(
            color: Color(0x2b133f32),
            blurRadius: 18,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          const Positioned(
            right: 4,
            top: -10,
            child: IgnorePointer(
              child: CustomPaint(
                size: Size(164, 164),
                painter: _PrayerOrnament(),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  target == null ? 'Vakitler' : '$name vaktine kalan',
                  style: const TextStyle(
                    color: mint,
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 5),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    remaining,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 49,
                      height: 1.13,
                      letterSpacing: -2.3,
                      color: Colors.white,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                if (target != null)
                  Text(
                    'Vakit ${clockText(target)}',
                    style: const TextStyle(
                      color: gold,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _TimeLabel(
                        Icons.wb_twilight,
                        'İmsak',
                        day?.timing['Fajr'] ?? '–',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _TimeLabel(
                        Icons.nights_stay_outlined,
                        'İftar',
                        day?.timing['Maghrib'] ?? '–',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TimeLabel extends StatelessWidget {
  const _TimeLabel(this.icon, this.label, this.value);
  final IconData icon;
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: .075),
      border: Border.all(color: Colors.white.withValues(alpha: .12)),
      borderRadius: BorderRadius.circular(15),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 5,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Icon(icon, color: gold, size: 14),
            Text(label, style: const TextStyle(color: mint, fontSize: 12)),
          ],
        ),
        Text(
          value,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
      ],
    ),
  );
}

class _PrayerOrnament extends CustomPainter {
  const _PrayerOrnament();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * .65, size.height * .46);
    const rotation = math.pi / 8;
    for (final radius in [24.0, 40.0, 58.0, 77.0]) {
      final outline = Path();
      for (var point = 0; point < 16; point++) {
        final angle = point * rotation;
        final length = point.isEven ? radius : radius * .68;
        final vertex =
            center + Offset(math.cos(angle) * length, math.sin(angle) * length);
        if (point == 0) {
          outline.moveTo(vertex.dx, vertex.dy);
        } else {
          outline.lineTo(vertex.dx, vertex.dy);
        }
      }
      canvas.drawPath(
        outline..close(),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = .85
          ..color = gold.withValues(alpha: .28),
      );
    }
    canvas.drawCircle(center, 2.2, Paint()..color = gold);
  }

  @override
  bool shouldRepaint(covariant _PrayerOrnament oldDelegate) => false;
}

class _Worship extends StatelessWidget {
  const _Worship(this.state, this.alerts);
  final AppState state;
  final Alerts alerts;
  @override
  Widget build(BuildContext context) => PageList(
    children: [
      Surface(
        padding: EdgeInsets.zero,
        tint: const Color(0xfff2f7ef),
        child: ActionTile(
          icon: Icons.today_outlined,
          title: 'Günlük planım',
          subtitle: 'Bugünkü adımlar, haftalık özet ve okuma hatırlatıcısı',
          onTap: () => openPage(context, DailyPlanPage(state, alerts)),
        ),
      ),
      const SizedBox(height: 12),
      Surface(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            ActionTile(
              icon: Icons.nights_stay_outlined,
              tint: sand,
              iconColor: clay,
              title: 'Oruç günlüğü',
              subtitle: 'Oruç planı, geçmiş ve kaza takibi',
              onTap: () => openPage(context, FastHistory(state, alerts)),
            ),
            ActionTile(
              icon: Icons.mosque_outlined,
              title: 'Namaz günlüğü',
              subtitle: 'Günlük kayıtlar ve kaza sayacı',
              onTap: () => openPage(context, PrayerJournal(state)),
            ),
            ActionTile(
              icon: Icons.menu_book_outlined,
              title: 'Kur’an',
              subtitle: 'Meal, sesli okuma ve ezber',
              onTap: () => openPage(context, QuranLibrary(state)),
            ),
            ActionTile(
              icon: Icons.flag_outlined,
              title: 'Okuma ve hatim planım',
              onTap: () => openPage(context, ReadingPlan(state)),
            ),
            ActionTile(
              icon: Icons.explore_outlined,
              title: 'Kıble pusulası',
              onTap: () => openPage(context, QiblaPage(state)),
            ),
          ],
        ),
      ),
      const Section('Dua ve zikir'),
      Surface(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            ActionTile(
              icon: Icons.favorite_outline,
              tint: sand,
              iconColor: clay,
              title: 'Dualar',
              onTap: () => openPage(context, DuaPage(state)),
            ),
            ActionTile(
              icon: Icons.bookmark_outline,
              title: 'Dua defterim',
              onTap: () => openPage(
                context,
                PrivateNotes(state, 'duanotes', 'Dua defterim'),
              ),
            ),
            ActionTile(
              icon: Icons.touch_app_outlined,
              tint: lilac,
              iconColor: iris,
              title: 'Zikirmatik',
              onTap: () => openPage(context, ZikrPage(state)),
            ),
          ],
        ),
      ),
      const Section('Birlikte'),
      Surface(
        padding: EdgeInsets.zero,
        child: ActionTile(
          icon: Icons.groups_outlined,
          title: 'Aile ve paylaşım',
          subtitle: 'Ortak hatim, davetler ve çocuk hikâyeleri',
          onTap: () => openPage(
            context,
            FamilyPage(
              state,
              (lesson) => openPage(context, LessonPage(state, alerts, lesson)),
            ),
          ),
        ),
      ),
    ],
  );
}
