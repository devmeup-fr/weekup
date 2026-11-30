import 'package:shared_preferences/shared_preferences.dart';
import 'package:weekup/core/enums/storage_keys_enum.dart';
import 'package:weekup/models/vacation.dart';

/// Réglages globaux de l'application (persistés dans SharedPreferences).
class AppSettings {
  static const snoozeChoices = [5, 10, 15, 20, 30];
  static const maxSnoozeChoices = [1, 2, 3, 5, 10];
  static const fadeChoices = [0, 10, 30, 60];
  static const upcomingChoices = [0, 15, 30, 60, 120];
  static const silenceChoices = [0, 5, 10, 15, 30];

  final int snoozeMinutes;
  final int maxSnoozes;
  final int fadeSeconds;

  /// Délai de la notification « alarme imminente » (0 = désactivée).
  final int upcomingMinutes;

  /// Arrêt automatique d'une sonnerie sans réponse (0 = jamais).
  final int silenceAfterMinutes;

  const AppSettings({
    this.snoozeMinutes = 10,
    this.maxSnoozes = 3,
    this.fadeSeconds = 10,
    this.upcomingMinutes = 30,
    this.silenceAfterMinutes = 10,
  });

  /// Mode vacances en cours ou à venir, ou null s'il n'y en a pas.
  /// Sans date de début enregistrée (ancienne version), les vacances ont
  /// déjà commencé.
  static Future<Vacation?> vacation() async {
    final prefs = await SharedPreferences.getInstance();
    final endMs = prefs.getInt(PrefStorageKeys.vacationResumeAt.name);
    if (endMs == null) return null;
    final end = DateTime.fromMillisecondsSinceEpoch(endMs);
    if (!end.isAfter(DateTime.now())) {
      await setVacation(null);
      return null;
    }
    final startMs = prefs.getInt(PrefStorageKeys.vacationStart.name);
    return Vacation(
      start: startMs == null
          ? DateTime(2000)
          : DateTime.fromMillisecondsSinceEpoch(startMs),
      end: end,
    );
  }

  /// Enregistre les vacances ; null pour reprendre les alarmes.
  static Future<void> setVacation(Vacation? vacation) async {
    final prefs = await SharedPreferences.getInstance();
    if (vacation == null) {
      await prefs.remove(PrefStorageKeys.vacationResumeAt.name);
      await prefs.remove(PrefStorageKeys.vacationStart.name);
      return;
    }
    await prefs.setInt(
      PrefStorageKeys.vacationStart.name,
      vacation.start.millisecondsSinceEpoch,
    );
    await prefs.setInt(
      PrefStorageKeys.vacationResumeAt.name,
      vacation.end.millisecondsSinceEpoch,
    );
  }

  AppSettings copyWith({
    int? snoozeMinutes,
    int? maxSnoozes,
    int? fadeSeconds,
    int? upcomingMinutes,
    int? silenceAfterMinutes,
  }) {
    return AppSettings(
      snoozeMinutes: snoozeMinutes ?? this.snoozeMinutes,
      maxSnoozes: maxSnoozes ?? this.maxSnoozes,
      fadeSeconds: fadeSeconds ?? this.fadeSeconds,
      upcomingMinutes: upcomingMinutes ?? this.upcomingMinutes,
      silenceAfterMinutes: silenceAfterMinutes ?? this.silenceAfterMinutes,
    );
  }

  static Future<AppSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    const defaults = AppSettings();
    return AppSettings(
      snoozeMinutes: prefs.getInt(PrefStorageKeys.snoozeMinutes.name) ??
          defaults.snoozeMinutes,
      maxSnoozes:
          prefs.getInt(PrefStorageKeys.maxSnoozes.name) ?? defaults.maxSnoozes,
      fadeSeconds: prefs.getInt(PrefStorageKeys.fadeSeconds.name) ??
          defaults.fadeSeconds,
      upcomingMinutes: prefs.getInt(PrefStorageKeys.upcomingMinutes.name) ??
          defaults.upcomingMinutes,
      silenceAfterMinutes:
          prefs.getInt(PrefStorageKeys.silenceAfterMinutes.name) ??
              defaults.silenceAfterMinutes,
    );
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(PrefStorageKeys.snoozeMinutes.name, snoozeMinutes);
    await prefs.setInt(PrefStorageKeys.maxSnoozes.name, maxSnoozes);
    await prefs.setInt(PrefStorageKeys.fadeSeconds.name, fadeSeconds);
    await prefs.setInt(PrefStorageKeys.upcomingMinutes.name, upcomingMinutes);
    await prefs.setInt(
      PrefStorageKeys.silenceAfterMinutes.name,
      silenceAfterMinutes,
    );
  }
}
