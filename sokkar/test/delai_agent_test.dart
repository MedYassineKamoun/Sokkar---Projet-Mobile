import 'dart:async';
import 'dart:convert';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sokkar/services/agent_tools.dart';
import 'package:sokkar/models/patient_profile.dart';
import 'package:sokkar/services/agent_service.dart';
import 'package:sokkar/services/gemini_agent.dart';
import 'package:sokkar/services/glucose_units.dart';

/// Combien de temps Sokkar attend le modèle.
///
/// Le délai était de 30 secondes par appel. Sur une connexion mobile lente
/// il était atteint alors que le modèle allait répondre, et le patient
/// recevait la réponse de secours à la place. Deux bornes le remplacent :
/// un appel attend au plus une minute, l'échange entier au plus deux.
///
/// Le temps est simulé : ces tests durent quelques millisecondes.
void main() {
  const profile = PatientProfile(
    diabetesType: DiabetesType.type2,
    age: 54,
    weightKg: 82,
    heightCm: 171,
    treatment: Treatment.tablets,
    preferredUnit: GlucoseUnit.gPerL,
  );
  const contexte = AgentContext(profile: profile);

  String texte(String reponse) => jsonEncode(<String, Object?>{
        'candidates': <Object?>[
          <String, Object?>{
            'content': <String, Object?>{
              'parts': <Object?>[
                <String, Object?>{
                  'text': jsonEncode(<String, Object?>{'reponse': reponse}),
                },
              ],
            },
          },
        ],
      });

  /// Un agent dont chaque appel met `lenteur` à répondre.
  GeminiAgent agentLent(Duration lenteur, {String reponse = 'Bonjour.'}) =>
      GeminiAgent(
        apiKey: 'k',
        client: MockClient((_) async {
          await Future<void>.delayed(lenteur);
          return http.Response(texte(reponse), 200);
        }),
      );

  test('une réponse en 45 secondes arrive quand même', () {
    // Le cas qui a motivé le changement : avec l'ancienne borne de
    // 30 secondes, cette réponse-là était jetée.
    fakeAsync((async) {
      Object? resultat;
      unawaited(() async {
        try {
          resultat = (await agentLent(const Duration(seconds: 45))
                  .ask('Bonjour', contexte))
              .text;
        } on Object catch (e) {
          resultat = e;
        }
      }());

      async.elapse(const Duration(seconds: 44));
      expect(resultat, isNull, reason: 'Sokkar attend encore');

      async.elapse(const Duration(seconds: 2));
      expect(resultat, 'Bonjour.');
    });
  });

  test('passé une minute, un appel rend la main au repli', () {
    fakeAsync((async) {
      Object? erreur;
      unawaited(() async {
        try {
          await agentLent(const Duration(minutes: 5)).ask('Bonjour', contexte);
          erreur = 'réponse inattendue';
        } on Object catch (e) {
          erreur = e;
        }
      }());

      async.elapse(const Duration(seconds: 59));
      expect(erreur, isNull);

      async.elapse(const Duration(seconds: 2));
      expect(erreur, isA<AgentUnavailable>());
      expect((erreur! as AgentUnavailable).message, contains('60'));
      expect((erreur! as AgentUnavailable).message, contains('connexion'));
    });
  });

  test('l’échange entier ne dépasse pas deux minutes', () {
    // Sans budget commun, la boucle d'outils pouvait enchaîner quatre
    // appels d'une minute : le patient attendait quatre minutes devant un
    // rond qui tourne.
    fakeAsync((async) {
      var appels = 0;
      final agent = GeminiAgent(
        apiKey: 'k',
        client: MockClient((_) async {
          appels++;
          // Chaque tour demande un outil, et met 50 secondes à le faire.
          await Future<void>.delayed(const Duration(seconds: 50));
          return http.Response(
            jsonEncode(<String, Object?>{
              'candidates': <Object?>[
                <String, Object?>{
                  'content': <String, Object?>{
                    'role': 'model',
                    'parts': <Object?>[
                      <String, Object?>{
                        'functionCall': <String, Object?>{
                          'name': 'glycemies_recentes',
                          'args': <String, Object?>{'jours': 7},
                        },
                      },
                    ],
                  },
                },
              ],
            }),
            200,
          );
        }),
      );

      Object? erreur;
      unawaited(() async {
        try {
          await agent.ask(
            'Bonjour',
            const AgentContext(profile: profile, tools: _Vide()),
          );
          erreur = 'réponse inattendue';
        } on Object catch (e) {
          erreur = e;
        }
      }());

      async.elapse(const Duration(minutes: 3));

      expect(erreur, isA<AgentUnavailable>());
      expect(appels, lessThanOrEqualTo(3),
          reason: 'le budget coupe avant la quatrième minute');
    });
  });

  test('deux questions ont chacune leur budget', () {
    // Le budget est pris au début de la question, pas une fois pour
    // toutes : une conversation longue ne doit pas s'épuiser toute seule.
    fakeAsync((async) {
      final agent = agentLent(const Duration(seconds: 45));
      final premiere = <Object?>[];
      agent.ask('Un', contexte).then((r) => premiere.add(r.text));
      async.elapse(const Duration(seconds: 50));
      expect(premiere, <Object?>['Bonjour.']);

      final seconde = <Object?>[];
      agent.ask('Deux', contexte).then((r) => seconde.add(r.text));
      async.elapse(const Duration(seconds: 50));
      expect(seconde, <Object?>['Bonjour.']);
    });
  });

  test('une coupure réseau se dit en français, pas en ClientException', () {
    // Le patient lisait « ClientException: Failed to fetch, uri=https://
    // generativelanguage.googleapis.com/... » sous la réponse de secours.
    fakeAsync((async) {
      Object? erreur;
      final agent = GeminiAgent(
        apiKey: 'k',
        client: MockClient((_) async {
          throw http.ClientException(
            'Failed to fetch',
            Uri.parse('https://generativelanguage.googleapis.com/v1beta'),
          );
        }),
      );
      unawaited(() async {
        try {
          await agent.ask('Bonjour', contexte);
          erreur = 'réponse inattendue';
        } on Object catch (e) {
          erreur = e;
        }
      }());

      async.elapse(const Duration(seconds: 30));

      expect(erreur, isA<AgentUnavailable>());
      final message = (erreur! as AgentUnavailable).message;
      expect(message, contains('connexion'));
      expect(message, isNot(contains('ClientException')));
      expect(message, isNot(contains('http')),
          reason: 'aucune adresse technique sous les yeux du patient');
    });
  });
}

/// Un journal qui ne rend rien : seul le temps compte dans ces tests.
class _Vide implements JournalTools {
  const _Vide();

  @override
  Future<Map<String, Object?>> call(String nom, Map<String, Object?> args) =>
      Future<Map<String, Object?>>.value(<String, Object?>{});
}
