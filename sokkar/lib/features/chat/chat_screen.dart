import 'package:flutter/material.dart';

import '../../core/constants/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../models/chat_message.dart';
import '../../services/demo_data.dart';
import '../../services/safety_rules.dart';
import '../safety/safety_alert_screen.dart';

/// Écran 04 : chat avec l'agent (F3).
///
/// Le flux reproduit la section 8 du cahier des charges : contrôle de
/// sécurité d'abord, appel à l'IA seulement si rien n'est détecté.
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _input = TextEditingController();
  final _messages = <ChatMessage>[];

  static const _suggestions = <String>[
    'Que puis-je manger ce soir ?',
    'Puis-je faire du sport maintenant ?',
    'Voilà ma glycémie, que faire ?',
  ];

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _send(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      return;
    }

    setState(() {
      _messages.add(
        ChatMessage(
          role: ChatRole.patient,
          text: trimmed,
          sentAt: DateTime.now(),
        ),
      );
      _input.clear();
    });

    // 1. Contrôle de sécurité, AVANT tout appel à l'IA.
    final alert = SafetyRules.check(
      profile: DemoData.profile,
      reading: DemoData.latestReading,
      symptoms: _detectSymptoms(trimmed),
    );

    if (alert.skipsAi) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => SafetyAlertScreen(
            alert: alert,
            reading: DemoData.latestReading,
          ),
        ),
      );
      setState(() {
        _messages.add(
          ChatMessage(
            role: ChatRole.agent,
            text: alert.message,
            sentAt: DateTime.now(),
            isSafetyAlert: true,
          ),
        );
      });
      return;
    }

    // 2. Objectif 2 : appeler la Cloud Function, qui ajoute le contexte du
    // patient (profil, 7 derniers jours de mesures, 10 derniers messages)
    // puis interroge Gemini. L'application ne parle jamais à Gemini en direct.
    setState(() {
      _messages.add(
        ChatMessage(
          role: ChatRole.agent,
          text: "L'agent n'est pas encore branché. La Cloud Function et "
              "l'API Gemini arrivent à l'objectif 2.",
          sentAt: DateTime.now(),
        ),
      );
    });
  }

  /// Repérage très simple de mots-clés, en attendant un vrai formulaire de
  /// symptômes. Volontairement large : mieux vaut une alerte de trop.
  List<Symptom> _detectSymptoms(String text) {
    final lower = text.toLowerCase();
    return <Symptom>[
      for (final symptom in Symptom.values)
        if (lower.contains(symptom.label.toLowerCase().split(' ').first))
          symptom,
    ];
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        children: <Widget>[
          const _ChatHeader(),
          Expanded(
            child: _messages.isEmpty
                ? const _EmptyChat()
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _messages.length,
                    itemBuilder: (_, i) => _Bubble(message: _messages[i]),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Wrap(
              spacing: 8,
              children: <Widget>[
                for (final s in _suggestions)
                  ActionChip(label: Text(s), onPressed: () => _send(s)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: _input,
                    decoration: const InputDecoration(
                      hintText: 'Écrire à Sokkar...',
                    ),
                    onSubmitted: _send,
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: () => _send(_input.text),
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.green,
                  ),
                  icon: const Icon(Icons.send, color: Colors.white),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ChatHeader extends StatelessWidget {
  const _ChatHeader();

  @override
  Widget build(BuildContext context) {
    const profile = DemoData.profile;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Row(
        children: <Widget>[
          const CircleAvatar(
            backgroundColor: AppColors.navy,
            child: Icon(Icons.auto_awesome, color: Colors.white, size: 18),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                AppStrings.appName,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(
                '${profile.diabetesType.label} · '
                '${profile.treatment.label}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EmptyChat extends StatelessWidget {
  const _EmptyChat();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          'Posez votre question à Sokkar.\n\n${AppStrings.medicalDisclaimer}',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final isPatient = message.role == ChatRole.patient;
    final color = message.isSafetyAlert
        ? AppColors.alertSurface
        : isPatient
            ? AppColors.navy
            : AppColors.surface;

    return Align(
      alignment: isPatient ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        constraints: const BoxConstraints(maxWidth: 300),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          message.text,
          style: TextStyle(
            color: isPatient && !message.isSafetyAlert
                ? Colors.white
                : AppColors.navy,
          ),
        ),
      ),
    );
  }
}
