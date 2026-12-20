import 'dart:math';

import '../models/activity.dart';
import '../models/glucose_reading.dart';
import '../models/meal.dart';
import '../models/patient_profile.dart';
import '../services/glucose_units.dart';

/// Un patient fictif, avec trois semaines de journal derrière lui.
///
/// Un journal vide ne montre rien : le graphique est plat, la moyenne sur
/// sept jours n'a pas de valeur, l'historique est une page blanche. Saisir
/// trois semaines de mesures à la main avant chaque démonstration n'étant
/// pas raisonnable, ce jeu les fabrique.
///
/// Trois précautions, qui expliquent la forme du fichier :
///
/// - les dates sont relatives au moment du chargement. Le graphique des
///   sept derniers jours est donc toujours garni, et le restera dans six
///   mois ;
/// - le tirage est déterministe — `Random` reçoit une graine fixe. Deux
///   chargements donnent exactement le même journal, ce qui rend une
///   démonstration répétable et un test possible ;
/// - **aucune estimation de glucides n'est écrite ici.** Les repas arrivent
///   sans chiffre. C'est l'agent qui les estime au chargement, à partir de
///   la vraie base d'aliments, exactement comme pour un repas décrit par le
///   patient. Écrire ces valeurs à la main reviendrait à montrer des
///   chiffres que l'application ne sait pas produire.
///
/// Même raison pour le chat : les questions sont ici, pas les réponses.
abstract final class JeuDeDemonstration {
  /// L'adresse du compte de démonstration.
  ///
  /// Elle n'ouvre rien : il n'existe aucun compte de démonstration tant
  /// qu'on ne s'y connecte pas. La première connexion le *crée* sur
  /// l'appareil, avec son journal. Ces identifiants ne sont donc pas un
  /// secret — ils ne donnent accès qu'à des données inventées, sur la
  /// machine de celui qui les tape — et peuvent figurer dans le dépôt.
  static const email = 'demo@sokkar.tn';

  /// Huit caractères : le minimum que l'inscription exige.
  static const motDePasse = 'demo2026';

  /// Identité du patient fictif. Elle ne part jamais vers le modèle — elle
  /// n'est là que pour que l'application montre un vrai nom à l'écran.
  static const prenom = 'Karim';
  static const nom = 'Ben Salah';

  /// Assez pour que l'historique ait une forme, assez peu pour que le
  /// chargement reste instantané.
  static const joursDHistorique = 21;

  /// Graine fixe : le même journal à chaque chargement.
  static const _graine = 20261219;

  /// Jour, dans le passé, de l'hypoglycémie du scénario. Deux endroits en
  /// dépendent — la mesure et la conversation qui la suit — et ils doivent
  /// tomber le même jour.
  static const reculHypoglycemie = 4;

  static const profil = PatientProfile(
    diabetesType: DiabetesType.type2,
    age: 54,
    sex: Sex.male,
    weightKg: 82,
    heightCm: 171,
    treatment: Treatment.tablets,
    excludedFoods: <String>['arachides', 'crustacés'],
    activityLevel: ActivityLevel.moderate,
    preferredUnit: GlucoseUnit.gPerL,
  );

  /// Trois mesures par jour, plus deux journées marquantes.
  ///
  /// Les valeurs sont tirées en mg/dL entières, donc rondes à deux
  /// décimales en g/L : c'est ce qu'un patient tape réellement.
  static List<GlucoseReading> mesures(DateTime maintenant) {
    final alea = Random(_graine);
    final minuit = _minuit(maintenant);
    final mesures = <GlucoseReading>[];

    double entre(double bas, double haut) =>
        bas + alea.nextDouble() * (haut - bas);

    for (var recul = joursDHistorique - 1; recul >= 0; recul--) {
      final jour = minuit.subtract(Duration(days: recul));
      mesures
        ..add(_mesure(jour.add(const Duration(hours: 7, minutes: 10)),
            MeasurementMoment.fasting, entre(106, 141)))
        ..add(_mesure(jour.add(const Duration(hours: 12, minutes: 20)),
            MeasurementMoment.beforeMeal, entre(97, 134)))
        ..add(_mesure(jour.add(const Duration(hours: 20, minutes: 40)),
            MeasurementMoment.afterMeal, entre(143, 198)));
    }

    // Une hypoglycémie après une longue marche, et une soirée de fête qui
    // monte haut. Sans ces deux-là, l'historique est une ligne molle et les
    // écrans de seuil n'ont jamais rien à montrer.
    mesures
      ..add(_mesure(
          minuit
              .subtract(const Duration(days: reculHypoglycemie))
              .add(const Duration(hours: 18, minutes: 25)),
          MeasurementMoment.beforeMeal,
          62))
      ..add(_mesure(
          minuit
              .subtract(const Duration(days: 11))
              .add(const Duration(hours: 21, minutes: 30)),
          MeasurementMoment.afterMeal,
          248));

    // Une mesure toute fraîche, dans la plage normale : la démonstration
    // s'ouvre ainsi sur une situation calme, pas sur une alerte.
    mesures.add(_mesure(maintenant.subtract(const Duration(minutes: 50)),
        MeasurementMoment.beforeMeal, 118));

    return _passeSeulement(maintenant, mesures, (m) => m.takenAt)
      ..sort((a, b) => a.takenAt.compareTo(b.takenAt));
  }

