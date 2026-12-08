import 'dart:convert';
import 'dart:io';

import 'package:alarm/service/alarm_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:weekup/models/alarm_model.dart';
import 'package:weekup/models/vacation.dart';
import 'package:weekup/services/alarm_service.dart';

/// Textes du widget, résolus avec un BuildContext.
class NextAlarmWidgetTexts {
  final String header;
  final String empty;
  final String today;
  final String tomorrow;
  final String snooze;
  final String locale;

  /// Résumé de la répétition, comme sur les tuiles de l'app.
  final String once;
  final String everyday;
  final String weekdays;
  final String weekend;

  /// « 1 semaine sur {weeks} ».
  final String everyNWeeks;

  /// Initiales des jours, du lundi au dimanche.
  final List<String> dayLetters;

  /// Bouton du mode vacances.
  final String vacation;

  /// « En vacances jusqu'à {day} inclus ».
  final String vacationOn;

  /// « Vacances prévues : {from} → {to} ».
  final String vacationPlanned;

  /// Titre de la semaine (grand widget) et jour sans alarme.
  final String week;
  final String noAlarm;

  /// Bouton qui ignore la prochaine sonnerie (ou annule le rappel différé).
  final String ignore;

  const NextAlarmWidgetTexts({
    required this.header,
    required this.empty,
    required this.today,
    required this.tomorrow,
    required this.snooze,
    required this.locale,
    this.once = 'Once',
    this.everyday = 'Every day',
    this.weekdays = 'Weekdays',
    this.weekend = 'Weekends',
    this.everyNWeeks = '1 week in {weeks}',
    this.dayLetters = const ['M', 'T', 'W', 'T', 'F', 'S', 'S'],
    this.vacation = 'Vacation',
    this.vacationOn = 'On vacation until {day}',
    this.vacationPlanned = 'Vacation: {from} → {to}',
    this.week = 'Planning',
    this.noAlarm = 'No alarm',
    this.ignore = 'Dismiss',
  });

  Map<String, dynamic> toMap() => {
        'header': header,
        'empty': empty,
        'today': today,
        'tomorrow': tomorrow,
        'snooze': snooze,
        'locale': locale,
        'once': once,
        'everyday': everyday,
        'weekdays': weekdays,
        'weekend': weekend,
        'everyNWeeks': everyNWeeks,
        'dayLetters': dayLetters,
        'vacation': vacation,
        'vacationOn': vacationOn,
        'vacationPlanned': vacationPlanned,
        'week': week,
        'noAlarm': noAlarm,
        'ignore': ignore,
      };

  factory NextAlarmWidgetTexts.fromMap(Map<String, dynamic> m) {
    // Textes mis en cache par une version précédente : valeurs par défaut
    const d = NextAlarmWidgetTexts(
        header: '', empty: '', today: '', tomorrow: '', snooze: '', locale: '');
    String s(String key, String fallback) => m[key] as String? ?? fallback;
    return NextAlarmWidgetTexts(
      header: m['header'] as String,
      empty: m['empty'] as String,
      today: m['today'] as String,
      tomorrow: m['tomorrow'] as String,
      snooze: m['snooze'] as String,
      locale: m['locale'] as String,
      once: s('once', d.once),
      everyday: s('everyday', d.everyday),
      weekdays: s('weekdays', d.weekdays),
      weekend: s('weekend', d.weekend),
      everyNWeeks: s('everyNWeeks', d.everyNWeeks),
      dayLetters: (m['dayLetters'] as List?)?.cast<String>() ?? d.dayLetters,
      vacation: s('vacation', d.vacation),
      vacationOn: s('vacationOn', d.vacationOn),
      vacationPlanned: s('vacationPlanned', d.vacationPlanned),
      week: s('week', d.week),
      noAlarm: s('noAlarm', d.noAlarm),
      ignore: s('ignore', d.ignore),
    );
  }

  /// Répétition d'une alarme : « En semaine », « 1 semaine sur 2 »… Vide
  /// pour des jours quelconques, que les bulles du widget montrent déjà.
  String schedule(AlarmModel alarm) {
    if (alarm.isSnooze) return '';
    if (alarm.isOneShot) return once;
    final d = alarm.selectedDays;
    var days = '';
    if (alarm.isDaily) {
      days = everyday;
    } else if (d.sublist(0, 5).every((x) => x) && !d[5] && !d[6]) {
      days = weekdays;
    } else if (d.sublist(0, 5).every((x) => !x) && d[5] && d[6]) {
      days = weekend;
    }
    if (alarm.recurrenceWeeks > 1) {
      final weeks =
          everyNWeeks.replaceAll('{weeks}', '${alarm.recurrenceWeeks}');
      days = days.isEmpty ? weeks : '$days · $weeks';
    }
    return days;
  }
}

/// Widget Android « Prochaine alarme » (voir NextAlarmWidget.kt), en trois
/// tailles : l'heure seule, la prochaine alarme en détail, et la semaine.
class NextAlarmWidgetService {
  static const String qualifiedAndroidName =
      'com.devmeup.my_alarms.NextAlarmWidget';
  static const int maxEntries = 20;

  /// Jours enregistrés pour la vue semaine : 7 affichés, plus 2 de marge si
  /// l'app n'est pas rouverte (le widget saute les jours passés).
  static const int weekDays = 9;

