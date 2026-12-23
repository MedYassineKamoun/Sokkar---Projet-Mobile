import 'dart:async';
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/chat_message.dart';
import 'agent_prompt.dart';
import 'agent_tools.dart';
import 'agent_service.dart';

import 'package:firebase_core/firebase_core.dart';
import 'firebase_agent.dart';

/// Agent branché sur l'API Gemini.
///
/// La clé n'est jamais écrite dans le dépôt : elle est injectée au lancement
/// par `--dart-define=GEMINI_API_KEY=...`. Elle finit malgré tout dans le
/// binaire livré, ce que la section 11 du cahier des charges voulait éviter
/// avec une Cloud Function. C'est un écart assumé pour le développement
/// local : ne publiez pas un APK contenant une clé que vous tenez à garder.
class GeminiAgent implements AgentService {
  /// La clé peut être fournie à la construction — ce que font les tests —
  /// ou, en temps normal, venir de la compilation.
  GeminiAgent({http.Client? client, String? apiKey, String? model})
      : _client = client ?? http.Client(),
        _apiKey = apiKey ?? GeminiAgent.apiKey,
        model = model ?? GeminiAgent.defaultModel;

  /// Clé injectée au lancement. Vide par défaut.
  static const apiKey = String.fromEnvironment('GEMINI_API_KEY');

  /// Modèle utilisé.
  ///
  /// `gemini-2.5-flash` n'est plus servi aux clés récentes : l'API répond
  /// 404 en indiquant un remplaçant. Pour voir ce que la vôtre accepte :
  /// `GET https://generativelanguage.googleapis.com/v1beta/models`.
  ///
  /// Le défaut est un `-lite` parce qu'il répond. Mesuré le 23/12 sur une
  /// vraie clé : `gemini-3.5-flash`, `-3.6`, `-3.7`, `-3.8` et
  /// `flash-latest` renvoyaient tous 503 « forte demande », quand les
  /// `-lite` répondaient en trois à six secondes, appels d'outils
  /// compris. Un modèle plus petit donne des réponses un peu plus
  /// courtes ; un modèle saturé n'en donne aucune.
  static const defaultModel = String.fromEnvironment(
    'GEMINI_MODEL',
    defaultValue: 'gemini-3.5-flash-lite',
  );

  /// Modèle de cette instance. Injectable pour que les tests couvrent les
  /// deux familles sans toucher à la compilation.
  final String model;

  /// Sortie structurée. À passer à `false`
  /// (`--dart-define=GEMINI_JSON=false`) si le modèle choisi refuse le
  /// schéma : l'application repasse alors en texte libre, sans estimation
  /// de glucides mais sans casser le chat.
  static const useJsonOutput =
      bool.fromEnvironment('GEMINI_JSON', defaultValue: true);

  static const _host = 'generativelanguage.googleapis.com';

  /// Les modèles les plus demandés renvoient couramment 503 « forte
  /// demande ». C'est passager : une ou deux relances valent mieux que de
  /// basculer aussitôt sur le repli local.
  static const _maxRelances = 2;

  /// Nombre de tours d'outils avant d'abandonner. Trois suffisent a
  /// consulter glycemies, repas et activites puis conclure.
  static const _maxToursOutils = 3;
  static const _attente = Duration(milliseconds: 900);

  /// Delai maximum d'un seul appel.
  ///
  /// Soixante secondes, et non trente : sur une connexion mobile lente,
  /// trente secondes suffisaient a peine a envoyer la question et son
  /// contexte, et le patient recevait la reponse de secours alors que le
  /// modele allait repondre. Mieux vaut attendre que repondre a cote.
  ///
  /// Un depassement n'est jamais relance, voir `_post` : relancer une
  /// attente, c'est la doubler.
  static const _delaiParAppel = Duration(seconds: 60);

  /// Budget de l'echange entier, tours d'outils compris.
  ///
  /// Le delai ci-dessus borne un appel, pas la question : avec la boucle
  /// d'outils, quatre appels lents mettraient quatre minutes. Le budget
  /// est pris une fois au debut et se consomme ; chaque appel n'obtient
  /// que ce qu'il en reste. Deux minutes est long pour un ecran qui
  /// tourne, mais c'est une borne, pas une attente ordinaire : une
  /// reponse arrive d'habitude en quelques secondes.
  static const _budgetTotal = Duration(seconds: 120);

  /// En dessous, inutile de tenter un appel de plus : il ne fera
  /// qu'echouer sur le temps restant.
  static const _resteMinimum = Duration(seconds: 5);

