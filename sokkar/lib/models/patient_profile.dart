import '../services/glucose_units.dart';

enum DiabetesType {
  type1('Diabète de type 1', 'Insulino-dépendant'),
  type2('Diabète de type 2', 'Le plus fréquent');

  const DiabetesType(this.label, this.hint);

  final String label;
  final String hint;

  static DiabetesType fromName(String? name) => DiabetesType.values.firstWhere(
        (t) => t.name == name,
        orElse: () => DiabetesType.type2,
      );
}

enum Treatment {
  insulin('Insuline', 'Injections ou pompe'),
  tablets('Comprimés', 'Traitement oral'),
  none('Aucun traitement', 'Régime et activité seuls');

  const Treatment(this.label, this.hint);

  final String label;
  final String hint;

  static Treatment fromName(String? name) => Treatment.values.firstWhere(
        (t) => t.name == name,
        orElse: () => Treatment.none,
      );
}

/// Mode d'administration de l'insuline.
///
/// Le cahier des charges ne demande jamais la dose, mais la distinction
/// injections / pompe change le seuil d'hyperglycémie persistante
/// (300 mg/dL contre 240 mg/dL, section 9).
enum InsulinDelivery {
  injections,
  pump,
  unknown;

  static InsulinDelivery fromName(String? name) =>
      InsulinDelivery.values.firstWhere(
        (d) => d.name == name,
        orElse: () => InsulinDelivery.unknown,
      );
}

/// Sexe du patient.
///
/// Demandé parce qu'il change les besoins énergétiques et la façon dont
/// une recommandation alimentaire se calibre : à poids et âge égaux, les
/// apports conseillés ne sont pas les mêmes. Ce n'est pas une donnée
/// d'identité — contrairement au nom, il part donc au modèle.
///
/// `unspecified` existe pour que la question reste répondable sans se
/// ranger dans une case : le questionnaire ne doit obliger personne.
enum Sex {
  female('Femme'),
  male('Homme'),
  unspecified('Sans préciser');

  const Sex(this.label);

  final String label;

  static Sex fromName(String? name) => Sex.values.firstWhere(
        (s) => s.name == name,
        orElse: () => Sex.unspecified,
      );
}

enum ActivityLevel {
  low('Faible'),
  moderate('Modérée'),
  high('Élevée');

  const ActivityLevel(this.label);

  final String label;

  static ActivityLevel? fromName(String? name) {
    for (final level in ActivityLevel.values) {
      if (level.name == name) {
        return level;
      }
    }
    return null;
  }
}

/// Profil rempli au questionnaire en 5 écrans (F2).
class PatientProfile {
  const PatientProfile({
    required this.diabetesType,
    required this.age,
    this.sex = Sex.unspecified,
    required this.weightKg,
    required this.heightCm,
    required this.treatment,
    this.insulinDelivery = InsulinDelivery.unknown,
    this.excludedFoods = const <String>[],
    this.activityLevel,
    this.preferredUnit = GlucoseUnit.gPerL,
  });

  factory PatientProfile.fromJson(Map<String, Object?> json) => PatientProfile(
        diabetesType: DiabetesType.fromName(json['diabetesType'] as String?),
        age: (json['age'] as num?)?.toInt() ?? 40,
        sex: Sex.fromName(json['sex'] as String?),
        weightKg: (json['weightKg'] as num?)?.toDouble() ?? 75,
        heightCm: (json['heightCm'] as num?)?.toDouble() ?? 170,
        treatment: Treatment.fromName(json['treatment'] as String?),
        insulinDelivery:
            InsulinDelivery.fromName(json['insulinDelivery'] as String?),
        excludedFoods: (json['excludedFoods'] as List<Object?>? ?? <Object?>[])
            .map((e) => e.toString())
            .toList(),
        activityLevel: ActivityLevel.fromName(json['activityLevel'] as String?),
        preferredUnit: GlucoseUnit.fromName(json['preferredUnit'] as String?),
      );

  final DiabetesType diabetesType;
  final int age;
  final Sex sex;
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

  PatientProfile copyWith({
    DiabetesType? diabetesType,
    int? age,
    Sex? sex,
    double? weightKg,
    double? heightCm,
    Treatment? treatment,
    InsulinDelivery? insulinDelivery,
    List<String>? excludedFoods,
    ActivityLevel? activityLevel,
    GlucoseUnit? preferredUnit,
  }) =>
      PatientProfile(
        diabetesType: diabetesType ?? this.diabetesType,
        age: age ?? this.age,
        sex: sex ?? this.sex,
        weightKg: weightKg ?? this.weightKg,
        heightCm: heightCm ?? this.heightCm,
        treatment: treatment ?? this.treatment,
        insulinDelivery: insulinDelivery ?? this.insulinDelivery,
        excludedFoods: excludedFoods ?? this.excludedFoods,
        activityLevel: activityLevel ?? this.activityLevel,
        preferredUnit: preferredUnit ?? this.preferredUnit,
      );

  Map<String, Object?> toJson() => <String, Object?>{
        'diabetesType': diabetesType.name,
        'age': age,
        'sex': sex.name,
        'weightKg': weightKg,
        'heightCm': heightCm,
        'treatment': treatment.name,
        'insulinDelivery': insulinDelivery.name,
        'excludedFoods': excludedFoods,
        'activityLevel': activityLevel?.name,
        'preferredUnit': preferredUnit.name,
      };

  /// Contexte envoyé au modèle.
  ///
  /// Le nom et l'e-mail n'y figurent pas et ne doivent jamais y figurer :
  /// l'identité du patient n'a aucune utilité pour la réponse (section 7).
  Map<String, Object?> toAiContext() => <String, Object?>{
        'typeDeDiabete': diabetesType.label,
        'age': age,
        'sexe': sex == Sex.unspecified ? null : sex.label,
        'poidsKg': weightKg,
        'tailleCm': heightCm,
        'traitement': treatment.label,
        'alimentsExclus': excludedFoods,
        'niveauActivite': activityLevel?.label,
        // Deux informations cliniques, pas d'identité : sous pompe, le
        // seuil d'hyperglycémie prolongée n'est pas le même, et l'unité
        // décide de la façon dont le modèle doit parler des chiffres.
        'administrationInsuline': insulinDelivery.name,
        'uniteDAffichage': preferredUnit.label,
      };
}
