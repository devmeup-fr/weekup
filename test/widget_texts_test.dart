import 'package:flutter_test/flutter_test.dart';
import 'package:weekup/models/alarm_model.dart';
import 'package:weekup/services/next_alarm_widget_service.dart';

void main() {
  const texts = NextAlarmWidgetTexts(
    header: 'Prochaine alarme',
    empty: 'Aucune alarme active',
    today: "Aujourd'hui",
    tomorrow: 'Demain',
    snooze: 'Rappel différé',
    locale: 'fr',
    once: 'Une fois',
    everyday: 'Tous les jours',
    weekdays: 'En semaine',
    weekend: 'Le week-end',
    everyNWeeks: '1 semaine sur {weeks}',
  );

  AlarmModel alarm(List<bool> days, {int weeks = 1}) => AlarmModel(
        id: 1,
        time: DateTime(2026, 1, 1, 7),
        assetAudio: 'marimba.mp3',
        selectedDays: days,
        recurrenceWeeks: weeks,
      );

  test('répétition affichée par le widget', () {
    expect(texts.schedule(alarm(List.filled(7, false))), 'Une fois');
    expect(texts.schedule(alarm(List.filled(7, true))), 'Tous les jours');
    expect(
      texts.schedule(alarm([true, true, true, true, true, false, false])),
      'En semaine',
    );
    expect(
      texts.schedule(
          alarm([false, false, false, false, false, true, true], weeks: 2)),
      'Le week-end · 1 semaine sur 2',
    );
    // Jours quelconques : les bulles du widget les montrent déjà
    expect(
      texts.schedule(
          alarm([true, false, true, false, false, false, false], weeks: 3)),
      '1 semaine sur 3',
    );
  });

  test('textes en cache d\'une version précédente : valeurs par défaut', () {
    final back = NextAlarmWidgetTexts.fromMap({
      'header': 'Prochaine alarme',
      'empty': 'Aucune alarme active',
      'today': "Aujourd'hui",
      'tomorrow': 'Demain',
      'snooze': 'Rappel différé',
      'locale': 'fr',
    });
    expect(back.dayLetters, hasLength(7));
    expect(back.everyNWeeks, contains('{weeks}'));
  });
}