  /// Traduit l'echec d'un appel en une phrase lisible sous le message.
  ///
  /// Sans cela, le patient lisait « ClientException: Failed to fetch,
  /// uri=https://generativelanguage.googleapis.com/v1beta/... » en petits
  /// caracteres : une adresse technique qui ne lui apprend rien et qui
  /// laisse croire a un defaut de l'application.
  ///
  /// Le detail n'est pas perdu pour autant : il part dans la console de
  /// debogage, ou le groupe le retrouve.
  static String _causeLisible(Object error) {
    debugPrint('Sokkar : appel a Gemini impossible — $error');

    final texte = error.toString().toLowerCase();
    final reseau = texte.contains('failed to fetch') ||
        texte.contains('failed host lookup') ||
        texte.contains('socketexception') ||
        texte.contains('clientexception') ||
        texte.contains('connection');
    if (reseau) {
      return 'Sokkar n\'a pas pu etre joint. Verifiez votre connexion.';
    }
    return 'Sokkar n\'a pas pu etre joint.';
  }

  /// Ce qu'un appel peut encore attendre : le reste du budget, borne par
  /// le delai d'un appel.
  ///
  /// Leve si le budget est epuise, plutot que de lancer une requete dont
  /// on sait qu'elle n'aura pas le temps d'aboutir.
  static Duration _delaiRestant(DateTime echeance) {
    final reste = echeance.difference(clock.now());
    if (reste < _resteMinimum) {
      throw const AgentUnavailable(
        'Le modele a ete trop lent a repondre. La connexion est '
        'peut-etre trop lente.',
      );
    }
    return reste < _delaiParAppel ? reste : _delaiParAppel;
  }

  static bool _estPassagere(int code) =>
      code == 429 || code == 500 || code == 502 || code == 503;

  static bool get isConfigured => apiKey.isNotEmpty;

  final http.Client _client;
  final String _apiKey;

  @override
  Future<AgentReply> ask(String question, AgentContext context) async {
    if (_apiKey.isEmpty) {
      throw const AgentUnavailable("Aucune cle API n'est configuree.");
    }

    final outils = context.tools;
    final contents = _buildContents(question, context);

    // Le budget demarre ici, pas a chaque appel : c'est la question du
    // patient qui est chronometree, pas la mecanique interne.
    // `clock.now()` et non `DateTime.now()` : l'horloge est remplaçable,
    // donc la borne se vérifie dans un test à temps simulé au lieu de
    // rester une intention écrite en commentaire.
    final echeance = clock.now().add(_budgetTotal);

    // Boucle d'outils : le modele peut demander a consulter le journal, on
    // lui repond, il redemande au besoin. La borne evite qu'un modele qui
    // tourne en rond ne vide le quota.
    for (var tour = 0; tour <= _maxToursOutils; tour++) {
      final body = _requestBody(contents, avecOutils: outils != null);
      final response = await _post(body, echeance);

      final blocked = _blockReason(response.body);
      if (blocked != null) {
        throw AgentUnavailable('Reponse bloquee par le modele ($blocked).');
      }

      final content = _extractContent(response.body);
      if (content == null) {
        throw const AgentUnavailable('Reponse vide du modele.');
      }

      final appels = _functionCalls(content);
      if (appels.isEmpty || outils == null) {
        final text = _joinText(content);
        if (text.trim().isEmpty) {
          throw const AgentUnavailable('Reponse vide du modele.');
        }
        return _toReply(text.trim());
      }

      if (tour == _maxToursOutils) {
        throw const AgentUnavailable(
          'Le modele a demande des donnees sans jamais conclure.',
        );
      }

      // Le contenu du modele repart tel quel, « thoughtSignature »
      // comprise : les modeles recents la reclament pour poursuivre un
      // appel d'outil, et la retirer casse le tour suivant.
      contents.add(content);
      contents.add(await _toolResults(appels, outils));
    }

    throw const AgentUnavailable('Echange avec le modele interrompu.');
  }

  /// Execute les outils demandes et emballe les resultats pour le modele.
  ///
  /// Un outil qui echoue ne fait pas echouer l'echange : on rend l'erreur
  /// au modele, qui saura dire qu'il n'a pas pu consulter le journal.
  static Future<Map<String, Object?>> _toolResults(
    List<Map<String, Object?>> appels,
    JournalTools outils,
  ) async {
    final parts = <Object?>[];
    for (final appel in appels) {
      final nom = appel['name'] as String? ?? '';
      final args =
          (appel['args'] as Map<String, Object?>?) ?? <String, Object?>{};
      Map<String, Object?> resultat;
      try {
        resultat = await outils.call(nom, args);
      } on Object catch (error) {
        resultat = <String, Object?>{'erreur': 'Lecture impossible : $error'};
      }
      parts.add(<String, Object?>{
        'functionResponse': <String, Object?>{
          'name': nom,
          if (appel['id'] != null) 'id': appel['id'],
          'response': resultat,
        },
      });
    }
    return <String, Object?>{'role': 'user', 'parts': parts};
  }

