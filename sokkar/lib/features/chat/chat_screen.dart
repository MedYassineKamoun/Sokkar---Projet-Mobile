import 'package:flutter/material.dart';

import '../../core/constants/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../data/app_state.dart';
import '../../models/chat_message.dart';
import '../safety/safety_alert_screen.dart';

/// Écran 04 : chat avec l'agent (F3).
///
/// Le contrôle de sécurité est fait dans `AppState.sendMessage`, avant tout
/// appel au modèle (section 8). Cet écran ne fait que présenter le résultat.
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  bool _sending = false;

  static const _suggestions = <String>[
    'Que puis-je manger ce soir ?',
    'Puis-je faire du sport maintenant ?',
    'Voilà ma glycémie, que faire ?',
  ];

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send(String text) async {
    if (_sending || text.trim().isEmpty) {
      return;
    }
    final state = AppScope.of(context);
    final navigator = Navigator.of(context);

    setState(() {
      _sending = true;
      _input.clear();
    });
    _scrollToEnd();

    final alert = await state.sendMessage(text);

    if (!mounted) {
      return;
    }
    setState(() => _sending = false);
    _scrollToEnd();

    if (alert != null) {
      await navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => SafetyAlertScreen(
            alert: alert,
            reading: state.latestReading,
          ),
        ),
      );
    }
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final messages = state.chat;

    return SafeArea(
      child: Column(
        children: <Widget>[
          const _ChatHeader(),
          Expanded(
            child: messages.isEmpty
                ? const _EmptyChat()
                : ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.all(16),
                    itemCount: messages.length + (_sending ? 1 : 0),
                    itemBuilder: (_, i) => i >= messages.length
                        ? const _Typing()
                        : _Bubble(message: messages[i]),
                  ),
          ),
          if (messages.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Wrap(
                spacing: 8,
                alignment: WrapAlignment.center,
                children: <Widget>[
                  for (final s in _suggestions)
                    ActionChip(
                      label: Text(s),
                      onPressed: _sending ? null : () => _send(s),
                    ),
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
                    enabled: !_sending,
                    decoration: const InputDecoration(
                      hintText: 'Écrire à Sokkar...',
                    ),
                    onSubmitted: _send,
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: _sending ? null : () => _send(_input.text),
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
    final state = AppScope.of(context);
    final profile = state.profile;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Row(
        children: <Widget>[
          const CircleAvatar(
            backgroundColor: AppColors.navy,
            child: Icon(Icons.auto_awesome, color: Colors.white, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(AppStrings.appName,
                    style: Theme.of(context).textTheme.titleMedium),
                Text(
                  profile == null
                      ? AppStrings.tagline
                      : '${profile.diabetesType.label} · '
                          '${profile.treatment.label}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          if (!state.usesModel)
            Tooltip(
              message: 'Aucune clé Gemini : réponses construites localement.',
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.infoSurface,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  'mode local',
                  style: TextStyle(fontSize: 11, color: AppColors.info),
                ),
              ),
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

class _Typing extends StatelessWidget {
  const _Typing();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: AppColors.green,
          ),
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (message.isSafetyAlert)
              const Padding(
                padding: EdgeInsets.only(bottom: 6),
                child: Row(
                  children: <Widget>[
                    Icon(Icons.warning_amber_rounded,
                        size: 16, color: AppColors.alert),
                    SizedBox(width: 6),
                    Text(
                      'Alerte de sécurité',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.alert,
                      ),
                    ),
                  ],
                ),
              ),
            Text(
              message.text,
              style: TextStyle(
                color: isPatient && !message.isSafetyAlert
                    ? Colors.white
                    : AppColors.navy,
              ),
            ),
            if (message.notice != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                message.notice!,
                style: const TextStyle(
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
