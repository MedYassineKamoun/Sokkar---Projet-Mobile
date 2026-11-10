enum ActivityIntensity {
  light('Légère'),
  moderate('Modérée'),
  intense('Intense');

  const ActivityIntensity(this.label);

  final String label;

  static ActivityIntensity fromName(String? name) =>
      ActivityIntensity.values.firstWhere(
        (i) => i.name == name,
        orElse: () => ActivityIntensity.moderate,
      );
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

  factory Activity.fromJson(Map<String, Object?> json) => Activity(
        type: json['type'] as String? ?? '',
        durationMinutes: (json['durationMinutes'] as num?)?.toInt() ?? 0,
        intensity: ActivityIntensity.fromName(json['intensity'] as String?),
        startedAt: DateTime.parse(json['startedAt'] as String),
        glucoseBeforeMgPerDl:
            (json['glucoseBeforeMgPerDl'] as num?)?.toDouble(),
      );

  /// « Marche », « Vélo d'appartement »...
  final String type;

  final int durationMinutes;
  final ActivityIntensity intensity;
  final DateTime startedAt;

  /// Glycémie relevée avant l'effort, quand elle est connue : c'est elle qui
  /// conditionne le conseil sportif (F6).
  final double? glucoseBeforeMgPerDl;

  Map<String, Object?> toJson() => <String, Object?>{
        'type': type,
        'durationMinutes': durationMinutes,
        'intensity': intensity.name,
        'startedAt': startedAt.toIso8601String(),
        'glucoseBeforeMgPerDl': glucoseBeforeMgPerDl,
      };

  /// Propositions courantes, pour éviter au patient de tout taper.
  static const suggestions = <String>[
    'Marche',
    'Course',
    'Vélo',
    'Vélo d’appartement',
    'Natation',
    'Football',
    'Musculation',
    'Ménage',
    'Jardinage',
  ];
}
