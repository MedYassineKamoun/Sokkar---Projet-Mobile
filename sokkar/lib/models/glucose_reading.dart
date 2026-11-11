import '../services/glucose_units.dart';

/// Moment de la mesure, demandé à la saisie (F8).
enum MeasurementMoment {
  fasting('À jeun'),
  beforeMeal('Avant repas'),
  afterMeal('Après repas');

  const MeasurementMoment(this.label);

  final String label;

  static MeasurementMoment fromName(String? name) =>
      MeasurementMoment.values.firstWhere(
        (m) => m.name == name,
        orElse: () => MeasurementMoment.fasting,
      );
}

/// Une mesure de glycémie, saisie manuellement par le patient.
class GlucoseReading {
  const GlucoseReading({
    required this.mgPerDl,
    required this.moment,
    required this.takenAt,
    this.id,
    this.enteredUnit = GlucoseUnit.gPerL,
  });

  /// Construit une mesure à partir d'une valeur saisie dans [unit].
  factory GlucoseReading.entered({
    required double value,
    required GlucoseUnit unit,
    required MeasurementMoment moment,
    required DateTime takenAt,
  }) =>
      GlucoseReading(
        mgPerDl: GlucoseUnits.toMgPerDl(value, unit),
        moment: moment,
        takenAt: takenAt,
        enteredUnit: unit,
      );

  factory GlucoseReading.fromJson(Map<String, Object?> json) => GlucoseReading(
        mgPerDl: (json['mgPerDl'] as num).toDouble(),
        moment: MeasurementMoment.fromName(json['moment'] as String?),
        takenAt: DateTime.parse(json['takenAt'] as String),
        enteredUnit: GlucoseUnit.fromName(json['enteredUnit'] as String?),
      );

  /// Identifiant de la ligne en base. Nul tant que la mesure n'a pas été
  /// enregistrée : c'est SQLite qui l'attribue.
  final int? id;

  /// Valeur canonique : tous les seuils sont comparés en mg/dL.
  final double mgPerDl;

  final MeasurementMoment moment;
  final DateTime takenAt;

  /// Unité choisie par le patient, conservée pour réafficher sa saisie.
  final GlucoseUnit enteredUnit;

  String formatted([GlucoseUnit? unit]) =>
      GlucoseUnits.format(mgPerDl, unit ?? enteredUnit);

  Map<String, Object?> toJson() => <String, Object?>{
        'mgPerDl': mgPerDl,
        'moment': moment.name,
        'takenAt': takenAt.toIso8601String(),
        'enteredUnit': enteredUnit.name,
      };
}