  /// [occurrences] : sonneries à venir, toutes alarmes confondues.
  static Future<void> update({
    required List<AlarmModel> alarms,
    required List<({DateTime date, AlarmModel alarm})> occurrences,
    required NextAlarmWidgetTexts texts,
    Vacation? vacation,
  }) async {
    if (kIsWeb || !Platform.isAndroid) return;

    final sorted = [...occurrences]..sort((a, b) => a.date.compareTo(b.date));
    final next = sorted.take(maxEntries).toList();
    // Moteur d'arrière-plan (bouton du widget ou d'une notification, app
    // fermée) : les formats de date de la langue n'y sont pas encore chargés.
    await initializeDateFormatting(texts.locale);
    final dayFormat = DateFormat('EEE d MMM', texts.locale);
    final timeFormat = DateFormat('HH:mm');

    String label(AlarmModel a) =>
        a.isSnooze ? texts.snooze : (a.hasTitle ? a.title! : '');

    final entries = [
      for (final o in next)
        {
          't': o.date.millisecondsSinceEpoch,
          // Pour le bouton « Ignorer » (onNextAlarmWidgetAction)
          'id': o.alarm.id,
          'snooze': o.alarm.isSnooze,
          'time': timeFormat.format(o.date),
          'day': dayFormat.format(o.date),
          'label': label(o.alarm),
          'schedule': texts.schedule(o.alarm),
          // Bulles des jours : seulement pour une alarme répétée
          'days': o.alarm.isSnooze || o.alarm.isOneShot
              ? ''
              : o.alarm.selectedDays.map((on) => on ? '1' : '0').join(),
        },
    ];

    // Semaine à la manière du planning, sonneries exclues comprises
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final week = [
      for (var i = 0; i < weekDays; i++)
        _day(
          DateTime(today.year, today.month, today.day + i),
          alarms,
          sorted,
          vacation,
          dayFormat,
          timeFormat,
          label,
        ),
    ];

    await HomeWidget.saveWidgetData<String>('entries', jsonEncode(entries));
    await HomeWidget.saveWidgetData<String>('week', jsonEncode(week));
    await HomeWidget.saveWidgetData<String>(
      'vacation',
      vacation == null
          ? null
          : jsonEncode({
              'start': vacation.start.millisecondsSinceEpoch,
              'end': vacation.end.millisecondsSinceEpoch,
              'first': dayFormat.format(vacation.firstDay),
              'last': dayFormat.format(vacation.lastDay),
            }),
    );
    await HomeWidget.saveWidgetData<String>('texts', jsonEncode(texts.toMap()));
    await HomeWidget.updateWidget(qualifiedAndroidName: qualifiedAndroidName);

    // Rafraîchir juste après chaque sonnerie, à minuit (« Demain » devient
    // « Aujourd'hui ») et au début / à la fin des vacances, même si l'app
    // n'est pas rouverte.
    final times = <DateTime>{
      for (final o in next) o.date.add(const Duration(minutes: 1)),
      for (var d = 1; d <= 2; d++) DateTime(now.year, now.month, now.day + d),
      if (vacation != null) ...[vacation.start, vacation.end],
    }.where((t) => t.isAfter(now)).toList()
      ..sort();
    await HomeWidget.scheduleWidgetUpdates(
      times,
      qualifiedAndroidName: qualifiedAndroidName,
    );
  }

  static Map<String, dynamic> _day(
    DateTime day,
    List<AlarmModel> alarms,
    List<({DateTime date, AlarmModel alarm})> occurrences,
    Vacation? vacation,
    DateFormat dayFormat,
    DateFormat timeFormat,
    String Function(AlarmModel) label,
  ) {
    final end = DateTime(day.year, day.month, day.day + 1);
    final items = <({DateTime date, String label, bool off})>[
      for (final a in alarms.where((a) => !a.isSnooze))
        for (final o in a.occurrencesBetween(day, end, vacation: vacation))
          (date: o.date, label: label(a), off: !o.rings),
      for (final o in occurrences.where((o) =>
          o.alarm.isSnooze && !o.date.isBefore(day) && o.date.isBefore(end)))
        (date: o.date, label: label(o.alarm), off: false),
    ]..sort((a, b) => a.date.compareTo(b.date));

    return {
      't': day.millisecondsSinceEpoch,
      'day': dayFormat.format(day),
      'vacation': vacation?.covers(day) ?? false,
      'items': [
        for (final i in items)
          {'time': timeFormat.format(i.date), 'label': i.label, 'off': i.off},
      ],
    };
  }
}

/// Bouton « Ignorer » du widget (`weekup://ignore?id=…&t=…&snooze=…`),
/// exécuté par home_widget dans un moteur Flutter d'arrière-plan, sans
/// ouvrir l'app : comme le bouton de la notification « alarme imminente »,
/// la sonnerie est sautée (une alarme ponctuelle est désactivée) ; un rappel
/// différé est annulé. La replanification met le widget à jour.
@pragma('vm:entry-point')
Future<void> onNextAlarmWidgetAction(Uri? uri) async {
  if (uri == null || uri.host != 'ignore') return;
  final id = int.tryParse(uri.queryParameters['id'] ?? '');
  final t = int.tryParse(uri.queryParameters['t'] ?? '');
  if (id == null || t == null) return;

  final texts = await AlarmNotificationTexts.cached();
  if (texts == null) return;
  await AlarmStorage.init();
  final service = AlarmService();
  if (uri.queryParameters['snooze'] == 'true') {
    await service.clearSnoozesWith(texts);
  } else {
    await service.ignoreOccurrence(
      id,
      DateTime.fromMillisecondsSinceEpoch(t),
    );
    await service.syncAlarms(texts);
  }
}
