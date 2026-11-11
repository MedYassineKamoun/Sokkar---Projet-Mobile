/// Les outils que l'agent peut appeler pour consulter le journal.
///
/// Jusqu'ici, on lui poussait d'office sept jours de mesures et cinq repas à
/// chaque message. Trois défauts : on payait ce contexte même quand la
/// question ne s'y prêtait pas, les fenêtres étaient arbitraires, et il ne
/// pouvait rien demander d'autre — « comment ça allait le mois dernier ? »
/// restait sans réponse.
///
/// **Tous ces outils lisent, aucun n'écrit.** C'est délibéré : les règles de
/// sécurité (F7) sont évaluées par du code avant l'appel au modèle, et un
/// outil d'écriture permettrait de contourner ce tri. Le seul ajout au
/// journal qui vienne du chat reste l'estimation d'un repas, qui passe par
/// la réponse structurée et par le garde-fou `repasMange`.
library;

/// Ce que l'agent peut demander au journal.
///
/// L'implémentation vit à côté de la base ; l'agent ne connaît que cette
/// interface, ce qui permet de la remplacer dans les tests par des valeurs
/// fixes.
abstract interface class JournalTools {
  /// Exécute l'outil [name] avec ses [arguments] et renvoie le résultat
  /// déjà prêt à être transmis au modèle.
  Future<Map<String, Object?>> call(
    String name,
    Map<String, Object?> arguments,
  );
}

/// Noms des outils. Regroupés ici pour que la déclaration envoyée au modèle
/// et l'exécution ne puissent pas diverger sur une faute de frappe.
abstract final class ToolNames {
  static const readings = 'lire_glycemies';
  static const meals = 'lire_repas';
  static const activities = 'lire_activites';

  static const all = <String>[readings, meals, activities];
}

/// Bornes communes aux trois outils.
abstract final class ToolLimits {
  /// Au-delà, la question ne relève plus du suivi quotidien.
  static const maxDays = 180;

  /// Nombre d'entrées rendues au maximum. Une année de mesures dans une
  /// réponse d'outil coûterait plus cher que la question ne le mérite ; le
  /// résultat signale alors qu'il est tronqué.
  static const maxEntries = 60;

  static int clampDays(Object? value) {
    final jours = switch (value) {
      final int i => i,
      final num n => n.round(),
      final String s => int.tryParse(s) ?? 7,
      _ => 7,
    };
    return jours.clamp(1, maxDays);
  }
}

/// Déclaration des outils, au format attendu par l'API Gemini.
///
/// Les descriptions sont en français et s'adressent au modèle : elles disent
/// quand appeler l'outil, pas seulement ce qu'il renvoie.
const agentToolDeclarations = <String, Object?>{
  'functionDeclarations': <Object?>[
    <String, Object?>{
      'name': ToolNames.readings,
      'description':
          'Les glycémies enregistrées par le patient sur les N derniers '
          'jours, avec leur moyenne, leur minimum et leur maximum. À '
          'appeler dès que la question porte sur l’évolution, une '
          'tendance, une moyenne, ou une période passée.',
      'parameters': <String, Object?>{
        'type': 'OBJECT',
        'properties': <String, Object?>{
          'jours': <String, Object?>{
            'type': 'INTEGER',
            'description':
                'Profondeur en jours, de 1 à ${ToolLimits.maxDays}. '
                '7 pour « cette semaine », 30 pour « ce mois-ci ».',
          },
        },
        'required': <String>['jours'],
      },
    },
    <String, Object?>{
      'name': ToolNames.meals,
      'description':
          'Les repas enregistrés sur les N derniers jours, avec leur '
          'estimation de glucides quand elle existe. À appeler pour une '
          'question sur ce que le patient a mangé, ou sur ses apports.',
      'parameters': <String, Object?>{
        'type': 'OBJECT',
        'properties': <String, Object?>{
          'jours': <String, Object?>{
            'type': 'INTEGER',
            'description': 'Profondeur en jours, de 1 à ${ToolLimits.maxDays}.',
          },
        },
        'required': <String>['jours'],
      },
    },
    <String, Object?>{
      'name': ToolNames.activities,
      'description':
          'Les activités physiques enregistrées sur les N derniers jours, '
          'avec leur durée, leur intensité et la glycémie relevée avant '
          'l’effort. À appeler pour une question sur le sport ou la '
          'dépense physique.',
      'parameters': <String, Object?>{
        'type': 'OBJECT',
        'properties': <String, Object?>{
          'jours': <String, Object?>{
            'type': 'INTEGER',
            'description': 'Profondeur en jours, de 1 à ${ToolLimits.maxDays}.',
          },
        },
        'required': <String>['jours'],
      },
    },
  ],
};
