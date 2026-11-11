import '../services/agent_tools.dart';
import '../services/glucose_units.dart';
import 'repository.dart';

/// Exécute les outils de l'agent sur le journal du patient.
///
/// Lecture seule, et toujours bornée au compte en cours : un outil ne peut
/// pas sortir des données d'un autre compte, ni écrire quoi que ce soit.
class RepositoryJournalTools implements JournalTools {
  RepositoryJournalTools({
    required SokkarRepository repository,
    required int accountId,
    required GlucoseUnit unit,
  })  : _repository = repository,
        _accountId = accountId,
        _unit = unit;

  final SokkarRepository _repository;
  final int _accountId;

  /// L'unité du patient. Les valeurs sortent déjà converties : demander au
  /// modèle de convertir des mg/dL en g/L serait lui faire faire un calcul
  /// qu'il peut rater, sur des chiffres qui comptent.
  final GlucoseUnit _unit;

  @override
  Future<Map<String, Object?>> call(
    String name,
    Map<String, Object?> arguments,
  ) async {
    final jours = ToolLimits.clampDays(arguments['jours']);
    final depuis = DateTime.now().subtract(Duration(days: jours));

    return switch (name) {
      ToolNames.readings => await _readings(jours, depuis),
      ToolNames.meals => await _meals(jours, depuis),
      ToolNames.activities => await _activities(jours, depuis),
      _ => <String, Object?>{
          'erreur': 'Outil inconnu : $name.',
          'outils_disponibles': ToolNames.all,
        },
    };
  }

  Future<Map<String, Object?>> _readings(int jours, DateTime depuis) async {
    final toutes = await _repository.loadReadings(_accountId);
    final retenues =
        toutes.where((r) => r.takenAt.isAfter(depuis)).toList();

    if (retenues.isEmpty) {
      return _vide(jours, 'glycémie');
    }

    final valeurs = retenues
        .map((r) => GlucoseUnits.fromMgPerDl(r.mgPerDl, _unit))
        .toList();
    final moyenne = valeurs.reduce((a, b) => a + b) / valeurs.length;

    return <String, Object?>{
      'periode_jours': jours,
      'unite': _unit.label,
      'nombre_de_mesures': retenues.length,
      'moyenne': _arrondi(moyenne),
      'minimum': _arrondi(valeurs.reduce((a, b) => a < b ? a : b)),
      'maximum': _arrondi(valeurs.reduce((a, b) => a > b ? a : b)),
      'mesures': <Object?>[
        for (final r in _limite(retenues))
          <String, Object?>{
            'valeur': _arrondi(GlucoseUnits.fromMgPerDl(r.mgPerDl, _unit)),
            'moment': r.moment.label,
            'date': _horodatage(r.takenAt),
          },
      ],
      if (retenues.length > ToolLimits.maxEntries)
        'liste_tronquee':
            'Seules les ${ToolLimits.maxEntries} mesures les plus récentes '
                'sont listées ; la moyenne porte sur les '
                '${retenues.length}.',
    };
  }

  Future<Map<String, Object?>> _meals(int jours, DateTime depuis) async {
    final tous = await _repository.loadMeals(_accountId);
    final retenus = tous.where((m) => m.eatenAt.isAfter(depuis)).toList();

    if (retenus.isEmpty) {
      return _vide(jours, 'repas');
    }

    final estimes =
        retenus.where((m) => m.estimatedCarbsG != null).toList();

    return <String, Object?>{
      'periode_jours': jours,
      'nombre_de_repas': retenus.length,
      if (estimes.isNotEmpty)
        'glucides_totaux_g': estimes
            .map((m) => m.estimatedCarbsG!)
            .reduce((a, b) => a + b)
            .round(),
      'repas': <Object?>[
        for (final m in _limite(retenus))
          <String, Object?>{
            'description': m.description,
            if (m.label != null) 'moment': m.label,
            'glucides_g': m.estimatedCarbsG?.round(),
            'date': _horodatage(m.eatenAt),
          },
      ],
      if (retenus.length > ToolLimits.maxEntries)
        'liste_tronquee': 'Seuls les ${ToolLimits.maxEntries} repas les plus '
            'récents sont listés.',
    };
  }

  Future<Map<String, Object?>> _activities(int jours, DateTime depuis) async {
    final toutes = await _repository.loadActivities(_accountId);
    final retenues =
        toutes.where((a) => a.startedAt.isAfter(depuis)).toList();

    if (retenues.isEmpty) {
      return _vide(jours, 'activité');
    }

    return <String, Object?>{
      'periode_jours': jours,
      'nombre_de_seances': retenues.length,
      'minutes_totales': retenues
          .map((a) => a.durationMinutes)
          .reduce((a, b) => a + b),
      'activites': <Object?>[
        for (final a in _limite(retenues))
          <String, Object?>{
            'type': a.type,
            'duree_min': a.durationMinutes,
            'intensite': a.intensity.label,
            if (a.glucoseBeforeMgPerDl != null)
              'glycemie_avant': _arrondi(
                GlucoseUnits.fromMgPerDl(a.glucoseBeforeMgPerDl!, _unit),
              ),
            'date': _horodatage(a.startedAt),
          },
      ],
      if (retenues.length > ToolLimits.maxEntries)
        'liste_tronquee': 'Seules les ${ToolLimits.maxEntries} séances les '
            'plus récentes sont listées.',
    };
  }

  /// Une période sans rien est une réponse, pas une erreur : le modèle doit
  /// pouvoir dire « vous n'avez rien noté » au lieu d'inventer.
  static Map<String, Object?> _vide(int jours, String quoi) =>
      <String, Object?>{
        'periode_jours': jours,
        'resultat': 'Aucune donnée de $quoi sur cette période.',
      };

  static List<T> _limite<T>(List<T> liste) => liste.length <= ToolLimits
          .maxEntries
      ? liste
      : liste.sublist(0, ToolLimits.maxEntries);

  static double _arrondi(double valeur) =>
      double.parse(valeur.toStringAsFixed(2));

  static String _horodatage(DateTime date) =>
      '${date.year}-${_deux(date.month)}-${_deux(date.day)} '
      '${_deux(date.hour)}:${_deux(date.minute)}';

  static String _deux(int n) => n.toString().padLeft(2, '0');
}
