/// Période de vacances : les alarmes récurrentes ne sonnent pas entre
/// [start] (minuit du premier jour) et [end] (minuit du lendemain du dernier
/// jour, moment où elles reprennent).
class Vacation {
  final DateTime start;
  final DateTime end;

  const Vacation({required this.start, required this.end});

  /// Du [firstDay] au [lastDay] inclus.
  factory Vacation.days(DateTime firstDay, DateTime lastDay) => Vacation(
        start: DateTime(firstDay.year, firstDay.month, firstDay.day),
        end: DateTime(lastDay.year, lastDay.month, lastDay.day + 1),
      );

  DateTime get firstDay => start;

  DateTime get lastDay => DateTime(end.year, end.month, end.day - 1);

  /// Vrai si [t] tombe pendant les vacances.
  bool covers(DateTime t) => !t.isBefore(start) && t.isBefore(end);

  /// Vrai si les vacances ont commencé à [now] (et ne sont pas finies).
  bool isOngoing([DateTime? now]) => covers(now ?? DateTime.now());
}