  /// Vrai pour les modeles qui rejettent `thinkingConfig`.
  ///
  /// Teste le nom plutot qu'une liste figee : Google publie regulierement
  /// de nouveaux `-lite`, et une liste close les manquerait.
  bool get _refuseThinkingConfig => model.contains('lite');

  String _requestBody(List<Object?> contents, {required bool avecOutils}) =>
      jsonEncode(<String, Object?>{
        'systemInstruction': <String, Object?>{
          'parts': <Object?>[
            <String, Object?>{'text': agentSystemPrompt},
          ],
        },
        'contents': contents,
        if (avecOutils) 'tools': <Object?>[agentToolDeclarations],
        'generationConfig': <String, Object?>{
          // Assez de liberte pour que la reponse soit vivante et varie
          // d'une fois sur l'autre, pas assez pour qu'elle brode. A 0.3,
          // l'agent repondait juste mais toujours dans les memes termes,
          // ce qui s'entend vite comme un repondeur.
          'temperature': 0.6,
          'maxOutputTokens': 900,
          // La reflexion interne n'apporte rien sur des reponses de cinq
          // lignes : elle coute du temps et des jetons, et elle a ete vue
          // en defaut avec la sortie structuree sur les modeles 2.5.
          //
          // Les modeles -lite refusent ce reglage : ils repondent 400
          // « Request contains an invalid argument » des que le champ est
          // present, quelle que soit sa valeur. Ils ne reflechissent pas
          // par defaut, donc l'omettre ne change rien a leur sortie -- et
          // les mesures du 23/12 donnent 0,7 s sans le champ contre un
          // refus avec.
          if (!_refuseThinkingConfig)
            'thinkingConfig': <String, Object?>{'thinkingBudget': 0},
          if (useJsonOutput) ...<String, Object?>{
            'responseMimeType': 'application/json',
            'responseSchema': agentResponseSchema,
          },
        },
        // Les reglages par defaut bloquent parfois des echanges sur la
        // sante. On n'abaisse que cette categorie, et d'un seul cran.
        'safetySettings': <Object?>[
          <String, Object?>{
            'category': 'HARM_CATEGORY_DANGEROUS_CONTENT',
            'threshold': 'BLOCK_ONLY_HIGH',
          },
        ],
      });

  Future<http.Response> _post(String body, DateTime echeance) async {
    final uri = Uri.https(_host, '/v1beta/models/$model:generateContent');
    final headers = <String, String>{
      'Content-Type': 'application/json',
      // La cle passe par un en-tete, jamais dans l'URL : une URL se
      // retrouve dans les journaux des serveurs intermediaires.
      'x-goog-api-key': _apiKey,
    };

    http.Response? response;
    for (var essai = 0; essai <= _maxRelances; essai++) {
      if (essai > 0) {
        await Future<void>.delayed(_attente * essai);
      }
      final delai = _delaiRestant(echeance);
      try {
        response = await _client
            .post(uri, headers: headers, body: body)
            .timeout(delai);
      } on TimeoutException {
        // Pas de relance apres un depassement : les relances servent aux
        // erreurs qui reviennent vite (503, 429), pas a une attente deja
        // trop longue, qu'elles ne feraient que doubler. Le patient a
        // attendu assez ; l'agent local prend la suite.
        throw AgentUnavailable(
          'Le modele n\'a pas repondu en ${delai.inSeconds} secondes. '
          'La connexion est peut-etre trop lente.',
        );
      } on Exception catch (error) {
        if (essai == _maxRelances) {
          throw AgentUnavailable(_causeLisible(error));
        }
        continue;
      }
      if (!_estPassagere(response.statusCode)) {
        break;
      }
    }

    final reponse = response!;
    if (reponse.statusCode != 200) {
      throw AgentUnavailable(
        'Gemini a repondu ${reponse.statusCode}. '
        '${_errorMessage(reponse.body)}',
      );
    }
    return reponse;
  }

  static Map<String, Object?>? _extractContent(String body) {
    try {
      final json = jsonDecode(body) as Map<String, Object?>;
      final candidates = json['candidates'] as List<Object?>?;
      if (candidates == null || candidates.isEmpty) {
        return null;
      }
      return (candidates.first as Map<String, Object?>)['content']
          as Map<String, Object?>?;
    } on Object {
      return null;
    }
  }