  /// Les repas, sans estimation : voir l'en-tête du fichier.
  ///
  /// Chaque entrée porte ses portions dans [portionsDe] : c'est au
  /// chargement qu'elles deviennent des grammes de glucides, à partir de la
  /// base d'aliments.
  static List<Meal> repas(DateTime maintenant) {
    final minuit = _minuit(maintenant);
    final repas = <Meal>[
      for (final p in _plandesRepas)
        () {
          final quand = minuit
              .subtract(Duration(days: p.recul))
              .add(Duration(hours: p.heure, minutes: p.minute));
          return Meal(
            description: p.quoi,
            eatenAt: quand,
            label: Meal.labelFromHour(quand),
          );
        }(),
    ];
    return _passeSeulement(maintenant, repas, (m) => m.eatenAt)
      ..sort((a, b) => a.eatenAt.compareTo(b.eatenAt));
  }

  static List<Activity> activites(DateTime maintenant) {
    final minuit = _minuit(maintenant);
    final activites = <Activity>[
      for (final a in _planDesActivites)
        Activity(
          type: a.type,
          durationMinutes: a.minutes,
          intensity: a.intensite,
          startedAt: minuit
              .subtract(Duration(days: a.recul))
              .add(Duration(hours: a.heure)),
          glucoseBeforeMgPerDl: a.avant,
        ),
    ];
    return _passeSeulement(maintenant, activites, (a) => a.startedAt)
      ..sort((a, b) => a.startedAt.compareTo(b.startedAt));
  }

  /// Les questions du patient fictif, regroupées par conversation.
  ///
  /// Chacune touche une capacité différente de l'agent : idées de repas,
  /// conseil d'activité, estimation d'un repas décrit. Les réponses sont
  /// produites au chargement par l'agent lui-même.
  static const conversations =
      <({String titre, String question, int recul, int heure})>[
    (
      titre: 'Idées pour ce soir',
      question: 'Qu’est-ce que je peux manger ce soir ?',
      recul: 1,
      heure: 18,
    ),
    (
      titre: 'Marcher après le travail',
      question: 'Je voudrais faire du sport cet après-midi, c’est possible ?',
      recul: 0,
      heure: 14,
    ),
    (
      titre: 'Le couscous de dimanche',
      question: 'J’ai mangé un couscous aux légumes avec du poulet',
      recul: 2,
      heure: 13,
    ),
  ];

  /// La conversation du jour de l'hypoglycémie. Traitée à part : c'est la
  /// seule dont la réponse ne vient pas de l'agent mais des règles de
  /// sécurité, qui s'interposent avant lui.
  static const conversationAlerte = (
    titre: 'Je me sens mal',
    question: 'Je tremble et j’ai des sueurs froides, je ne me sens pas bien',
    heure: 18,
    minute: 30,
  );

  // ------------------------------------------------------------- interne

  static DateTime _minuit(DateTime d) => DateTime(d.year, d.month, d.day);

  static GlucoseReading _mesure(
          DateTime quand, MeasurementMoment moment, double mgPerDl) =>
      GlucoseReading(
        mgPerDl: mgPerDl.roundToDouble(),
        moment: moment,
        takenAt: quand,
        enteredUnit: GlucoseUnit.gPerL,
      );

  /// Écarte ce qui tomberait après [maintenant].
  ///
  /// Selon l'heure du chargement, le dîner d'aujourd'hui n'a pas encore eu
  /// lieu. Un journal qui contient l'avenir se remarque tout de suite.
  static List<T> _passeSeulement<T>(
          DateTime maintenant, List<T> tout, DateTime Function(T) quand) =>
      tout.where((e) => !quand(e).isAfter(maintenant)).toList();

