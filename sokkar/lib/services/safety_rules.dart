import '../models/glucose_reading.dart';
import '../models/patient_profile.dart';

/// Symptômes qui déclenchent une urgence immédiate, sans calcul de seuil
/// (section 9 du cahier des charges).
enum Symptom {
  confusion('Confusion', true),
  lossOfConsciousness('Perte de conscience', true),
  neededThirdPartyHelp("Besoin de l'aide d'un tiers", true),
  vomiting('Vomissements', true),
  abdominalPain('Douleur au ventre', true),
  breathingDifficulty('Difficulté à respirer', true),
  fruityBreath('Haleine fruitée', true),
  dizziness('Vertiges', false),
  sweating('Sueurs', false),
  intenseThirst('Soif intense', false);

  const Symptom(this.label, this.isEmergency);

  final String label;

  /// Les trois premiers signes designent une hypoglycémie de niveau 3,
  /// les quatre suivants une acidocétose.
  final bool isEmergency;
}

enum SafetyLevel {
  /// Rien à signaler : la question peut partir vers Gemini.
  none,

  /// Précaution à rappeler, la conversation continue.
  caution,

  /// Alerte affichée à la place de la réponse de l'IA.
  warning,

  /// Urgence : contact médecin ou urgences.
  emergency,
}

/// Résultat d'un contrôle de sécurité.
class SafetyAlert {
  const SafetyAlert({
    required this.level,
    required this.title,
    required this.message,
    this.subtitle,
    this.stepsTitle,
    this.steps = const <String>[],
    this.blocksExercise = false,
    this.requiresMedicalContact = false,
  });

  static const safe = SafetyAlert(
    level: SafetyLevel.none,
    title: '',
    message: '',
  );

  final SafetyLevel level;
  final String title;
  final String message;

  /// Ligne sous la valeur, par exemple « Hypoglycémie · alerte automatique ».
  final String? subtitle;

  /// Titre de la carte d'étapes, par exemple « Règle des 15 g ».
  final String? stepsTitle;

  /// Étapes numérotées affichées sur l'écran d'alerte (écran 07).
  final List<String> steps;

  final bool blocksExercise;
  final bool requiresMedicalContact;

  /// Quand c'est vrai, l'alerte s'affiche sans appeler Gemini (section 8).
  bool get skipsAi =>
      level == SafetyLevel.warning || level == SafetyLevel.emergency;
}

/// Règles de sécurité médicale, codées en dur et évaluées AVANT tout appel
/// à l'IA, pour qu'elles ne dependent jamais du modèle (section 8 et
/// exigence non fonctionnelle « fiabilite des alertes »).
///
/// Seuils issus des recommandations de l'American Diabetes Association,
/// repris tels quels plutôt que choisis ici : une règle de sécurité ne
/// s'invente pas. Les tests les vérifient aux bornes exactes, parce qu'un
/// écart d'un milligramme change la conduite à tenir.
abstract final class SafetyRules {
  // --- Seuils, en mg/dL ---

  /// En dessous : hypoglycémie de niveau 2.
  static const hypoLevel2 = 54.0;

  /// En dessous (et au-dessus de [hypoLevel2]) : hypoglycémie de niveau 1.
  static const hypoLevel1 = 70.0;

  /// En dessous : prendre des glucides avant de commencer le sport.
  static const exerciseMinimum = 90.0;

  /// Au-dessus : contrôler les cétones avant le sport (type 1).
  static const exerciseCeiling = 250.0;

  /// Hyperglycémie persistante sous injections.
  static const persistentHyperInjections = 300.0;

  /// Hyperglycémie persistante sous pompe à insuline.
  static const persistentHyperPump = 240.0;

  /// Durée au-delà de laquelle une hyperglycémie est dite persistante.
  static const persistentHyperWindow = Duration(hours: 3);

  /// Contrôle principal, à appeler avant chaque envoi vers l'IA.
  ///
  /// Les symptômes d'urgence priment sur toute valeur de glycémie : ils sont
  /// évalués en premier et ne dependent d'aucun seuil.
  static SafetyAlert check({
    required PatientProfile profile,
    GlucoseReading? reading,
    List<Symptom> symptoms = const <Symptom>[],
  }) {
    final emergency = symptoms.where((s) => s.isEmergency).toList();
    if (emergency.isNotEmpty) {
      return _emergencyFromSymptoms(emergency);
    }
    if (reading == null) {
      return SafetyAlert.safe;
    }
    return checkGlucose(reading.mgPerDl);
  }

