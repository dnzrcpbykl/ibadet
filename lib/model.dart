import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

import 'dini_takvim.dart';

const prayers = <String, String>{
  'Fajr': 'İmsak / Sabah',
  'Sunrise': 'Güneş',
  'Dhuhr': 'Öğle',
  'Asr': 'İkindi',
  'Maghrib': 'Akşam',
  'Isha': 'Yatsı',
};
const trackedPrayers = ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];
const months = [
  'Ocak',
  'Şubat',
  'Mart',
  'Nisan',
  'Mayıs',
  'Haziran',
  'Temmuz',
  'Ağustos',
  'Eylül',
  'Ekim',
  'Kasım',
  'Aralık',
];
const weekdays = [
  'Pazartesi',
  'Salı',
  'Çarşamba',
  'Perşembe',
  'Cuma',
  'Cumartesi',
  'Pazar',
];
const fastLabels = <String, String>{
  'kept': 'Tuttum',
  'missed': 'Tutamadım',
  'makeup': 'Kaza tuttum',
  'optional': 'Nafile tuttum',
  'planned': 'Planladım',
};
String dateKey(DateTime d) => d.toIso8601String().substring(0, 10);
String dateLabel(DateTime d) => '${d.day} ${months[d.month - 1]} ${d.year}';
DateTime addDays(DateTime d, int count) =>
    DateTime(d.year, d.month, d.day + count);