  /// Les portions que le patient fictif a pointées dans la base, par repas.
  ///
  /// La clé est la description du repas. Un repas absent de cette table est
  /// un repas simplement décrit, sans estimation : c'est le cas le plus
  /// courant dans l'application, puisque choisir ses aliments est
  /// facultatif. Le journal doit montrer les deux.
  ///
  /// Les termes de recherche sont choisis parmi ceux que la base reconnaît
  /// vraiment. Elle ne contient que 666 produits, presque tous emballés :
  /// « pain complet », « pois chiches » ou « pomme de terre » n'y sont pas,
  /// et un repas qui les mentionne reste donc sans estimation. Mieux vaut
  /// pas de chiffre qu'un chiffre faux.
  static const portionsDe = <String, List<({String aliment, int grammes})>>{
    'couscous au poulet et légumes': <({String aliment, int grammes})>[
      (aliment: 'couscous', grammes: 80),
      (aliment: 'harissa', grammes: 10),
    ],
    'riz au thon': <({String aliment, int grammes})>[
      (aliment: 'riz', grammes: 70),
      (aliment: 'thon', grammes: 80),
    ],
    'yaourt et un café sans sucre': <({String aliment, int grammes})>[
      (aliment: 'yaourt', grammes: 125),
    ],
    'soupe d’orge du soir': <({String aliment, int grammes})>[
      (aliment: 'soupe', grammes: 60),
    ],
    'semoule au lait': <({String aliment, int grammes})>[
      (aliment: 'semoule', grammes: 60),
    ],
    // Pas d'entrée pour « fromage et une tranche de pain » : le pain n'est
    // pas dans la base. Ne compter que le fromage donnerait 1 g pour un
    // petit-déjeuner, un chiffre faux présenté comme un total.
  };

  static const _plandesRepas =
      <({int recul, int heure, int minute, String quoi})>[
    (recul: 0, heure: 7, minute: 40, quoi: 'yaourt et un café sans sucre'),
    (recul: 0, heure: 12, minute: 45, quoi: 'couscous au poulet et légumes'),
    (recul: 1, heure: 8, minute: 5, quoi: 'lablabi avec un œuf'),
    (recul: 1, heure: 13, minute: 0, quoi: 'riz au thon'),
    (recul: 1, heure: 20, minute: 15, quoi: 'soupe d’orge du soir'),
    (recul: 2, heure: 8, minute: 20, quoi: 'fromage et une tranche de pain'),
    (recul: 2, heure: 13, minute: 10, quoi: 'couscous au poulet et légumes'),
    (recul: 3, heure: 12, minute: 40, quoi: 'salade mechouia avec du thon'),
    (recul: 3, heure: 20, minute: 0, quoi: 'omelette aux légumes et pain'),
    (recul: 4, heure: 12, minute: 30, quoi: 'pois chiches, tomate et oignon'),
    (recul: 5, heure: 13, minute: 15, quoi: 'poulet rôti, pommes de terre'),
    (recul: 6, heure: 8, minute: 0, quoi: 'semoule au lait'),
    (recul: 8, heure: 13, minute: 30, quoi: 'riz au thon'),
    (recul: 11, heure: 20, minute: 45, quoi: 'couscous, agneau et pâtisserie'),
  ];

  static const _planDesActivites = <({
    int recul,
    int heure,
    String type,
    int minutes,
    ActivityIntensity intensite,
    double? avant,
  })>[
    (
      recul: 0,
      heure: 9,
      type: 'Marche',
      minutes: 30,
      intensite: ActivityIntensity.light,
      avant: 121,
    ),
    (
      recul: 2,
      heure: 17,
      type: 'Vélo',
      minutes: 40,
      intensite: ActivityIntensity.moderate,
      avant: 134,
    ),
    (
      recul: reculHypoglycemie,
      heure: 17,
      type: 'Marche',
      minutes: 75,
      intensite: ActivityIntensity.moderate,
      avant: 104,
    ),
    (
      recul: 7,
      heure: 18,
      type: 'Natation',
      minutes: 45,
      intensite: ActivityIntensity.intense,
      avant: 148,
    ),
    (
      recul: 12,
      heure: 8,
      type: 'Marche',
      minutes: 35,
      intensite: ActivityIntensity.light,
      avant: 117,
    ),
  ];
}
