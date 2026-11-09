import '../services/glucose_units.dart';

/// Moment de la mesure, demande à la saisie (F8).
enum MeasurementMoment {
  fasting('À jeun'),
  beforeMeal('Avant repas'),
  afterMeal('Après repas');

  const MeasurementMoment(this.label);

  final String label;
}

/// Une mesure de glycémie, saisie manuellement par le patient.
class GlucoseReading {
  const GlucoseReading({
    required this.mgPerDl,
    required this.moment,
    required this.takenAt,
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

  /// Valeur canonique : tous les seuils sont comparés en mg/dL.
  final double mgPerDl;

  final MeasurementMoment moment;
  final DateTime takenAt;

  /// Unite choisie par le patient, conservée pour réafficher sa saisie.
  final GlucoseUnit enteredUnit;

  String formatted([GlucoseUnit? unit]) =>
      GlucoseUnits.format(mgPerDl, unit ?? enteredUnit);
}
