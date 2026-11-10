import '../models/activity.dart';
import '../models/chat_message.dart';
import '../models/glucose_reading.dart';
import '../models/meal.dart';
import '../models/patient_profile.dart';
import '../data/food_repository.dart';
import 'safety_rules.dart';

/// Ce que l'agent reçoit à chaque question : la mémoire décrite en section 8
/// du cahier des charges. L'identité du patient n'en fait jamais partie.
class AgentContext {
  const AgentContext({
    required this.profile,
    this.readings = const <GlucoseReading>[],
    this.meals = const <Meal>[],
    this.activities = const <Activity>[],
    this.history = const <ChatMessage>[],
    this.foods,
  });

  final PatientProfile profile;

  /// Mesures des 7 derniers jours.
  final List<GlucoseReading> readings;

  final List<Meal> meals;
  final List<Activity> activities;

  /// Les 10 derniers messages de la conversation.
  final List<ChatMessage> history;

  final FoodRepository? foods;

  GlucoseReading? get latestReading {
    if (readings.isEmpty) {
      return null;
    }
    return readings.reduce((a, b) => a.takenAt.isAfter(b.takenAt) ? a : b);
  }
}

/// Réponse de l'agent.
class AgentReply {
  const AgentReply({
    required this.text,
    this.estimatedCarbsG,
    this.mealDescription,
    this.fromModel = false,
    this.notice,
  });

  final String text;

  /// Renseigné quand la question décrivait un repas (F4). Toujours présenté
  /// comme approximatif.
  final double? estimatedCarbsG;

  final String? mealDescription;

  /// Vrai si la réponse vient du modèle, faux si elle vient du repli local.
  final bool fromModel;

  /// Message à afficher discrètement, par exemple quand le modèle n'a pas
  /// répondu et que le repli a pris la main.
  final String? notice;

  bool get describesMeal => estimatedCarbsG != null;
}

abstract interface class AgentService {
  Future<AgentReply> ask(String question, AgentContext context);
}

/// Consigne système de l'agent (section 8 du cahier des charges).
///
/// Elle est partagée par le modèle et par le repli local : les deux doivent
/// respecter les mêmes interdits.
const agentSystemPrompt = '''
Tu es Sokkar, un assistant pour les patients diabétiques de type 1 et 2.

Règles absolues :
- Tu conseilles sur l'alimentation et l'activité physique. Tu ne donnes
  JAMAIS de dose d'insuline et tu ne modifies JAMAIS un traitement.
- Tu adaptes ta prudence au type de diabète et au traitement. Sous insuline,
  tu es plus prudent avant un effort.
- Quand tu estimes les glucides d'un repas, tu précises que c'est approximatif.
- Tu réponds en français, en phrases courtes et concrètes.
- Hors sujet ou question médicale grave : tu renvoies vers un médecin.
- Tu ne proposes jamais un aliment listé comme exclu ou allergène.
- Tu rappelles que tu ne remplaces pas le médecin quand la question touche à
  la santé.
''';

/// Agent de repli, sans réseau ni modèle.
///
/// Il ne prétend pas converser : il reconnaît les trois usages types du
/// cahier des charges et répond à partir du profil, des mesures et de la base
/// d'aliments. C'est volontairement prévisible — et donc vérifiable.
class LocalAgent implements AgentService {
  const LocalAgent();

  static const _mealWords = <String>[
    'mange', 'manger', 'mangé', 'repas', 'déjeuner', 'dîner', 'diner',
    'petit-déjeuner', 'collation', 'j’ai pris', 'ai pris', 'plat',
  ];

  static const _sportWords = <String>[
    'sport', 'courir', 'course', 'marche', 'marcher', 'vélo', 'velo',
    'nager', 'natation', 'entraînement', 'entrainement', 'effort', 'bouger',
  ];

  static const _adviceWords = <String>[
    'que puis-je manger', 'quoi manger', 'idée de repas', 'idee de repas',
    'proposer', 'suggère', 'suggere', 'ce soir', 'ce midi',
  ];

  @override
  Future<AgentReply> ask(String question, AgentContext context) async {
    final q = FoodRepository.normalize(question);

    if (_contains(q, _sportWords)) {
      return AgentReply(text: _sportAnswer(context));
    }
    if (_contains(q, _adviceWords)) {
      return AgentReply(text: _mealIdeas(context));
    }
    if (_contains(q, _mealWords)) {
      return _estimateMeal(question, context);
    }
    return AgentReply(text: _fallbackAnswer(context));
  }

