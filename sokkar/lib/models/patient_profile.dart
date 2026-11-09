import '../services/glucose_units.dart';

enum DiabetesType {
  type1('Diabète de type 1', 'Insulino-dépendant'),
  type2('Diabète de type 2', 'Le plus fréquent');

  const DiabetesType(this.label, this.hint);

  final String label;
  final String hint;
}

enum Treatment {
  insulin('Insuline', 'Injections ou pompe'),
  tablets('Comprimés', 'Traitement oral'),
  none('Aucun traitement', 'Régime et activité seuls');

  const Treatment(this.label, this.hint);

  final String label;
  final String hint;
}

/// Mode d'administration de l'insuline.
///
/// Le cahier des charges ne demande jamais la dose, mais la distinction
/// injections / pompe change le seuil d'hyperglycémie persistante
/// (300 mg/dL contre 240 mg/dL, section 9).
enum InsulinDelivery { injections, pump, unknown }

enum ActivityLevel {
  low('Faible'),
  moderate('Modérée'),
  high('Élevée');

  const ActivityLevel(this.label);

  final String label;
}

/// Profil rempli au questionnaire en 5 écrans (F2).
class PatientProfile {
  const PatientProfile({
    required this.diabetesType,
    required this.age,
    required this.weightKg,
    required this.heightCm,
    required this.treatment,
    this.insulinDelivery = InsulinDelivery.unknown,
    this.excludedFoods = const <String>[],
    this.activityLevel,
    this.preferredUnit = GlucoseUnit.gPerL,
  });

  final DiabetesType diabetesType;
  final int age;
  final double weightKg;
  final double heightCm;
  final Treatment treatment;
  final InsulinDelivery insulinDelivery;

  /// Allergies et aliments exclus : Sokkar ne les proposera jamais.
  final List<String> excludedFoods;

  /// Facultatif (F2).
  final ActivityLevel? activityLevel;

  final GlucoseUnit preferredUnit;

  bool get isOnInsulin => treatment == Treatment.insulin;

  /// Contexte envoyé à Gemini via la Cloud Function.
  ///
  /// Le nom et l'e-mail n'y figurent pas et ne doivent jamais y figurer :
  /// l'identite du patient n'à aucune utilite pour la réponse (section 7).
  Map<String, Object?> toAiContext() => <String, Object?>{
        'typeDeDiabete': diabetesType.label,
        'âge': age,
        'poidsKg': weightKg,
        'tailleCm': heightCm,
        'traitement': treatment.label,
        'alimentsExclus': excludedFoods,
        'niveauActivite': activityLevel?.label,
      };
}