  static List<Map<String, Object?>> _functionCalls(
    Map<String, Object?> content,
  ) {
    final parts = content['parts'] as List<Object?>? ?? <Object?>[];
    return parts
        .whereType<Map<String, Object?>>()
        .map((p) => p['functionCall'])
        .whereType<Map<String, Object?>>()
        .toList();
  }

  static String _joinText(Map<String, Object?> content) {
    final parts = content['parts'] as List<Object?>? ?? <Object?>[];
    return parts
        .whereType<Map<String, Object?>>()
        .map((p) => p['text'] as String? ?? '')
        .join();
  }

  /// Lit la réponse du modèle.
  ///
  /// Le JSON est demandé mais jamais présumé : si le modèle rend du texte
  /// libre — schéma refusé, réponse tronquée, guillemet manquant — on
  /// affiche ce texte plutôt que de perdre la réponse. Le patient voit une
  /// réponse utile ; seule l'inscription au journal est perdue.
  @visibleForTesting
  static AgentReply toReply(String raw) => _toReply(raw);

  static AgentReply _toReply(String raw) {
    if (!useJsonOutput) {
      return AgentReply(text: raw, fromModel: true);
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      // Vu en vrai : le modèle rend parfois du JSON tronqué. Montrer la
      // chaîne brute afficherait des accolades au patient ; on récupère
      // donc la réponse commencée, et à défaut seulement on rend le brut.
      return AgentReply(text: _sauveReponse(raw) ?? raw, fromModel: true);
    }
    if (decoded is! Map<String, Object?>) {
      return AgentReply(text: raw, fromModel: true);
    }

    final answer = (decoded['reponse'] as String?)?.trim();
    if (answer == null || answer.isEmpty) {
      return AgentReply(text: raw, fromModel: true);
    }

    final carbs = (decoded['glucidesEstimesG'] as num?)?.toDouble();
    final meal = (decoded['repasDecrit'] as String?)?.trim();

    // Le journal est ce que le patient a mangé, pas une liste d'idées.
    // Vu en vrai : interrogé sur les glucides d'un plat qu'il venait de
    // proposer, le modèle remplissait les champs et le plat s'inscrivait
    // au journal. On exige donc une réponse explicite à la question
    // « est-ce que le patient dit l'avoir mangé ? ».
    final mange = decoded['repasMange'] == true;
    final journalisable =
        mange && carbs != null && carbs >= 0 && meal != null && meal.isNotEmpty;

    return AgentReply(
      text: answer,
      estimatedCarbsG: journalisable ? carbs : null,
      mealDescription: journalisable ? meal : null,
      fromModel: true,
    );
  }

  /// Récupère le champ `reponse` d'un JSON que l'on n'a pas pu analyser.
  ///
  /// Rien de général : juste de quoi sauver une réponse coupée en route.
  static String? _sauveReponse(String raw) {
    final debut = RegExp(r'"reponse"\s*:\s*"').firstMatch(raw);
    if (debut == null) {
      return null;
    }
    final tampon = StringBuffer();
    for (var i = debut.end; i < raw.length; i++) {
      final c = raw[i];
      if (c == r'\') {
        if (i + 1 >= raw.length) {
          break;
        }
        final suivant = raw[i + 1];
        tampon.write(switch (suivant) {
          'n' => '\n',
          't' => '\t',
          'r' => '',
          _ => suivant,
        });
        i++;
        continue;
      }
      if (c == '"') {
        break;
      }
      tampon.write(c);
    }
    final texte = tampon.toString().trim();
    return texte.isEmpty ? null : texte;
  }

  /// Le motif de blocage, quand le modèle a refusé de répondre.
  static String? _blockReason(String body) {
    try {
      final json = jsonDecode(body) as Map<String, Object?>;
      final feedback = json['promptFeedback'] as Map<String, Object?>?;
      final reason = feedback?['blockReason'] as String?;
      if (reason != null) {
        return reason;
      }
      final candidates = json['candidates'] as List<Object?>?;
      if (candidates == null || candidates.isEmpty) {
        return null;
      }
      final finish =
          (candidates.first as Map<String, Object?>)['finishReason'] as String?;
      if (finish == 'SAFETY' || finish == 'PROHIBITED_CONTENT') {
        return finish;
      }
      return null;
    } on Object {
      return null;
    }
  }

