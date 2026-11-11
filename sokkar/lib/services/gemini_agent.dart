import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'package:http/http.dart' as http;

import '../models/chat_message.dart';
import 'agent_prompt.dart';
import 'agent_service.dart';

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
  GeminiAgent({http.Client? client, String? apiKey})
      : _client = client ?? http.Client(),
        _apiKey = apiKey ?? GeminiAgent.apiKey;

  /// Clé injectée au lancement. Vide par défaut.
  static const apiKey = String.fromEnvironment('GEMINI_API_KEY');

  /// Modèle utilisé.
  ///
  /// `gemini-2.5-flash` n'est plus servi aux clés récentes : l'API répond
  /// 404 en indiquant un remplaçant. La valeur ci-dessous a été vérifiée
  /// avec une vraie clé. Pour voir ce que la vôtre accepte :
  /// `GET https://generativelanguage.googleapis.com/v1beta/models`.
  static const model =
      String.fromEnvironment('GEMINI_MODEL', defaultValue: 'gemini-3.5-flash');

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
  static const _attente = Duration(milliseconds: 900);

  static bool _estPassagere(int code) =>
      code == 429 || code == 500 || code == 502 || code == 503;

  static bool get isConfigured => apiKey.isNotEmpty;

  final http.Client _client;
  final String _apiKey;

  @override
  Future<AgentReply> ask(String question, AgentContext context) async {
    if (_apiKey.isEmpty) {
      throw const AgentUnavailable("Aucune clé API n'est configurée.");
    }

    final uri = Uri.https(_host, '/v1beta/models/$model:generateContent');
    final body = jsonEncode(<String, Object?>{
      'systemInstruction': <String, Object?>{
        'parts': <Object?>[
          <String, Object?>{'text': agentSystemPrompt},
        ],
      },
      'contents': _buildContents(question, context),
      'generationConfig': <String, Object?>{
        // Peu de liberté : on veut des réponses stables d'une fois sur
        // l'autre, pas de la variété.
        'temperature': 0.3,
        'maxOutputTokens': 900,
        // La réflexion interne n'apporte rien sur des réponses de cinq
        // lignes : elle coûte du temps et des jetons, et elle a été vue
        // en défaut avec la sortie structurée sur les modèles 2.5.
        'thinkingConfig': <String, Object?>{'thinkingBudget': 0},
        if (useJsonOutput) ...<String, Object?>{
          'responseMimeType': 'application/json',
          'responseSchema': agentResponseSchema,
        },
      },
      // Les réglages par défaut bloquent parfois des échanges sur la santé.
      // On n'abaisse que cette catégorie, et seulement d'un cran.
      'safetySettings': <Object?>[
        <String, Object?>{
          'category': 'HARM_CATEGORY_DANGEROUS_CONTENT',
          'threshold': 'BLOCK_ONLY_HIGH',
        },
      ],
    });

    final headers = <String, String>{
      'Content-Type': 'application/json',
      // La clé passe par un en-tête, jamais dans l'URL : une URL se
      // retrouve dans les journaux des serveurs intermédiaires.
      'x-goog-api-key': _apiKey,
    };

    http.Response? response;
    for (var essai = 0; essai <= _maxRelances; essai++) {
      if (essai > 0) {
        await Future<void>.delayed(_attente * essai);
      }
      try {
        response = await _client
            .post(uri, headers: headers, body: body)
            .timeout(const Duration(seconds: 45));
      } on Exception catch (error) {
        if (essai == _maxRelances) {
          throw AgentUnavailable('Appel impossible : $error');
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
        'Gemini a répondu ${reponse.statusCode}. '
        '${_errorMessage(reponse.body)}',
      );
    }
    response = reponse;

    final blocked = _blockReason(response.body);
    if (blocked != null) {
      throw AgentUnavailable('Réponse bloquée par le modèle ($blocked).');
    }

    final text = _extractText(response.body);
    if (text == null || text.trim().isEmpty) {
      throw const AgentUnavailable('Réponse vide du modèle.');
    }
    return _toReply(text.trim());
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

    if (context.readings.isNotEmpty) {
      final unit = context.profile.preferredUnit;
      final mesures = context.readings
          .take(20)
          .map((r) => '${r.formatted(unit)} (${r.moment.label})')
          .join(', ');
      resume.writeln('Mesures récentes : $mesures');
    }

    if (context.meals.isNotEmpty) {
      final repas = context.meals
          .take(5)
          .map((m) => m.estimatedCarbsG == null
              ? m.description
              : '${m.description} (~${m.estimatedCarbsG!.round()} g)')
          .join(' ; ');
      resume.writeln('Repas récents : $repas');
    }

    if (context.activities.isNotEmpty) {
      final sport = context.activities
          .take(5)
          .map((a) => '${a.type} ${a.durationMinutes} min '
              '(${a.intensity.label})')
          .join(' ; ');
      resume.writeln('Activités récentes : $sport');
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

  static String? _extractText(String body) {
    try {
      final json = jsonDecode(body) as Map<String, Object?>;
      final candidates = json['candidates'] as List<Object?>?;
      if (candidates == null || candidates.isEmpty) {
        return null;
      }
      final content =
          (candidates.first as Map<String, Object?>)['content'];
      final parts =
          (content as Map<String, Object?>?)?['parts'] as List<Object?>?;
      if (parts == null) {
        return null;
      }
      return parts
          .whereType<Map<String, Object?>>()
          .map((p) => p['text'] as String? ?? '')
          .join();
    } on Object {
      return null;
    }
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
      : _remote = remote ?? (GeminiAgent.isConfigured ? GeminiAgent() : null),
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
    } on AgentUnavailable catch (error) {
      final reply = await _local.ask(question, context);
      return AgentReply(
        text: reply.text,
        estimatedCarbsG: reply.estimatedCarbsG,
        mealDescription: reply.mealDescription,
        notice: 'Réponse locale : ${error.message}',
      );
    }
  }
}
