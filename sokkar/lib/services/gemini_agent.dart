import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/chat_message.dart';
import 'agent_service.dart';

/// Agent branché sur l'API Gemini.
///
/// La clé n'est jamais écrite dans le dépôt : elle est injectée au lancement
/// par `--dart-define=GEMINI_API_KEY=...`. Elle finit malgré tout dans le
/// binaire livré, ce que la section 11 du cahier des charges voulait éviter
/// avec une Cloud Function. C'est un écart assumé pour le développement
/// local : ne publiez pas un APK contenant une clé que vous tenez à garder.
class GeminiAgent implements AgentService {
  GeminiAgent({http.Client? client}) : _client = client ?? http.Client();

  /// Clé injectée au lancement. Vide par défaut.
  static const apiKey = String.fromEnvironment('GEMINI_API_KEY');

  /// Modèle utilisé. Surchargeable si le nom change côté Google.
  static const model =
      String.fromEnvironment('GEMINI_MODEL', defaultValue: 'gemini-2.5-flash');

  static const _host = 'generativelanguage.googleapis.com';

  static bool get isConfigured => apiKey.isNotEmpty;

  final http.Client _client;

  @override
  Future<AgentReply> ask(String question, AgentContext context) async {
    if (!isConfigured) {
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
        'temperature': 0.4,
        'maxOutputTokens': 700,
      },
    });

    late final http.Response response;
    try {
      response = await _client
          .post(
            uri,
            headers: <String, String>{
              'Content-Type': 'application/json',
              // La clé passe par un en-tête, jamais dans l'URL.
              'x-goog-api-key': apiKey,
            },
            body: body,
          )
          .timeout(const Duration(seconds: 30));
    } on Exception catch (error) {
      throw AgentUnavailable('Appel impossible : $error');
    }

    if (response.statusCode != 200) {
      throw AgentUnavailable(
        'Gemini a répondu ${response.statusCode}. '
        '${_errorMessage(response.body)}',
      );
    }

    final text = _extractText(response.body);
    if (text == null || text.trim().isEmpty) {
      throw const AgentUnavailable('Réponse vide du modèle.');
    }
    return AgentReply(text: text.trim(), fromModel: true);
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
      for (final message in context.history.take(10))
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