  static bool _contains(String normalized, List<String> words) =>
      words.any((w) => normalized.contains(FoodRepository.normalize(w)));

  String _sportAnswer(AgentContext context) {
    final reading = context.latestReading;
    if (reading == null) {
      return 'Je ne connais pas votre glycémie du moment. Mesurez-la et '
          'notez-la dans le journal : je pourrai alors vous dire si '
          "l'activité est possible.";
    }

    final alert = SafetyRules.checkBeforeExercise(
      profile: context.profile,
      mgPerDl: reading.mgPerDl,
    );

    final valeur = reading.formatted(context.profile.preferredUnit);
    if (alert.level == SafetyLevel.none) {
      final prudence = context.profile.isOnInsulin
          ? ' Sous insuline, gardez un sucre rapide avec vous et '
              'remesurez après l’effort.'
          : '';
      return 'Votre dernière glycémie est de $valeur : une activité est '
          'possible.$prudence';
    }
    return 'Votre dernière glycémie est de $valeur. ${alert.message}';
  }

  String _mealIdeas(AgentContext context) {
    final exclus = context.profile.excludedFoods;
    final idees = <String>[
      'Soupe de légumes et poulet grillé',
      'Salade composée, pois chiches et yaourt nature',
      'Poisson au four, légumes vapeur et un peu de riz complet',
      'Omelette aux légumes et pain complet',
    ];

    final retenues = idees
        .where((idee) => !exclus.any(
              (x) => FoodRepository.normalize(idee)
                  .contains(FoodRepository.normalize(x)),
            ))
        .take(2)
        .toList();

    final liste = retenues
        .asMap()
        .entries
        .map((e) => '${e.key + 1}. ${e.value}')
        .join('\n');

    final mention = exclus.isEmpty
        ? ''
        : '\n\nJe laisse de côté : ${exclus.join(', ')}.';

    return 'Voici deux idées adaptées à votre profil :\n$liste$mention'
        '\n\nCes propositions sont indicatives, elles ne remplacent pas '
        "l'avis de votre médecin.";
  }

  AgentReply _estimateMeal(String question, AgentContext context) {
    final foods = context.foods;
    if (foods == null) {
      return const AgentReply(
        text: 'Je n’arrive pas à estimer ce repas pour le moment.',
      );
    }

    // On cherche les mots du repas dans la base d'aliments, et on additionne
    // les glucides pour une portion conventionnelle de 100 g.
    final mots = FoodRepository.normalize(question)
        .split(RegExp(r'[^a-z0-9]+'))
        .where((m) => m.length >= 4)
        .toSet();

    var total = 0.0;
    final reconnus = <String>[];
    for (final mot in mots) {
      final trouve = foods.search(mot, limit: 1);
      if (trouve.isEmpty) {
        continue;
      }
      total += trouve.first.carbs100g;
      reconnus.add(trouve.first.name);
      if (reconnus.length >= 4) {
        break;
      }
    }

    if (reconnus.isEmpty) {
      return AgentReply(
        text: 'Je n’ai reconnu aucun aliment de ma base dans votre '
            'description. Vous pouvez enregistrer le repas et corriger '
            'l’estimation vous-même dans le journal.',
        estimatedCarbsG: 0,
        mealDescription: question.trim(),
      );
    }

    final arrondi = total.roundToDouble();
    return AgentReply(
      text: 'J’ai reconnu : ${reconnus.join(', ')}.\n'
          '≈ ${arrondi.round()} g de glucides pour 100 g de chaque '
          'aliment. C’est une estimation approximative, corrigez-la si '
          'besoin.',
      estimatedCarbsG: arrondi,
      mealDescription: question.trim(),
    );
  }

  String _fallbackAnswer(AgentContext context) {
    final reading = context.latestReading;
    final mesure = reading == null
        ? 'Je n’ai pas encore de mesure récente.'
        : 'Votre dernière glycémie est de '
            '${reading.formatted(context.profile.preferredUnit)}.';

    return '$mesure\n\nJe peux vous aider sur trois choses : des idées de '
        'repas adaptées à votre profil, un conseil sur l’activité '
        'physique selon votre glycémie, et l’estimation des glucides '
        'd’un repas que vous décrivez.\n\nSokkar conseille, il ne '
        'remplace pas votre médecin.';
  }
}
