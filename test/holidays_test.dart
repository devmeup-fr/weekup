import 'package:flutter_test/flutter_test.dart';
import 'package:weekup/models/alarm_model.dart';
import 'package:weekup/models/vacation.dart';
import 'package:weekup/utils/holidays.dart';

const weekdays = [true, true, true, true, true, false, false];

AlarmModel _weekdayAlarm({bool skipHolidays = true}) => AlarmModel(
      id: 1,
      time: DateTime(2026, 1, 1, 7),
      assetAudio: 'marimba.mp3',
      selectedDays: weekdays,
      skipHolidays: skipHolidays,
      createdAt: DateTime(2026, 1, 1),
      createdFor: DateTime(2026, 1, 1),
    );

void main() {
  test('dimanche de Pâques', () {
    expect(easterSunday(2025), DateTime(2025, 4, 20));
    expect(easterSunday(2026), DateTime(2026, 4, 5));
    expect(easterSunday(2027), DateTime(2027, 3, 28));
  });

  test('jours fériés mobiles et fixes 2026', () {
    expect(holidayOn(DateTime(2026, 4, 6)), Holiday.easterMonday);
    expect(holidayOn(DateTime(2026, 5, 14)), Holiday.ascension);
    expect(holidayOn(DateTime(2026, 5, 25)), Holiday.whitMonday);
    expect(holidayOn(DateTime(2026, 12, 25, 7, 30)), Holiday.christmas);
    expect(holidayOn(DateTime(2026, 12, 24)), isNull);
    expect(frenchHolidays(2026), hasLength(11));
  });

  test('pas de sonnerie le jour de Noël', () {
    final now = DateTime(2026, 12, 24, 8); // jeudi
    expect(
      _weekdayAlarm().getNextOccurrence(now: now),
      DateTime(2026, 12, 28, 7),
    );
    expect(
      _weekdayAlarm(skipHolidays: false).getNextOccurrence(now: now),
      DateTime(2026, 12, 25, 7),
    );
  });

  test('mode vacances : les récurrentes reprennent au retour', () {
    final now = DateTime(2026, 12, 18, 8);
    final vacation =
        Vacation.days(DateTime(2026, 12, 18), DateTime(2027, 1, 3));
    expect(
      _weekdayAlarm().upcomingOccurrences(2, now: now, vacation: vacation),
      [DateTime(2027, 1, 4, 7), DateTime(2027, 1, 5, 7)],
    );
  });

  test('mode vacances : une alarme ponctuelle sonne quand même', () {
    final now = DateTime(2026, 12, 18, 8);
    final flight = AlarmModel(
      id: 2,
      time: DateTime(2026, 1, 1, 5),
      assetAudio: 'marimba.mp3',
      selectedDays: List.filled(7, false),
      createdAt: now,
      createdFor: DateTime(2026, 12, 22),
    );
    expect(
      flight.getNextOccurrence(
          now: now,
          vacation:
              Vacation.days(DateTime(2026, 12, 18), DateTime(2027, 1, 3))),
      DateTime(2026, 12, 22, 5),
    );
  });

  test('planning : les occurrences exclues restent visibles et marquées', () {
    final alarm = _weekdayAlarm()
      ..skippedUntil = DateTime(2026, 12, 21, 7); // lundi sauté
    final list = alarm.occurrencesBetween(
      DateTime(2026, 12, 21),
      DateTime(2026, 12, 28),
      vacation: Vacation.days(DateTime(2026, 12, 21), DateTime(2026, 12, 23)),
    );
    expect(list.map((o) => (o.date.day, o.excludedBy)).toList(), [
      (21, OccurrenceExclusion.paused),
      (22, OccurrenceExclusion.paused),
      (23, OccurrenceExclusion.paused),
      (24, null),
      (25, OccurrenceExclusion.holiday),
    ]);
  });

  test('« sonne aussi en vacances » ignore la pause', () {
    final now = DateTime(2026, 12, 18, 8);
    final vacation =
        Vacation.days(DateTime(2026, 12, 18), DateTime(2027, 1, 3));
    final pills = _weekdayAlarm(skipHolidays: false)..ignoreVacation = true;
    expect(
      pills.getNextOccurrence(now: now, vacation: vacation),
      DateTime(2026, 12, 21, 7),
    );
    final week = pills.occurrencesBetween(
      DateTime(2026, 12, 21),
      DateTime(2026, 12, 26),
      vacation: vacation,
    );
    expect(week.every((o) => o.rings), isTrue);
  });

  test('« sonne aussi en vacances » respecte toujours les jours fériés', () {
    final alarm = _weekdayAlarm()..ignoreVacation = true;
    expect(
      alarm.getNextOccurrence(
        now: DateTime(2026, 12, 24, 8),
        vacation: Vacation.days(DateTime(2026, 12, 18), DateTime(2027, 1, 3)),
      ),
      DateTime(2026, 12, 28, 7),
    );
  });

  test('vacances à venir : les alarmes sonnent jusqu\'au premier jour', () {
    final now = DateTime(2026, 12, 14, 8); // lundi
    final vacation =
        Vacation.days(DateTime(2026, 12, 16), DateTime(2026, 12, 18));
    expect(
      _weekdayAlarm(skipHolidays: false)
          .upcomingOccurrences(4, now: now, vacation: vacation),
      [
        DateTime(2026, 12, 15, 7), // mardi, avant les vacances
        DateTime(2026, 12, 21, 7), // lundi suivant (mer.–ven. en pause)
        DateTime(2026, 12, 22, 7),
        DateTime(2026, 12, 23, 7),
      ],
    );
  });

  test('période de vacances : bornes incluses', () {
    final v = Vacation.days(DateTime(2026, 12, 16), DateTime(2026, 12, 18));
    expect(v.covers(DateTime(2026, 12, 15, 23, 59)), isFalse);
    expect(v.covers(DateTime(2026, 12, 16)), isTrue);
    expect(v.covers(DateTime(2026, 12, 18, 23, 59)), isTrue);
    expect(v.covers(DateTime(2026, 12, 19)), isFalse);
    expect(v.lastDay, DateTime(2026, 12, 18));
  });
}
