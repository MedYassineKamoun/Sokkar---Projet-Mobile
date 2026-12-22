import 'dart:convert';

import 'package:firebase_ai/firebase_ai.dart';

import '../models/chat_message.dart';
import 'agent_prompt.dart';
import 'agent_service.dart';

/// Agent qui appelle Gemini par Firebase AI Logic : aucune clé dans
/// l'application. N'utilise pas les outils de lecture du journal : les
/// mesures et repas récents sont envoyés directement.
class FirebaseAgent implements AgentService {
  static const _modele =
      String.fromEnvironment('GEMINI_MODEL', defaultValue: 'gemini-3.5-flash');

  GenerativeModel? _model;

  // Créé au premier appel : sans Firebase initialisé (tests), l'erreur
  // est rattrapée par SokkarAgent, qui bascule sur l'agent local.
  GenerativeModel get _m => _model ??= FirebaseAI.googleAI().generativeModel(
        model: _modele,
        systemInstruction: Content.system(agentSystemPrompt),
        generationConfig: GenerationConfig(
          temperature: 0.6,
          maxOutputTokens: 2048,
          responseMimeType: 'application/json',
          responseSchema: Schema.object(
            properties: <String, Schema>{
              'reponse': Schema.string(),
              'glucidesEstimesG': Schema.number(),
              'repasDecrit': Schema.string(),
              'repasMange': Schema.boolean(),
            },
            optionalProperties: <String>[
              'glucidesEstimesG',
              'repasDecrit',
              'repasMange',
            ],
          ),
        ),
      );

  @override
  Future<AgentReply> ask(String question, AgentContext context) async {
    final unit = context.profile.preferredUnit;
    final resume = StringBuffer()
      ..writeln('Profil du patient :')
      ..writeln(jsonEncode(context.profile.toAiContext()));

    final derniere = context.latestReading;
    if (derniere != null) {
      resume.writeln(
        'Dernière mesure : ${derniere.formatted(unit)} '
        '(${derniere.moment.label}, le '
        '${derniere.takenAt.day}/${derniere.takenAt.month}).',
      );
    }
    if (context.readings.isNotEmpty) {
      resume.writeln(
        'Mesures récentes : ${context.readings.take(20).map((r) => '${r.formatted(unit)} (${r.moment.label})').join(', ')}',
      );
    }
    if (context.meals.isNotEmpty) {
      resume.writeln(
        'Repas récents : ${context.meals.take(5).map((m) => m.estimatedCarbsG == null ? m.description : '${m.description} (~${m.estimatedCarbsG!.round()} g)').join(' ; ')}',
      );
    }

    final contents = <Content>[
      Content.text(resume.toString()),
      Content.model(
          <Part>[const TextPart('Compris. Je tiens compte de ce profil.')]),
      for (final message in context.history)
        message.role == ChatRole.patient
            ? Content.text(message.text)
            : Content.model(<Part>[TextPart(message.text)]),
      Content.text(question),
    ];

    final res =
        await _m.generateContent(contents).timeout(const Duration(seconds: 60));
    final text = res.text;
    if (text == null || text.trim().isEmpty) {
      throw Exception('Réponse vide du modèle.');
    }
    return _toReply(text.trim());
  }

  static AgentReply _toReply(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, Object?>) {
        final answer = (decoded['reponse'] as String?)?.trim();
        if (answer != null && answer.isNotEmpty) {
          final carbs = (decoded['glucidesEstimesG'] as num?)?.toDouble();
          final meal = (decoded['repasDecrit'] as String?)?.trim();
          // Le journal est ce que le patient a mangé, pas une liste d'idées.
          final journalisable = decoded['repasMange'] == true &&
              carbs != null &&
              carbs >= 0 &&
              meal != null &&
              meal.isNotEmpty;
          return AgentReply(
            text: answer,
            estimatedCarbsG: journalisable ? carbs : null,
            mealDescription: journalisable ? meal : null,
            fromModel: true,
          );
        }
      }
    } on FormatException {
      // Texte libre : on l'affiche tel quel plutôt que de perdre la réponse.
      return AgentReply(text: _sauveReponse(raw) ?? raw, fromModel: true);
    }
    return AgentReply(text: raw, fromModel: true);
  }

  static String? _sauveReponse(String raw) {
    final debut = RegExp(r'"reponse"\s*:\s*"').firstMatch(raw);
    if (debut == null) return null;
    final tampon = StringBuffer();
    for (var i = debut.end; i < raw.length; i++) {
      final c = raw[i];
      if (c == r'\') {
        if (i + 1 >= raw.length) break;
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
      if (c == '"') break;
      tampon.write(c);
    }
    final texte = tampon.toString().trim();
    return texte.isEmpty ? null : texte;
  }
}
