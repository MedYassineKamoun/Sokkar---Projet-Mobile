import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sokkar/data/database.dart';
import 'package:sokkar/data/journal_tools.dart';
import 'package:sokkar/data/repository.dart';
import 'package:sokkar/models/account.dart';
import 'package:sokkar/models/activity.dart';
import 'package:sokkar/models/glucose_reading.dart';
import 'package:sokkar/models/meal.dart';
import 'package:sokkar/models/patient_profile.dart';
import 'package:sokkar/services/agent_service.dart';
import 'package:sokkar/services/agent_tools.dart';
import 'package:sokkar/services/gemini_agent.dart';
import 'package:sokkar/services/glucose_units.dart';

/// Sans en-tête de charset, `http.Response` encode en latin-1 et rejette
/// les apostrophes typographiques. La vraie API annonce de l'UTF-8.
const _utf8 = <String, String>{
  'content-type': 'application/json; charset=utf-8',
};

void main() {
  const profile = PatientProfile(
    diabetesType: DiabetesType.type1,
    age: 34,
    weightKg: 72,
    heightCm: 175,
    treatment: Treatment.insulin,
    preferredUnit: GlucoseUnit.gPerL,
  );

  group('Lecture du journal par les outils', () {
    late SokkarDatabase db;
    late SokkarRepository repo;
    late RepositoryJournalTools outils;
    late int compteId;

    setUp(() async {
      db = SokkarDatabase(NativeDatabase.memory());
      repo = SokkarRepository(db);
      compteId = await repo.saveAccount(
        Account.create(
          email: 'p@e.com',
          password: 'x',
          consentGivenAt: DateTime.now(),
        ),
      );
      outils = RepositoryJournalTools(
        repository: repo,
        accountId: compteId,
        unit: GlucoseUnit.gPerL,
      );
    });

    tearDown(() => db.close());

    Future<void> mesure(int joursAvant, double mgPerDl) => repo.addReading(
          compteId,
          GlucoseReading(
            mgPerDl: mgPerDl,
            moment: MeasurementMoment.fasting,
            takenAt: DateTime.now().subtract(Duration(days: joursAvant)),
          ),
        );

    test('les valeurs sortent dans l’unité du patient', () async {
      // Convertir des mg/dL en g/L serait un calcul de plus à rater pour
      // le modèle, sur des chiffres qui comptent.
      await mesure(1, 126);
      final r = await outils.call(ToolNames.readings, <String, Object?>{
        'jours': 7,
      });
      expect(r['unite'], 'g/L');
      expect(r['moyenne'], closeTo(1.26, 0.001));
      final mesures = r['mesures']! as List<Object?>;
      expect((mesures.single as Map<String, Object?>)['valeur'],
          closeTo(1.26, 0.001));
    });

    test('la période demandée est respectée', () async {
      await mesure(2, 100);
      await mesure(40, 200);
      final semaine = await outils
          .call(ToolNames.readings, <String, Object?>{'jours': 7});
      expect(semaine['nombre_de_mesures'], 1);
      final deuxMois = await outils
          .call(ToolNames.readings, <String, Object?>{'jours': 60});
      expect(deuxMois['nombre_de_mesures'], 2);
    });

    test('moyenne, minimum et maximum', () async {
      await mesure(1, 100);
      await mesure(2, 200);
      final r = await outils
          .call(ToolNames.readings, <String, Object?>{'jours': 7});
      expect(r['moyenne'], closeTo(1.5, 0.001));
      expect(r['minimum'], closeTo(1.0, 0.001));
      expect(r['maximum'], closeTo(2.0, 0.001));
    });

    test('une période vide est une réponse, pas une erreur', () async {
      // Le modèle doit pouvoir dire « vous n’avez rien noté » plutôt que
      // d’inventer une valeur.
      final r = await outils
          .call(ToolNames.readings, <String, Object?>{'jours': 7});
      expect(r['resultat'], contains('Aucune donnée'));
      expect(r.containsKey('moyenne'), isFalse);
    });

    test('les listes trop longues sont tronquées et le disent', () async {
      for (var i = 0; i < ToolLimits.maxEntries + 10; i++) {
        await mesure(1, 100 + i.toDouble());
      }
      final r = await outils
          .call(ToolNames.readings, <String, Object?>{'jours': 7});
      expect((r['mesures']! as List<Object?>).length, ToolLimits.maxEntries);
      expect(r['liste_tronquee'], isNotNull);
      // La moyenne porte bien sur tout, pas sur la liste tronquée.
      expect(r['nombre_de_mesures'], ToolLimits.maxEntries + 10);
    });

    test('une profondeur aberrante est ramenée dans les bornes', () async {
      await mesure(1, 100);
      final r = await outils
          .call(ToolNames.readings, <String, Object?>{'jours': 99999});
      expect(r['periode_jours'], ToolLimits.maxDays);
      final zero = await outils
          .call(ToolNames.readings, <String, Object?>{'jours': 0});
      expect(zero['periode_jours'], 1);
    });

    test('repas et activités', () async {
      await repo.addMeal(
        compteId,
        Meal(
          description: 'Couscous',
          eatenAt: DateTime.now().subtract(const Duration(hours: 2)),
          estimatedCarbsG: 55,
        ),
      );
      await repo.addActivity(
        compteId,
        Activity(
          type: 'Marche',
          durationMinutes: 25,
          intensity: ActivityIntensity.moderate,
          startedAt: DateTime.now().subtract(const Duration(hours: 1)),
        ),
      );
      final repas =
          await outils.call(ToolNames.meals, <String, Object?>{'jours': 7});
      expect(repas['glucides_totaux_g'], 55);
      final sport = await outils
          .call(ToolNames.activities, <String, Object?>{'jours': 7});
      expect(sport['minutes_totales'], 25);
    });

    test('un outil inconnu ne fait pas tomber l’échange', () async {
      final r = await outils.call('effacer_tout', <String, Object?>{});
      expect(r['erreur'], contains('inconnu'));
      expect(r['outils_disponibles'], ToolNames.all);
    });

    test('aucun outil n’écrit', () {
      // Les règles de sécurité tournent avant le modèle ; un outil
      // d’écriture lui permettrait de contourner ce tri.
      const ecritures = <String>['ajouter', 'creer', 'modifier', 'supprimer'];
      for (final nom in ToolNames.all) {
        for (final verbe in ecritures) {
          expect(nom, isNot(contains(verbe)));
        }
      }
    });
  });

  group('Boucle d’appel d’outils', () {
    /// Un journal factice qui note ce qu'on lui demande.
    late List<String> appels;

    JournalTools faux([Map<String, Object?>? resultat]) {
      appels = <String>[];
      return _FauxJournal(appels, resultat ?? <String, Object?>{'moyenne': 1.2});
    }

    String reponseOutil(String nom, Map<String, Object?> args) =>
        jsonEncode(<String, Object?>{
          'candidates': <Object?>[
            <String, Object?>{
              'content': <String, Object?>{
                'role': 'model',
                'parts': <Object?>[
                  <String, Object?>{
                    'functionCall': <String, Object?>{
                      'name': nom,
                      'args': args,
                    },
                  },
                  <String, Object?>{'thoughtSignature': 'abc'},
                ],
              },
            },
          ],
        });

    String reponseTexte(String texte) => jsonEncode(<String, Object?>{
          'candidates': <Object?>[
            <String, Object?>{
              'content': <String, Object?>{
                'role': 'model',
                'parts': <Object?>[
                  <String, Object?>{
                    'text': jsonEncode(<String, Object?>{'reponse': texte}),
                  },
                ],
              },
            },
          ],
        });

    test('un appel d’outil est exécuté puis la réponse est rendue', () async {
      final outils = faux();
      var tour = 0;
      final bodies = <Map<String, Object?>>[];
      final agent = GeminiAgent(
        apiKey: 'k',
        client: MockClient((request) async {
          bodies.add(jsonDecode(request.body) as Map<String, Object?>);
          tour++;
          return http.Response(
            tour == 1
                ? reponseOutil(ToolNames.readings, <String, Object?>{
                    'jours': 30,
                  })
                : reponseTexte('Votre moyenne est de 1,2 g/L.'),
            200,
            headers: _utf8,
          );
        }),
      );

      final reply = await agent.ask(
        'Ma glycémie s’améliore ?',
        AgentContext(profile: profile, tools: outils),
      );

      expect(appels, <String>['${ToolNames.readings}(30)']);
      expect(reply.text, 'Votre moyenne est de 1,2 g/L.');
      expect(bodies, hasLength(2));
      // Les outils sont déclarés, et le résultat repart au modèle.
      expect(bodies.first['tools'], isNotNull);
      expect(jsonEncode(bodies[1]), contains('functionResponse'));
    });

    test('la signature de réflexion est renvoyée telle quelle', () async {
      // Les modèles récents la réclament pour poursuivre un appel
      // d'outil : la retirer casse le tour suivant.
      final outils = faux();
      var tour = 0;
      late Map<String, Object?> second;
      final agent = GeminiAgent(
        apiKey: 'k',
        client: MockClient((request) async {
          tour++;
          if (tour == 2) {
            second = jsonDecode(request.body) as Map<String, Object?>;
          }
          return http.Response(
            tour == 1
                ? reponseOutil(ToolNames.meals, <String, Object?>{'jours': 1})
                : reponseTexte('Rien à signaler.'),
            200,
            headers: _utf8,
          );
        }),
      );
      await agent.ask('Bonjour', AgentContext(profile: profile, tools: outils));
      expect(jsonEncode(second), contains('thoughtSignature'));
    });

    test('sans outils, aucune déclaration n’est envoyée', () async {
      late Map<String, Object?> body;
      final agent = GeminiAgent(
        apiKey: 'k',
        client: MockClient((request) async {
          body = jsonDecode(request.body) as Map<String, Object?>;
          return http.Response(
            reponseTexte('Bonjour.'),
            200,
            headers: _utf8,
          );
        }),
      );
      await agent.ask('Bonjour', const AgentContext(profile: profile));
      expect(body.containsKey('tools'), isFalse);
    });

    test('un modèle qui boucle finit par céder la place au repli', () async {
      // Sinon il viderait le quota en redemandant sans jamais conclure.
      final outils = faux();
      var tours = 0;
      final agent = GeminiAgent(
        apiKey: 'k',
        client: MockClient((_) async {
          tours++;
          return http.Response(
            reponseOutil(ToolNames.readings, <String, Object?>{'jours': 7}),
            200,
            headers: _utf8,
          );
        }),
      );
      await expectLater(
        agent.ask('Bonjour', AgentContext(profile: profile, tools: outils)),
        throwsA(isA<AgentUnavailable>()),
      );
      expect(tours, lessThanOrEqualTo(5));
    });

    test('un outil qui échoue est rapporté au modèle, pas à l’écran',
        () async {
      var tour = 0;
      late Map<String, Object?> second;
      final agent = GeminiAgent(
        apiKey: 'k',
        client: MockClient((request) async {
          tour++;
          if (tour == 2) {
            second = jsonDecode(request.body) as Map<String, Object?>;
          }
          return http.Response(
            tour == 1
                ? reponseOutil(ToolNames.readings, <String, Object?>{
                    'jours': 7,
                  })
                : reponseTexte('Je n’ai pas pu consulter votre journal.'),
            200,
            headers: _utf8,
          );
        }),
      );
      final reply = await agent.ask(
        'Ma moyenne ?',
        const AgentContext(profile: profile, tools: _JournalCasse()),
      );
      expect(jsonEncode(second), contains('Lecture impossible'));
      expect(reply.text, contains('pas pu consulter'));
    });
  });
}

class _FauxJournal implements JournalTools {
  _FauxJournal(this.appels, this.resultat);

  final List<String> appels;
  final Map<String, Object?> resultat;

  @override
  Future<Map<String, Object?>> call(
    String name,
    Map<String, Object?> arguments,
  ) async {
    appels.add('$name(${arguments['jours']})');
    return resultat;
  }
}

class _JournalCasse implements JournalTools {
  const _JournalCasse();

  @override
  Future<Map<String, Object?>> call(String name, Map<String, Object?> a) =>
      throw StateError('base indisponible');
}
