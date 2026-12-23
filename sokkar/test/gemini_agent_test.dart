import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sokkar/models/patient_profile.dart';
import 'package:sokkar/services/agent_prompt.dart';
import 'package:sokkar/services/agent_service.dart';
import 'package:sokkar/services/gemini_agent.dart';
import 'package:sokkar/services/glucose_units.dart';

/// Ce que l'on peut vérifier sans clé : la consigne envoyée, le contenu de la
/// requête, et la lecture de la réponse. Ce que l'on ne peut pas vérifier
/// ici : la qualité des réponses du modèle, qui demande une vraie clé et un
/// avis soignant.
void main() {
  const profile = PatientProfile(
    diabetesType: DiabetesType.type1,
    age: 34,
    weightKg: 72,
    heightCm: 175,
    treatment: Treatment.insulin,
    insulinDelivery: InsulinDelivery.pump,
    excludedFoods: <String>['Arachides'],
    preferredUnit: GlucoseUnit.gPerL,
  );
  const context = AgentContext(profile: profile);

  String answer(Map<String, Object?> payload) => jsonEncode(<String, Object?>{
        'candidates': <Object?>[
          <String, Object?>{
            'content': <String, Object?>{
              'parts': <Object?>[
                <String, Object?>{'text': jsonEncode(payload)},
              ],
            },
          },
        ],
      });

  group('Consigne système', () {
    test('elle interdit les doses et la modification du traitement', () {
      expect(agentSystemPrompt, contains('aucune dose'));
      expect(agentSystemPrompt, contains('ne remplaces aucun traitement'));
      expect(agentSystemPrompt, contains('aucun diagnostic'));
    });

    test("elle interdit de demander l'identité", () {
      expect(agentSystemPrompt, contains("donnée d'identité"));
    });

    test('elle dit que les règles de sécurité passent avant le modèle', () {
      expect(agentSystemPrompt, contains('avant toi'));
      expect(agentSystemPrompt, contains('ne le contredis pas'));
    });

    test('elle donne la forme que l’écran sait mettre en page', () {
      // Le chat met le numéro en gras et détache la ligne « ≈ ... ».
      expect(agentSystemPrompt, contains('« 1. »'));
      expect(agentSystemPrompt, contains('≈ 55 g de glucides'));
    });
  });

  group('Requête envoyée', () {
    test('elle porte la consigne, le profil, et aucune identité', () async {
      late Map<String, Object?> sent;
      final agent = GeminiAgent(
        apiKey: 'cle-de-test',
        client: MockClient((request) async {
          sent = jsonDecode(request.body) as Map<String, Object?>;
          expect(request.headers['x-goog-api-key'], 'cle-de-test');
          // La clé ne doit jamais passer par l'URL, qui se retrouve dans
          // les journaux des serveurs intermédiaires.
          expect(request.url.toString(), isNot(contains('cle-de-test')));
          return http.Response(
            answer(<String, Object?>{'reponse': 'Bonjour.'}),
            200,
          );
        }),
      );

      await agent.ask('Bonjour', context);

      final system = sent['systemInstruction']! as Map<String, Object?>;
      final parts = system['parts']! as List<Object?>;
      expect((parts.first as Map<String, Object?>)['text'], agentSystemPrompt);

      final body = jsonEncode(sent);
      expect(body, contains('Diabète de type 1'));
      expect(body, contains('Arachides'));
      // L'unité et le mode d'administration guident la réponse.
      expect(body, contains('g/L'));
      expect(body, contains('pump'));
      // Aucune adresse, donc aucune identité.
      expect(body, isNot(contains('@')));
    });

    test('elle omet thinkingConfig sur un modèle -lite', () async {
      // Les -lite répondent 400 « Request contains an invalid argument »
      // dès que le champ est présent, quelle que soit sa valeur.
      late Map<String, Object?> sent;
      final agent = GeminiAgent(
        apiKey: 'cle-de-test',
        model: 'gemini-3.5-flash-lite',
        client: MockClient((request) async {
          sent = jsonDecode(request.body) as Map<String, Object?>;
          expect(request.url.toString(), contains('gemini-3.5-flash-lite'));
          return http.Response(
            answer(<String, Object?>{'reponse': 'Bonjour.'}),
            200,
          );
        }),
      );

      await agent.ask('Bonjour', context);

      final config = sent['generationConfig']! as Map<String, Object?>;
      expect(config.containsKey('thinkingConfig'), isFalse);
      // Le reste du réglage ne bouge pas.
      expect(config['temperature'], 0.6);
    });

    test('elle garde thinkingConfig sur un modèle complet', () async {
      late Map<String, Object?> sent;
      final agent = GeminiAgent(
        apiKey: 'cle-de-test',
        model: 'gemini-3.5-flash',
        client: MockClient((request) async {
          sent = jsonDecode(request.body) as Map<String, Object?>;
          return http.Response(
            answer(<String, Object?>{'reponse': 'Bonjour.'}),
            200,
          );
        }),
      );

      await agent.ask('Bonjour', context);

      final config = sent['generationConfig']! as Map<String, Object?>;
      final pensee = config['thinkingConfig']! as Map<String, Object?>;
      expect(pensee['thinkingBudget'], 0);
    });

    test('elle demande une réponse structurée', () async {
      late Map<String, Object?> sent;
      final agent = GeminiAgent(
        apiKey: 'k',
        client: MockClient((request) async {
          sent = jsonDecode(request.body) as Map<String, Object?>;
          return http.Response(
            answer(<String, Object?>{'reponse': 'ok'}),
            200,
          );
        }),
      );
      await agent.ask('Bonjour', context);
      final config = sent['generationConfig']! as Map<String, Object?>;
      expect(config['responseMimeType'], 'application/json');
      expect(config['responseSchema'], isNotNull);
    });
  });

  group('Lecture de la réponse', () {
    test('un repas décrit arrive au journal', () {
      final reply = GeminiAgent.toReply(jsonEncode(<String, Object?>{
        'reponse': 'C’est noté.\n≈ 55 g de glucides · estimation approximative',
        'repasMange': true,
        'glucidesEstimesG': 55,
        'repasDecrit': 'Couscous aux légumes',
      }));
      expect(reply.describesMeal, isTrue);
      expect(reply.estimatedCarbsG, 55);
      expect(reply.mealDescription, 'Couscous aux légumes');
      expect(reply.text, startsWith('C’est noté.'));
    });

    test('un plat proposé par l’agent ne va pas au journal', () {
      // Vu en vrai : interrogé sur les glucides d’une idée qu’il venait de
      // proposer, le modèle remplissait les champs — et le journal
      // affichait un repas que le patient n’avait jamais mangé, faussant
      // le total de glucides de la journée.
      final reply = GeminiAgent.toReply(jsonEncode(<String, Object?>{
        'reponse': 'Pour cette idée, comptez ≈ 35 g de glucides.',
        'repasMange': false,
        'glucidesEstimesG': 35,
        'repasDecrit': 'Poulet, riz complet',
      }));
      expect(reply.describesMeal, isFalse);
      expect(reply.mealDescription, isNull);
    });

    test('sans réponse explicite, rien n’est inscrit', () {
      // Champ absent : on n’inscrit pas « au cas où ».
      final reply = GeminiAgent.toReply(jsonEncode(<String, Object?>{
        'reponse': 'Comptez environ 35 g.',
        'glucidesEstimesG': 35,
        'repasDecrit': 'Poulet, riz complet',
      }));
      expect(reply.describesMeal, isFalse);
    });

    test('des glucides sans repas décrit ne créent pas de ligne', () {
      // Sinon le journal afficherait une estimation sans repas en face.
      final reply = GeminiAgent.toReply(jsonEncode(<String, Object?>{
        'reponse': 'Voici deux idées.',
        'repasMange': true,
        'glucidesEstimesG': 40,
      }));
      expect(reply.describesMeal, isFalse);
    });

    test('une réponse en texte libre reste affichée', () {
      // Schéma refusé, réponse tronquée : on préfère un texte brut à rien.
      final reply = GeminiAgent.toReply('Mangez une pomme avant de partir.');
      expect(reply.text, 'Mangez une pomme avant de partir.');
      expect(reply.fromModel, isTrue);
    });

    test('un JSON sans champ « reponse » retombe sur le texte brut', () {
      const raw = '{"autre": 1}';
      expect(GeminiAgent.toReply(raw).text, raw);
    });

    test('un JSON tronqué ne montre pas ses accolades au patient', () {
      // Cas réel : le modèle a coupé sa réponse en plein milieu. Montrer la
      // chaîne brute afficherait du JSON dans la bulle.
      const tronque =
          '{"reponse":"Je ne peux pas vous donner de dose d’insuline, ni '
          'une unité ni un ordre de grandeur. Parlez-en à votre méde';
      final reply = GeminiAgent.toReply(tronque);
      expect(reply.text, startsWith('Je ne peux pas'));
      expect(reply.text, isNot(contains('{')));
      expect(reply.text, isNot(contains('"reponse"')));
    });

    test('les retours à la ligne échappés sont rendus', () {
      // Le « \n » est ici une séquence d'échappement JSON, pas un saut de
      // ligne : c'est ce que le modèle écrit dans sa chaîne.
      const tronque = r'{"reponse":"Deux idées :\n1. Une pomme\n2. Un yaourt';
      expect(GeminiAgent.toReply(tronque).text, contains('\n1. Une pomme'));
    });
  });

  group('Erreurs passagères', () {
    test('un 503 est relancé avant de céder la place au repli', () async {
      // Vu en vrai : les modèles les plus demandés renvoient 503 « forte
      // demande » par intermittence.
      var appels = 0;
      final agent = GeminiAgent(
        apiKey: 'k',
        client: MockClient((_) async {
          appels++;
          if (appels < 3) {
            return http.Response('{"error":{"message":"high demand"}}', 503);
          }
          return http.Response(
            answer(<String, Object?>{'reponse': 'Bonjour.'}),
            200,
          );
        }),
      );
      final reply = await agent.ask('Bonjour', context);
      expect(appels, 3);
      expect(reply.text, 'Bonjour.');
    });

    test('une erreur définitive n’est pas relancée', () async {
      var appels = 0;
      final agent = GeminiAgent(
        apiKey: 'k',
        client: MockClient((_) async {
          appels++;
          return http.Response('{"error":{"message":"modèle inconnu"}}', 404);
        }),
      );
      await expectLater(
        agent.ask('Bonjour', context),
        throwsA(isA<AgentUnavailable>()),
      );
      expect(appels, 1);
    });
  });

  group('Quand le modèle ne répond pas', () {
    Future<void> expectsFallback(http.Response response) async {
      final agent = GeminiAgent(
        apiKey: 'k',
        client: MockClient((_) async => response),
      );
      await expectLater(
        agent.ask('Bonjour', context),
        throwsA(isA<AgentUnavailable>()),
      );
    }

    test('une erreur HTTP', () => expectsFallback(http.Response('{}', 503)));

    test('une réponse vide', () async {
      await expectsFallback(http.Response(
        jsonEncode(<String, Object?>{'candidates': <Object?>[]}),
        200,
      ));
    });

    test('un blocage de sécurité', () async {
      await expectsFallback(http.Response(
        jsonEncode(<String, Object?>{
          'promptFeedback': <String, Object?>{'blockReason': 'SAFETY'},
        }),
        200,
      ));
    });

    test('sans clé, rien n’est envoyé', () async {
      var called = false;
      final agent = GeminiAgent(
        apiKey: '',
        client: MockClient((_) async {
          called = true;
          return http.Response('{}', 200);
        }),
      );
      await expectLater(
        agent.ask('Bonjour', context),
        throwsA(isA<AgentUnavailable>()),
      );
      expect(called, isFalse);
    });
  });

  test('le repli local prend le relais et le dit', () async {
    final agent = SokkarAgent(
      remote: GeminiAgent(
        apiKey: 'k',
        client: MockClient((_) async => http.Response('{}', 500)),
      ),
    );
    final reply = await agent.ask('Bonjour', context);
    expect(reply.text, isNotEmpty);
    expect(reply.notice, contains('Réponse locale'));
  });

  test('une panne imprévue bascule aussi sur le repli local', () async {
    // Pas une `AgentUnavailable` : une erreur que personne n'a prévue.
    // Elle remontait jusqu'à l'écran de chat, qui restait sur son rond
    // tournant sans jamais répondre.
    final agent = SokkarAgent(remote: _AgentQuiCasse());

    final reply = await agent.ask('Bonjour', context);

    expect(reply.text, isNotEmpty);
    expect(reply.notice, contains('Réponse locale'));
  });
}

/// Un agent distant qui échoue autrement que par `AgentUnavailable`.
class _AgentQuiCasse implements AgentService {
  @override
  Future<AgentReply> ask(String question, AgentContext context) async {
    throw StateError('panne inattendue');
  }
}
