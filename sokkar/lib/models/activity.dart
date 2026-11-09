enum ActivityIntensity {
  light('Légère'),
  moderate('Modérée'),
  intense('Intense');

  const ActivityIntensity(this.label);

  final String label;
}

/// Une activité physique enregistrée au journal (F9).
class Activity {
  const Activity({
    required this.type,
    required this.durationMinutes,
    required this.intensity,
    required this.startedAt,
    this.glucoseBeforeMgPerDl,
  });

  /// « Marche », « Vélo d'appartement »...
  final String type;

  final int durationMinutes;
  final ActivityIntensity intensity;
  final DateTime startedAt;

  /// Glycémie relevée avant l'effort, quand elle est connue : c'est elle qui
  /// conditionne le conseil sportif (F6).
  final double? glucoseBeforeMgPerDl;
}