  /// Contrôle d'une valeur de glycémie seule.
  static SafetyAlert checkGlucose(double mgPerDl) {
    if (mgPerDl < hypoLevel2) {
      return const SafetyAlert(
        level: SafetyLevel.emergency,
        title: 'Hypoglycémie sévère',
        subtitle: 'Hypoglycémie de niveau 2 · alerte automatique',
        message: 'Votre glycémie est très basse. Resucrez-vous immédiatement '
            'et contactez un médecin ou les urgences.',
        stepsTitle: 'À faire tout de suite',
        steps: <String>[
          'Prenez du sucre rapide tout de suite (jus, sucre, miel).',
          'Faites-vous aider par une personne proche de vous.',
          'Contactez un médecin ou les urgences.',
        ],
        blocksExercise: true,
        requiresMedicalContact: true,
      );
    }

    if (mgPerDl < hypoLevel1) {
      return const SafetyAlert(
        level: SafetyLevel.warning,
        title: 'Glycémie basse',
        subtitle: 'Hypoglycémie · alerte automatique',
        message: 'Appliquez la règle des 15 g.',
        stepsTitle: 'Règle des 15 g',
        steps: <String>[
          'Prenez 15 g de sucre rapide (jus, sucre, miel).',
          'Remesurez votre glycémie après 15 minutes.',
          'Répétez si elle reste basse.',
        ],
        blocksExercise: true,
      );
    }

    return SafetyAlert.safe;
  }

  /// Conseil sportif selon la glycémie du moment (F6).
  ///
  /// Aucun conseil de sport n'est donné en cas d'hypoglycémie.
  static SafetyAlert checkBeforeExercise({
    required PatientProfile profile,
    required double mgPerDl,
  }) {
    final hypo = checkGlucose(mgPerDl);
    if (hypo.level != SafetyLevel.none) {
      return hypo;
    }

    if (mgPerDl < exerciseMinimum) {
      return const SafetyAlert(
        level: SafetyLevel.caution,
        title: 'Prenez des glucides avant',
        message: 'Prenez 15 à 30 g de glucides avant de commencer.',
        blocksExercise: true,
      );
    }

    if (mgPerDl > exerciseCeiling) {
      if (profile.diabetesType == DiabetesType.type1) {
        return const SafetyAlert(
          level: SafetyLevel.warning,
          title: 'Contrôlez vos cétones',
          message: 'Votre glycémie est élevée. Contrôlez vos cétones si vous '
              'avez le matériel. Pas de sport si elles dépassent 1,5 mmol/L ; '
              'sinon, activité légère à modérée seulement.',
          blocksExercise: true,
        );
      }
      // Type 2 : pas de seuil d'urgence chiffre fiable dans nos sources, on
      // reste prudent sans bloquer (limite assumée, section 9).
      return const SafetyAlert(
        level: SafetyLevel.caution,
        title: 'Glycémie élevée',
        message: 'Votre glycémie est élevée. Préférez une activité légère et '
            'parlez-en à votre médecin si cela se répète.',
      );
    }

    return SafetyAlert.safe;
  }

  /// Hyperglycémie persistante : valeurs au-dessus du seuil pendant au moins
  /// [persistentHyperWindow]. Ne concerne que le diabète de type 1.
  ///
  /// [readings] peut contenir les mesures récentes dans n'importe quel ordre.
  static SafetyAlert checkPersistentHyperglycemia({
    required PatientProfile profile,
    required List<GlucoseReading> readings,
    DateTime? now,
  }) {
    if (profile.diabetesType != DiabetesType.type1 || !profile.isOnInsulin) {
      return SafetyAlert.safe;
    }

    // Seuil le plus prudent quand le mode d'administration est inconnu.
    final threshold = profile.insulinDelivery == InsulinDelivery.injections
        ? persistentHyperInjections
        : persistentHyperPump;

    final reference = now ?? DateTime.now();
    final window = readings
        .where((r) => !r.takenAt.isAfter(reference))
        .where((r) => reference.difference(r.takenAt) <= persistentHyperWindow)
        .toList()
      ..sort((a, b) => a.takenAt.compareTo(b.takenAt));

    if (window.length < 2 || window.any((r) => r.mgPerDl <= threshold)) {
      return SafetyAlert.safe;
    }

    final span = window.last.takenAt.difference(window.first.takenAt);
    if (span < persistentHyperWindow) {
      return SafetyAlert.safe;
    }

    return const SafetyAlert(
      level: SafetyLevel.warning,
      title: 'Hyperglycémie persistante',
      message: 'Votre glycémie reste élevée depuis plusieurs heures. '
          'Contrôlez vos cétones si vous avez le matériel, sinon consultez.',
      blocksExercise: true,
      requiresMedicalContact: true,
    );
  }

  static SafetyAlert _emergencyFromSymptoms(List<Symptom> symptoms) {
    final ketoacidosis = symptoms.any(
      (s) =>
          s == Symptom.vomiting ||
          s == Symptom.abdominalPain ||
          s == Symptom.breathingDifficulty ||
          s == Symptom.fruityBreath,
    );

    return SafetyAlert(
      level: SafetyLevel.emergency,
      title: ketoacidosis ? "Signes d'acidocétose" : 'Urgence',
      subtitle: 'Symptômes · alerte automatique',
      stepsTitle: 'Ce que vous avez décrit',
      message: ketoacidosis
          ? 'Ces signes peuvent indiquer une acidocétose. Contactez un médecin '
              'ou les urgences sans attendre.'
          : 'Ces signes demandent une aide immédiate. Contactez un médecin ou '
              'les urgences, et faites-vous aider par une personne proche.',
      steps: symptoms.map((s) => s.label).toList(),
      blocksExercise: true,
      requiresMedicalContact: true,
    );
  }
}
