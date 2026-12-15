import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ibadet/alerts.dart';
import 'package:ibadet/daily_plan.dart';
import 'package:ibadet/main.dart';
import 'package:ibadet/model.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz_clock;

PrayerDay sampleDay(DateTime date) => PrayerDay({
  'date': {
    'gregorian': {'date': dateKey(date).split('-').reversed.join('-')},
    'hijri': {
      'day': '02',
      'month': {'number': 7},
      'year': '1448',
    },
  },
  'meta': {
    'timezone': 'Europe/Istanbul',
    'latitude': 41.01,
    'longitude': 28.97,
  },
  'timings': {
    'Fajr': '06:44 (TRT)',
    'Sunrise': '08:19',
    'Dhuhr': '13:04',
    'Asr': '15:22',
    'Maghrib': '17:38',
    'Isha': '19:08',
  },
});

class FixtureState extends AppState {
  FixtureState(super.prefs);

  @override
  DateTime get now => tz_clock.TZDateTime(
    tz_clock.getLocation('Europe/Istanbul'),
    2026,
    12,
    12,
    13,
    30,
  );

  @override
  Future<void> refresh({bool force = false}) async {}

  @override
  PrayerDay day(DateTime date) => sampleDay(date);

  @override
  Future<List<PrayerDay>> month(DateTime date, {bool force = false}) async => [
    sampleDay(date),
  ];
}

void main() {
  setUpAll(tz.initializeTimeZones);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('konum kartı atlanabilir ve günlük plan sayfa kaydını gösterir', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final state = FixtureState(await SharedPreferences.getInstance());
    final alerts = Alerts();
    await tester.pumpWidget(IbadetApp(state: state, alerts: alerts));
    await tester.pumpAndSettle();
    expect(find.text('Vakitlerini ayarla'), findsOneWidget);
    await tester.tap(find.text('Şimdilik geç'));
    await tester.pumpAndSettle();
    expect(find.text('Vakitlerini ayarla'), findsNothing);
    expect(find.textContaining('Örnek konum'), findsOneWidget);
    await tester.tap(find.text('İbadet').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Günlük planım'));
    await tester.pumpAndSettle();
    expect(find.byType(DailyPlanPage), findsOneWidget);
    await tester.tap(find.text('Bir sayfa ekle'));
    await tester.pumpAndSettle();
    expect(state.pagesOn(state.now), 1);
    expect(find.text('0 namaz kaydı  ·  1 sayfa'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    state.dispose();
  });

  testWidgets('takvimden girilen oruç kaydı Bugün ekranında görünür', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(410, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final state = FixtureState(await SharedPreferences.getInstance());
    await tester.pumpWidget(IbadetApp(state: state, alerts: Alerts()));
    await tester.pumpAndSettle();
    expect(find.text('Üç aylar'), findsOneWidget);
    expect(find.text('İkindi vaktine kalan'), findsOneWidget);
    await tester.tap(find.text('Şimdilik geç'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Takvim'));
    await tester.pumpAndSettle();
    final record = find.text('Oruç durumunu işaretle');
    await tester.tap(record);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tuttum'));
    await tester.pumpAndSettle();
    expect(state.fasts['2026-12-12'], 'kept');
    await tester.tap(find.text('Bugün'));
    await tester.pumpAndSettle();
    expect(find.text('Tuttum'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    state.dispose();
  });

  test('Ramazan sınırları ve kaza borcu', () async {
    final state = FixtureState(await SharedPreferences.getInstance());
    expect(state.ramadan(DateTime(2027, 2, 7)), false);
    expect(state.ramadan(DateTime(2027, 2, 8)), true);
    expect(state.ramadan(DateTime(2027, 3, 8)), true);
    expect(state.ramadan(DateTime(2027, 3, 9)), false);
    expect(state.day(state.now).at('Fajr')?.hour, 6);
    expect(state.day(state.now).qibla, closeTo(152, 2));
    await state.putNumber('oldDebt', 2);
    await state.setFast(DateTime(2027, 2, 9), 'missed');
    await state.setFast(DateTime(2027, 3, 12), 'makeup');
    expect(state.fastingDebt, 2);
    await state.setFast(DateTime(2027, 2, 9), 'kept');
    expect(state.fastingDebt, 1);
    state.dispose();
  });

  test(
    'dışa aktarma kullanıcı kayıtlarını tutar, indirilen içerik önbelleğini çıkarır',
    () async {
      final state = FixtureState(await SharedPreferences.getInstance());
      await state.putText('quran-1-tr.diyanet', 'önbellek');
      await state.putText('calendar:istanbul', 'önbellek');
      await state.putList('prayer-2026-12-12', ['Fajr', 'Fajr']);
      await state.setFast(state.now, 'kept');
      final exported = state.exportPersonalData()['data'] as Map;
      expect(exported.containsKey('quran-1-tr.diyanet'), isFalse);
      expect(exported.containsKey('calendar:istanbul'), isFalse);
      expect(exported.containsKey('fasts'), isTrue);
      expect(state.prayersOn(state.now), 1);
      await state.clearLocalData();
      expect(state.fasts, isEmpty);
      expect(state.prayersOn(state.now), 0);
      state.dispose();
    },
  );
}
