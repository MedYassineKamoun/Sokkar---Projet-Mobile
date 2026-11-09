import '../models/activity.dart';
import '../models/glucose_reading.dart';
import '../models/meal.dart';
import '../models/patient_profile.dart';
import 'glucose_units.dart';

/// Données de démonstration, reprises des maquettes du dossier `Pages`.
///
/// Elles permettent de faire tourner les écrans avant que Firestore ne soit
/// branché (Objectif 2). Rien ici ne doit survivre à l'intégration réelle.
abstract final class DemoData {
  static const profile = PatientProfile(
    diabetesType: DiabetesType.type2,
    age: 54,
    weightKg: 82,
    heightCm: 175,
    treatment: Treatment.tablets,
    excludedFoods: <String>['Arachides', 'Porc'],
    activityLevel: ActivityLevel.moderate,
  );

  static DateTime get _today {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  /// Sept derniers jours de mesures, comme sur le graphique du journal.
  static List<GlucoseReading> get readings {
    const valuesGPerL = <double>[1.18, 1.31, 1.24, 1.47, 1.28, 1.35, 1.12];
    return <GlucoseReading>[
      for (var i = 0; i < valuesGPerL.length; i++)
        GlucoseReading.entered(
          value: valuesGPerL[i],
          unit: GlucoseUnit.gPerL,
          moment: MeasurementMoment.fasting,
          takenAt: _today
              .subtract(Duration(days: valuesGPerL.length - 1 - i))
              .add(const Duration(hours: 8, minutes: 12)),
        ),
    ];
  }

  static GlucoseReading get latestReading => readings.last;

  static List<Meal> get meals => <Meal>[
        Meal(
          label: 'Déjeuner',
          description: 'Couscous aux légumes, un verre d’eau',
          estimatedCarbsG: 55,
          eatenAt: _today.add(const Duration(hours: 13, minutes: 5)),
        ),
        Meal(
          label: 'Petit-déjeuner',
          description: 'Pain complet, fromage blanc, une pomme',
          estimatedCarbsG: 43,
          eatenAt: _today.add(const Duration(hours: 7, minutes: 45)),
        ),
      ];

  static List<Activity> get activities => <Activity>[
        Activity(
          type: 'Marche',
          durationMinutes: 25,
          intensity: ActivityIntensity.moderate,
          startedAt: _today.add(const Duration(hours: 17, minutes: 30)),
          glucoseBeforeMgPerDl: 112,
        ),
        Activity(
          type: 'Vélo d’appartement',
          durationMinutes: 20,
          intensity: ActivityIntensity.light,
          startedAt: _today.add(const Duration(hours: 9, minutes: 10)),
          glucoseBeforeMgPerDl: 105,
        ),
      ];
}