  /// Le profil, les mesures récentes et les derniers messages, tels que la
  /// section 8 les décrit. Aucune donnée d'identité.
  List<Object?> _buildContents(String question, AgentContext context) {
    final resume = StringBuffer()
      ..writeln('Profil du patient :')
      ..writeln(jsonEncode(context.profile.toAiContext()));

    // Avec les outils, on ne pousse plus le journal d'office : le modèle
    // ira le chercher s'il en a besoin. Seule la dernière mesure reste
    // envoyée, parce que presque toute question de sécurité en dépend et
    // qu'un aller-retour d'outil pour ce seul chiffre coûterait une
    // seconde à chaque message.
    final derniere = context.latestReading;
    if (derniere != null) {
      final unit = context.profile.preferredUnit;
      resume.writeln(
        'Dernière mesure : ${derniere.formatted(unit)} '
        '(${derniere.moment.label}, le '
        '${derniere.takenAt.day}/${derniere.takenAt.month}).',
      );
    }

    if (context.tools == null) {
      // Sans outils, le modèle n'a que ce qu'on lui donne.
      if (context.readings.isNotEmpty) {
        final unit = context.profile.preferredUnit;
        resume.writeln(
          'Mesures récentes : ${context.readings.take(20).map((r) => '${r.formatted(unit)} (${r.moment.label})').join(', ')}',
        );
      }
      if (context.meals.isNotEmpty) {
        resume.writeln(
          'Repas récents : ${context.meals.take(5).map((m) => m.estimatedCarbsG == null ? m.description : '${m.description} (~${m.estimatedCarbsG!.round()} g)').join(' ; ')}',
        );
      }
    } else {
      resume.writeln(
        'Le reste du journal est consultable avec tes outils.',
      );
    }

    return <Object?>[
      <String, Object?>{
        'role': 'user',
        'parts': <Object?>[
          <String, Object?>{'text': resume.toString()},
        ],
      },
      <String, Object?>{
        'role': 'model',
        'parts': <Object?>[
          <String, Object?>{
            'text': 'Compris. Je tiens compte de ce profil.',
          },
        ],
      },
      // Pas de troncature ici : `AppState.conversationMemory` a déjà
      // décidé ce que l'agent doit se rappeler. Deux plafonds qui
      // s'ignorent, c'est le second qui gagne en silence.
      for (final message in context.history)
        <String, Object?>{
          'role': message.role == ChatRole.patient ? 'user' : 'model',
          'parts': <Object?>[
            <String, Object?>{'text': message.text},
          ],
        },
      <String, Object?>{
        'role': 'user',
        'parts': <Object?>[
          <String, Object?>{'text': question},
        ],
      },
    ];
  }

  static String _errorMessage(String body) {
    try {
      final json = jsonDecode(body) as Map<String, Object?>;
      final error = json['error'] as Map<String, Object?>?;
      return error?['message'] as String? ?? '';
    } on Object {
      return '';
    }
  }
}

class AgentUnavailable implements Exception {
  const AgentUnavailable(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Agent utilisé par l'application : Gemini quand une clé est fournie, sinon
/// le repli local. En cas d'échec du modèle, la réponse locale prend le
/// relais et le motif est affiché, plutôt que de laisser le chat muet.
class SokkarAgent implements AgentService {
  SokkarAgent({AgentService? remote, AgentService local = const LocalAgent()})
      : _remote = remote ??
            (GeminiAgent.isConfigured
                ? GeminiAgent()
                : (Firebase.apps.isNotEmpty ? FirebaseAgent() : null)),
        _local = local;

  final AgentService? _remote;
  final AgentService _local;

  bool get usesModel => _remote != null;

  @override
  Future<AgentReply> ask(String question, AgentContext context) async {
    final remote = _remote;
    if (remote == null) {
      final reply = await _local.ask(question, context);
      return AgentReply(
        text: reply.text,
        estimatedCarbsG: reply.estimatedCarbsG,
        mealDescription: reply.mealDescription,
        notice: 'Réponse locale : aucune clé Gemini configurée.',
      );
    }

    try {
      return await remote.ask(question, context);
    } on Object catch (error) {
      // Tout est rattrapé, pas seulement `AgentUnavailable`. Une coupure
      // de réseau, un JSON malformé ou un défaut imprévu du modèle
      // remontaient jusqu'à l'écran, qui restait sur son rond tournant
      // sans jamais répondre ni expliquer. Le patient doit toujours
      // obtenir quelque chose : l'agent local répond, et le dit.
      final message =
          error is AgentUnavailable ? error.message : error.toString();
      final reply = await _local.ask(question, context);
      return AgentReply(
        text: reply.text,
        estimatedCarbsG: reply.estimatedCarbsG,
        mealDescription: reply.mealDescription,
        notice: 'Réponse locale : $message',
      );
    }
  }
}
