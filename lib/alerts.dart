import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/timezone.dart' as tz;

import 'model.dart';

class Alerts {
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  Future<void> _queue = Future.value();
  Future<void>? _initializing;
  final readingOpened = ValueNotifier<int>(0);
  static const _widget = MethodChannel('com.riadmobile.ibadet/widget');

  Future<void> initialize() =>
      _initializing ??= _setup().catchError((Object error, StackTrace trace) {
        _initializing = null;
        Error.throwWithStackTrace(error, trace);
      });

  Future<void> _setup() async {
    await _plugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('ic_notice'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (response) => _open(response.payload),
    );
    final launched = await _plugin.getNotificationAppLaunchDetails();
    if (launched?.didNotificationLaunchApp == true) {
      _open(launched?.notificationResponse?.payload);
    }
    final zone = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(zone));
  }

  void _open(String? payload) {
    if (payload == null) return;
    try {
      final decoded = jsonDecode(payload);
      if (decoded is List && decoded.lastOrNull == 'reading') {
        readingOpened.value++;
      }
    } on FormatException {
      // Earlier installations might have notifications without this payload.
    }
  }

  Future<bool> request() async {
    await initialize();
    if (Platform.isAndroid) {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      return await android?.requestNotificationsPermission() ?? false;
    }
    if (Platform.isIOS) {
      return await _plugin
              .resolvePlatformSpecificImplementation<
                IOSFlutterLocalNotificationsPlugin
              >()
              ?.requestPermissions(alert: true, sound: true) ??
          false;
    }
    return false;
  }

  Future<void> sync(AppState state) {
    final work = _queue.then((_) => _sync(state));
    _queue = work.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return work;
  }

  Future<void> _sync(AppState state) async {
    if (!Platform.isAndroid && !Platform.isIOS) return;
    final now = state.now;
    final days = <PrayerDay>[];
    for (int offset = 0; offset < (Platform.isAndroid ? 31 : 14); offset++) {
      final day = state.day(addDays(now, offset));
      if (day != null) days.add(day);
    }
    final widgetDays = [
      for (final day in days.take(9))
        for (final key in trackedPrayers)
          if (day.at(key) case final time?)
            {
              'name': prayers[key]!,
              'time': clockText(time),
              'at': time.millisecondsSinceEpoch ~/ 1000,
            },
    ];
    try {
      await _widget.invokeMethod<void>('update', {
        'place': state.address,
        'times': widgetDays,
      });
    } on MissingPluginException {
      // Native app extension may be disabled in a development build.
    }

    await initialize();
    final events = <_Event>[];
    final alarms = state.alarms;
    final quiet = state.string('quiet') == 'on';
    for (final day in days) {
      for (final key in trackedPrayers) {
        final time = day.at(key);
        final sound = alarms[key] as String? ?? 'off';
        if (sound == 'off' || time == null) continue;
        final lead = state.number('lead-$key');
        events.add(
          _Event(
            time.subtract(Duration(minutes: lead)),
            prayers[key]!,
            lead == 0 ? 'Namaz vakti' : 'Namaz vaktine $lead dakika kaldı',
            quiet ? 'silent' : sound,
          ),
        );
      }
      final fasting =
          state.ramadan(day.date, day) ||
          state.fasts[dateKey(day.date)] == 'planned';
      if (fasting) {
        final dawn = day.at('Fajr');
        final sunset = day.at('Maghrib');
        final sahur = state.number('sahur');
        if (dawn != null && sahur > 0) {
          events.add(
            _Event(
              dawn.subtract(Duration(minutes: sahur)),
              'Sahur',
              'İmsak ${clockText(dawn)}',
              quiet ? 'silent' : 'tone',
            ),
          );
        }
        if (sunset != null && state.string('iftar') == 'on') {
          events.add(
            _Event(
              sunset,
              'İftar vakti',
              state.address,
              quiet ? 'silent' : 'tone',
            ),
          );
        }
      }
    }

    final reminders = state.map('reminders');
    for (final entry in reminders.entries) {
      final reminder = entry.value as Map;
      final time = DateTime.tryParse(reminder['at'] as String);
      if (time != null) {
        events.add(
          _Event(
            time,
            reminder['title'] as String,
            'Hatırlatıcın',
            quiet ? 'silent' : 'tone',
            priority: true,
          ),
        );
      }
    }
    final readingClock = state.string('readingReminder');
    final deviceNow = tz.TZDateTime.now(tz.local);
    final localReading = localTime(deviceNow, readingClock);
    if (localReading != null) {
      var next = tz.TZDateTime(
        tz.local,
        deviceNow.year,
        deviceNow.month,
        deviceNow.day,
        localReading.hour,
        localReading.minute,
      );
      if (!next.isAfter(deviceNow)) {
        next = tz.TZDateTime(
          tz.local,
          deviceNow.year,
          deviceNow.month,
          deviceNow.day + 1,
          localReading.hour,
          localReading.minute,
        );
      }
      events.add(
        _Event(
          next,
          'Kur’an okuma vaktin',
          'Hazır olduğunda kaldığın yerden devam et.',
          quiet ? 'silent' : 'tone',
          priority: true,
          daily: true,
        ),
      );
    }
    final friday = state.map('friday');
    final fridayClock = friday['time'] as String?;
    if (fridayClock != null) {
      final location = days.firstOrNull?.location ?? tz.local;
      for (int offset = 0; offset < 15; offset++) {
        final date = addDays(now, offset);
        if (date.weekday != DateTime.friday) continue;
        final local = localTime(date, fridayClock);
        if (local == null) continue;
        final time = tz.TZDateTime(
          location,
          local.year,
          local.month,
          local.day,
          local.hour,
          local.minute,
        );
        final lead = friday['lead'] as int? ?? 20;
        events.add(
          _Event(
            time.subtract(Duration(minutes: lead)),
            'Cuma için çıkış vakti',
            friday['place'] as String? ?? '',
            quiet ? 'silent' : 'tone',
            priority: true,
          ),
        );
      }
    }

    final pending =
        events.where((event) => event.at.isAfter(DateTime.now())).toList()
          ..sort((left, right) => left.at.compareTo(right.at));
    final exact =
        await _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
            ?.canScheduleExactNotifications() ??
        false;
    final personal = pending.where((event) => event.priority).take(20).toList();
    final plan = [
      ...personal,
      ...pending
          .where((event) => !event.priority)
          .take((Platform.isIOS ? 60 : 250) - personal.length),
    ];
    final current = {
      for (final entry in await _plugin.pendingNotificationRequests())
        entry.id: entry.payload,
    };
    final expected = <int, _Event>{};
    for (final event in plan) {
      var id = event.id;
      while (expected.containsKey(id)) {
        id = id == 0x3fffffff ? 100 : id + 1;
      }
      expected[id] = event;
    }
    final keepCachedTimes =
        days.isEmpty && state.confirmedPlace && state.error != null;
    final obsolete = current.keys.where(
      (id) =>
          !expected.containsKey(id) &&
          !(keepCachedTimes && current[id]?.contains('"vakit"') == true),
    );
    // iOS limits pending requests. Make space before adding replacements.
    if (Platform.isIOS) {
      for (final id in obsolete) {
        await _plugin.cancel(id);
      }
    }
    for (final MapEntry(key: id, value: event) in expected.entries) {
      final fingerprint = event.fingerprint(exact);
      if (current[id] == fingerprint) continue;
      final azan = event.sound == 'azan';
      final audible = event.sound != 'silent';
      await _plugin.zonedSchedule(
        id,
        event.title,
        event.body,
        tz.TZDateTime.from(event.at, tz.local),
        NotificationDetails(
          android: AndroidNotificationDetails(
            'reminder_${event.sound}',
            switch (event.sound) {
              'azan' => 'Ezan',
              'silent' => 'Sessiz hatırlatıcı',
              _ => 'Sesli hatırlatıcı',
            },
            importance: Importance.high,
            priority: Priority.high,
            playSound: audible,
            sound: azan
                ? const RawResourceAndroidNotificationSound('ezan')
                : null,
          ),
          iOS: DarwinNotificationDetails(
            presentSound: audible,
            sound: azan ? 'ezan.caf' : null,
          ),
        ),
        androidScheduleMode: exact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: event.daily ? DateTimeComponents.time : null,
        payload: fingerprint,
      );
    }
    if (Platform.isAndroid) {
      for (final id in obsolete) {
        await _plugin.cancel(id);
      }
    }
  }

  Future<bool> exactPermission() async {
    await initialize();
    return await _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
            ?.requestExactAlarmsPermission() ??
        false;
  }
}

class _Event {
  const _Event(
    this.at,
    this.title,
    this.body,
    this.sound, {
    this.priority = false,
    this.daily = false,
  });
  final DateTime at;
  final String title;
  final String body;
  final String sound;
  final bool priority;
  final bool daily;

  int get id {
    final stamp = daily ? 'daily' : at.millisecondsSinceEpoch;
    var hash = 11;
    for (final code in '$title|$stamp'.codeUnits) {
      hash = (hash * 31 + code) & 0x3fffffff;
    }
    return hash < 100 ? hash + 100 : hash;
  }

  String fingerprint(bool exact) => jsonEncode([
    priority ? 'kişisel' : 'vakit',
    title,
    body,
    sound,
    exact,
    daily ? [at.hour, at.minute, tz.local.name] : at.millisecondsSinceEpoch,
    if (daily) 'reading',
  ]);
}