String clockText(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
DateTime? localTime(DateTime day, String time) {
  final match = RegExp(r'^(\d{2}):(\d{2})$').firstMatch(time);
  if (match == null) return null;
  final hour = int.parse(match[1]!);
  final minute = int.parse(match[2]!);
  if (hour > 23 || minute > 59) return null;
  return DateTime(day.year, day.month, day.day, hour, minute);
}

class PrayerDay {
  PrayerDay(Map<String, dynamic> json)
    : date = DateTime.parse(
        (json['date']['gregorian']['date'] as String)
            .split('-')
            .reversed
            .join('-'),
      ),
      hijri = json['date']['hijri'] as Map<String, dynamic>,
      timing = (json['timings'] as Map<String, dynamic>).map(
        (key, value) => MapEntry(key, value.toString().split(' ').first),
      ),
      meta = json['meta'] as Map<String, dynamic>;

  final DateTime date;
  final Map<String, dynamic> hijri;
  final Map<String, dynamic> meta;
  final Map<String, String> timing;

  tz.Location get location => tz.getLocation(meta['timezone'] as String);
  int get hijriMonth => (hijri['month']['number'] as num).toInt();
  String get hijriLabel {
    const names = [
      'Muharrem',
      'Safer',
      'Rebiülevvel',
      'Rebiülahir',
      'Cemaziyelevvel',
      'Cemaziyelahir',
      'Recep',
      'Şaban',
      'Ramazan',
      'Şevval',
      'Zilkade',
      'Zilhicce',
    ];
    return '${hijri['day']} ${names[hijriMonth - 1]} ${hijri['year']}';
  }

  DateTime? at(String key) {
    final local = localTime(date, timing[key] ?? '');
    if (local == null) return null;
    return tz.TZDateTime(
      location,
      local.year,
      local.month,
      local.day,
      local.hour,
      local.minute,
    );
  }

  double get qibla {
    const radians = math.pi / 180;
    final latitude = (meta['latitude'] as num).toDouble() * radians;
    final delta = (39.8262 - (meta['longitude'] as num).toDouble()) * radians;
    final bearing = math.atan2(
      math.sin(delta),
      math.cos(latitude) * math.tan(21.4225 * radians) -
          math.sin(latitude) * math.cos(delta),
    );
    return (bearing / radians + 360) % 360;
  }
}

bool isTurkiye(String country) =>
    ['türkiye', 'turkiye', 'turkey'].contains(country.trim().toLowerCase());

class AppState extends ChangeNotifier {
  AppState(this.prefs);

  final SharedPreferences prefs;
  final http.Client client = http.Client();
  final Map<String, List<PrayerDay>> _months = {};
  final Map<String, Future<List<PrayerDay>>> _pending = {};
  bool loading = false;
  String? error;
  int _revision = 0;
  int _cacheGeneration = 0;

  String string(String key, [String fallback = '']) =>
      prefs.getString(key) ?? fallback;
  int number(String key, [int fallback = 0]) => prefs.getInt(key) ?? fallback;
  Map<String, dynamic> map(String key) {
    try {
      final decoded = jsonDecode(string(key, '{}'));
      return decoded is Map<String, dynamic> ? decoded : {};
    } on FormatException {
      return {};
    }
  }

  List<String> list(String key) => prefs.getStringList(key) ?? [];

  Future<void> putText(String key, String value) async {
    await prefs.setString(key, value);
    notifyListeners();
  }

  Future<void> putNumber(String key, int value) async {
    await prefs.setInt(key, value);
    notifyListeners();
  }

  Future<void> putMap(String key, Map<String, dynamic> data) =>
      putText(key, jsonEncode(data));
  Future<void> putList(String key, List<String> values) async {
    await prefs.setStringList(key, values);
    notifyListeners();
  }

  Future<void> toggle(String key, String entry) {
    final values = list(key).toSet();
    if (!values.add(entry)) values.remove(entry);
    return putList(key, values.toList());
  }

  Map<String, dynamic> get place => map('place');
  bool get confirmedPlace => place.isNotEmpty;
  bool get showPlaceSetup =>
      !confirmedPlace && string('skippedPlaceSetup') != 'yes';
  String get city => place['city'] as String? ?? 'İstanbul';
  String get district => place['district'] as String? ?? '';
  String get country => place['country'] as String? ?? 'Türkiye';
  int get method => place['method'] as int? ?? (isTurkiye(country) ? 13 : 3);
  String get address =>
      [district, city, country].where((part) => part.isNotEmpty).join(', ');
  Map<String, dynamic> get fasts => map('fasts');
  Map<String, dynamic> get fastNotes => map('fastNotes');
  Map<String, dynamic> get alarms => map('alarms');
  int pagesOn(DateTime date) => number('reading-${dateKey(date)}');
  int prayersOn(DateTime date) => list(
    'prayer-${dateKey(date)}',
  ).toSet().intersection(trackedPrayers.toSet()).length;
  int get fastingDebt {
    int balance = number('oldDebt');
    final history = fasts.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    for (final entry in history) {
      if (entry.value == 'missed') balance++;
      if (entry.value == 'makeup' && balance > 0) balance--;
    }
    return balance;
  }

  Future<void> setFast(DateTime date, String status) async {
    final values = fasts;
    final key = dateKey(date);
    if (status.isEmpty) {
      values.remove(key);
    } else {
      values[key] = status;
    }
    await putMap('fasts', values);
  }

  DateTime get now {
    final samples = _months[_monthKey(DateTime.now())];
    final sample =
        samples?.firstOrNull ??
        _months.entries
            .where(
              (entry) =>
                  entry.key.startsWith('$address|$method|') &&
                  entry.value.isNotEmpty,
            )
            .firstOrNull
            ?.value
            .first;
    return sample == null ? DateTime.now() : tz.TZDateTime.now(sample.location);
  }

  String _monthKey(DateTime date) =>
      '$address|$method|${date.year}|${date.month}';
  PrayerDay? day(DateTime date) => _months[_monthKey(date)]
      ?.where((day) => dateKey(day.date) == dateKey(date))
      .firstOrNull;

  Future<bool> setPlace(
    String city,
    String district,
    String country,
    int method,
  ) async {
    final address = [
      district,
      city,
      country,
    ].where((part) => part.isNotEmpty).join(', ');
    final desired = {
      'city': city,
      'district': district,
      'country': country,
      'method': method,
    };
    try {
      await _loadMonth(now, address, method);
    } catch (_) {
      error =
          'Bu konum için vakit bulunamadı. Adresi ve internet bağlantını kontrol et.';
      notifyListeners();
      return false;
    }
    await putMap('place', desired);
    await refresh();
    return day(now) != null;
  }

  Future<void> refresh({bool force = false}) async {
    final revision = ++_revision;
    loading = true;
    error = null;
    notifyListeners();
    final initial = now;
    try {
      await month(initial, force: force);
      if (revision != _revision) return;
      final today = now;
      if (today.month != initial.month) await month(today, force: force);
      if (revision != _revision) return;
      notifyListeners();
      await month(DateTime(today.year, today.month + 1), force: force);
    } catch (_) {
      if (revision == _revision) {
        error =
            'Vakit verisi alınamadı. Bağlantıyı ve konum seçimini kontrol et.';
      }
    } finally {
      if (revision == _revision) {
        loading = false;
        notifyListeners();
      }
    }
  }

  Future<List<PrayerDay>> month(DateTime date, {bool force = false}) =>
      _loadMonth(date, address, method, force: force);

  Future<List<PrayerDay>> _loadMonth(
    DateTime date,
    String address,
    int method, {
    bool force = false,
  }) {
    final key = '$address|$method|${date.year}|${date.month}';
    final generation = _cacheGeneration;
    final cached = _months[key];
    if (!force && cached != null) return Future.value(cached);
    return _pending.putIfAbsent(key, () async {
      try {
        final path =
            'https://api.aladhan.com/v1/calendarByAddress/${date.year}/${date.month}';
        final uri = Uri.parse(
          path,
        ).replace(queryParameters: {'address': address, 'method': '$method'});
        final data = await fetch('calendar:$key', uri, force: force);
        final days = (data as List)
            .map((item) => PrayerDay(item as Map<String, dynamic>))
            .toList();
        final expected = DateTime(date.year, date.month + 1, 0).day;
        if (days.length != expected ||
            days.any(
              (day) =>
                  day.date.month != date.month ||
                  day.date.year != date.year ||
                  !trackedPrayers.every(
                    (key) => localTime(day.date, day.timing[key] ?? '') != null,
                  ),
            )) {
          await prefs.remove('calendar:$key');
          throw const FormatException('Eksik veya hatalı takvim');
        }
        days.first.location;
        if (generation == _cacheGeneration) _months[key] = days;
        return days;
      } finally {
        _pending.remove(key);
      }
    });
  }

  Future<dynamic> fetch(String key, Uri uri, {bool force = false}) async {
    final generation = _cacheGeneration;
    final cached = prefs.getString(key);
    if (cached != null && !force) return jsonDecode(cached);
    try {
      final response = await client
          .get(uri)
          .timeout(const Duration(seconds: 16));
      if (response.statusCode != 200) throw const FormatException('Ağ yanıtı');
      final body = jsonDecode(utf8.decode(response.bodyBytes));
      if (body['code'] != 200 || body['data'] == null) {
        throw const FormatException('Geçersiz veri');
      }
      final data = body['data'];
      if (generation == _cacheGeneration) {
        await prefs.setString(key, jsonEncode(data));
      }
      return data;
    } catch (_) {
      if (cached != null) return jsonDecode(cached);
      rethrow;
    }
  }

  Map<String, Object?> exportPersonalData() {
    final keys = prefs.getKeys().where(
      (key) =>
          !key.startsWith('calendar:') &&
          !key.startsWith('quran-') &&
          !key.startsWith('recitation:') &&
          !key.startsWith('alert'),
    );
    return {
      'format': 1,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'data': {for (final key in (keys.toList()..sort())) key: prefs.get(key)},
    };
  }

  Future<void> clearLocalData() async {
    _cacheGeneration++;
    _revision++;
    _months.clear();
    loading = false;
    error = null;
    await prefs.clear();
    notifyListeners();
  }

  bool ramadan(DateTime date, [PrayerDay? day]) {
    final key = dateKey(date);
    if (isTurkiye(country) && date.year >= 2026 && date.year <= 2035) {
      return turkiyeRamadan.any(
        (season) =>
            key.compareTo(season.start) >= 0 && key.compareTo(season.end) < 0,
      );
    }
    return (day ?? this.day(date))?.hijriMonth == 9;
  }

  bool threeMonths(DateTime date) {
    final key = dateKey(date);
    if (isTurkiye(country) &&
        key.compareTo('2026-12-10') >= 0 &&
        date.year <= 2035) {
      return turkiyeThreeMonths.any(
        (season) =>
            key.compareTo(season.start) >= 0 && key.compareTo(season.end) < 0,
      );
    }
    return const [7, 8, 9].contains(day(date)?.hijriMonth);
  }

  String? religiousDay(DateTime date) {
    if (isTurkiye(country) && date.year >= 2026 && date.year <= 2035) {
      return specialDays[dateKey(date)];
    }
    final entry = day(date);
    if (entry == null) return null;
    final number = int.tryParse(entry.hijri['day'].toString());
    return switch ((entry.hijriMonth, number)) {
      (1, 1) => 'Hicrî yılbaşı',
      (1, 10) => 'Aşure Günü',
      (7, 1) => 'Üç ayların başlangıcı',
      (8, 1) => 'Şaban ayının başlangıcı',
      (9, 1) => 'Ramazan başlangıcı',
      (10, 1) => 'Ramazan Bayramı',
      (12, 9) => 'Kurban Bayramı arifesi',
      (12, 10) => 'Kurban Bayramı',
      _ => null,
    };
  }

  ({String key, DateTime at})? nextPrayer() {
    final current = now;
    for (final date in [current, addDays(current, 1)]) {
      final entry = day(date);
      if (entry == null) continue;
      for (final key in trackedPrayers) {
        final time = entry.at(key);
        if (time != null && time.isAfter(current)) return (key: key, at: time);
      }
    }
    return null;
  }

  @override
  void dispose() {
    client.close();
    super.dispose();
  }
}
