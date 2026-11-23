import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/constants/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_shadows.dart';
import '../../data/app_state.dart';
import '../../models/chat_message.dart';
import '../../widgets/sokkar_logo.dart';
import '../safety/safety_alert_screen.dart';
import 'conversations_sheet.dart';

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
  final _focus = FocusNode();
  bool _sending = false;

  /// Amorces de la maquette : elles pré-remplissent le champ, elles
  /// n'envoient pas seules.
  static const _starters = <String, String>{
    'Voilà ma glycémie': 'Voilà ma glycémie : ',
    'J’ai mangé…': 'J’ai mangé ',
    'Est-ce grave ?': 'Est-ce grave ? ',
  };

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    _focus.dispose();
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
            unit: state.unit,
          ),
        ),
      );
    }
  }

  void _prefill(String starter) {
    _input
      ..text = starter
      ..selection = TextSelection.collapsed(offset: starter.length);
    _focus.requestFocus();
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
          _ChatHeader(usesModel: state.usesModel),
          Expanded(
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              children: <Widget>[
                if (messages.isEmpty) _WelcomeChat(onPick: _prefill),
                for (final message in messages) _Bubble(message: message),
                if (_sending) const _Typing(),
              ],
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: <Widget>[
                for (final entry in _starters.entries)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _Starter(
                      label: entry.key,
                      onTap: () => _prefill(entry.value),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            // La marge basse dégage le bouton de scan, qui flotte au-dessus.
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: _input,
                    focusNode: _focus,
                    enabled: !_sending,
                    textInputAction: TextInputAction.send,
                    decoration: InputDecoration(
                      hintText: 'Écrire à Sokkar...',
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 16,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(28),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(28),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(28),
                        borderSide:
                            const BorderSide(color: AppColors.green, width: 1.5),
                      ),
                    ),
                    onSubmitted: _send,
                  ),
                ),
                const SizedBox(width: 10),
                _SendButton(
                  enabled: !_sending,
                  onTap: () => _send(_input.text),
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
  const _ChatHeader({required this.usesModel});

  final bool usesModel;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 8, 16, 14),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: <Widget>[
          const SokkarLogoAvatar(radius: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  AppStrings.appName,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.navy,
                  ),
                ),
                Row(
                  children: <Widget>[
                    Container(
                      width: 9,
                      height: 9,
                      decoration: const BoxDecoration(
                        color: AppColors.green,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Text(
                      usesModel ? 'Agent IA en ligne' : 'Agent IA · mode local',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.green,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Mes conversations',
            onPressed: () => ConversationsSheet.show(context),
            icon: const Icon(
              LucideIcons.messagesSquare,
              color: AppColors.navy,
            ),
          ),
          IconButton(
            tooltip: 'Nouvelle conversation',
            onPressed: () => AppScope.of(context).startNewConversation(),
            icon: const Icon(LucideIcons.squarePen, color: AppColors.navy),
          ),
        ],
      ),
    );
  }
}

/// Puce verte qui rappelle sur quoi l'agent se base.
class _WelcomeChat extends StatelessWidget {
  const _WelcomeChat({required this.onPick});

  final ValueChanged<String> onPick;

  static const _ideas = <_Idea>[
    _Idea(
      icon: LucideIcons.utensils,
      background: AppColors.alertSurface,
      foreground: AppColors.alertOnSurface,
      label: 'Que puis-je manger ce soir ?',
      prefill: 'Que puis-je manger ce soir ?',
    ),
    _Idea(
      icon: LucideIcons.footprints,
      background: AppColors.infoSurface,
      foreground: AppColors.info,
      label: 'Puis-je faire du sport maintenant ?',
      prefill: 'Puis-je faire du sport maintenant ?',
    ),
    _Idea(
      icon: LucideIcons.droplet,
      background: AppColors.greenLight,
      foreground: AppColors.green,
      label: 'Noter ma glycémie du moment',
      prefill: 'Voilà ma glycémie : ',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 28, 4, 8),
      child: Column(
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: AppShadows.raised,
            ),
            child: const SokkarLogo(size: 54),
          ),
          const SizedBox(height: 18),
          const Text(
            'Comment puis-je vous aider ?',
            textAlign: TextAlign.center,
            // 20 px : à 22 le titre passe à la ligne dès 375 px de large.
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: AppColors.navy,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Décrivez un repas, demandez un conseil ou notez une glycémie. '
            'Je tiens compte de votre profil.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              height: 1.35,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 24),
          for (final idea in _ideas)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _IdeaCard(idea: idea, onTap: () => onPick(idea.prefill)),
            ),
        ],
      ),
    );
  }
}

class _Idea {
  const _Idea({
    required this.icon,
    required this.background,
    required this.foreground,
    required this.label,
    required this.prefill,
  });

  final IconData icon;
  final Color background;
  final Color foreground;
  final String label;
  final String prefill;
}

class _IdeaCard extends StatelessWidget {
  const _IdeaCard({required this.idea, required this.onTap});

  final _Idea idea;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // L'ombre est portée par le conteneur : dessinée dans un Ink, elle
    // serait peinte à l'intérieur de la carte et formerait un halo.
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: AppShadows.card,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: <Widget>[
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: idea.background,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(idea.icon, color: idea.foreground, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    idea.label,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.navy,
                    ),
                  ),
                ),
                const Icon(
                  LucideIcons.chevronRight,
                  size: 18,
                  color: AppColors.textSecondary,
                ),
              ],
            ),
          ),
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
        margin: const EdgeInsets.only(left: 44, bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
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

/// Rayons relevés dans la maquette 04 : trois coins à 20, et celui du côté
/// de l'interlocuteur presque carré — c'est lui qui donne à la bulle sa
/// pointe et qui dit de quel côté vient le message.
const _bubbleRadius = 20.0;
const _bubbleTail = 6.0;

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final isPatient = message.role == ChatRole.patient;

    if (isPatient) {
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          margin: const EdgeInsets.only(bottom: 14, left: 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          decoration: BoxDecoration(
            // Le bleu nuit plein de la palette, et non sa variante claire :
            // la maquette relève #0F2A57 dans la bulle du patient.
            color: AppColors.navy,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(_bubbleRadius),
              topRight: Radius.circular(_bubbleRadius),
              bottomLeft: Radius.circular(_bubbleRadius),
              bottomRight: Radius.circular(_bubbleTail),
            ),
            boxShadow: AppShadows.raised,
          ),
          child: Text(
            message.text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              height: 1.35,
            ),
          ),
        ),
      );
    }

    // L'agent : bulle blanche, avec sa pastille en bas à gauche.
    return Padding(
      padding: const EdgeInsets.only(bottom: 14, right: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          Container(
            margin: const EdgeInsets.only(right: 10, bottom: 2),
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: AppShadows.raised,
            ),
            child: const SokkarLogo(size: 22),
          ),
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 18,
                vertical: 16,
              ),
              decoration: BoxDecoration(
                color: message.isSafetyAlert
                    ? AppColors.alertSurface
                    : Colors.white,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(_bubbleRadius),
                  topRight: Radius.circular(_bubbleRadius),
                  bottomLeft: Radius.circular(_bubbleTail),
                  bottomRight: Radius.circular(_bubbleRadius),
                ),
                boxShadow: AppShadows.raised,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (message.isSafetyAlert)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: <Widget>[
                          Icon(LucideIcons.triangleAlert,
                              size: 17, color: AppColors.alertOnSurface),
                          SizedBox(width: 6),
                          Text(
                            'Alerte de sécurité',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: AppColors.alertOnSurface,
                            ),
                          ),
                        ],
                      ),
                    ),
                  _AgentText(message.text),
                  if (message.notice != null) ...<Widget>[
                    const SizedBox(height: 10),
                    Text(
                      message.notice!,
                      style: const TextStyle(
                        fontSize: 13,
                        fontStyle: FontStyle.italic,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// La réponse de l'agent, mise en page ligne par ligne.
///
/// L'agent répond en texte brut, mais sa réponse a une structure : des
/// propositions numérotées, et parfois une estimation de glucides. La
/// maquette 04 les distingue — numéro en gras, estimation en retrait et en
/// gras — au lieu de tout couler dans un seul paragraphe.
class _AgentText extends StatelessWidget {
  const _AgentText(this.text);

  final String text;

  static final _numbered = RegExp(r'^(\d+)\.\s+(.*)$');

  static const _body = TextStyle(
    fontSize: 16,
    height: 1.35,
    color: AppColors.navy,
  );

  @override
  Widget build(BuildContext context) {
    final lines = const LineSplitter().convert(text);
    final blocks = <Widget>[];

    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (line.trim().isEmpty) {
        blocks.add(const SizedBox(height: 10));
        continue;
      }
      if (i > 0 && blocks.isNotEmpty && blocks.last is! SizedBox) {
        blocks.add(const SizedBox(height: 2));
      }

      final numbered = _numbered.firstMatch(line);
      if (numbered != null) {
        blocks.add(
          Text.rich(
            TextSpan(
              children: <InlineSpan>[
                TextSpan(
                  text: '${numbered.group(1)}. ',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                TextSpan(text: numbered.group(2)),
              ],
            ),
            style: _body,
          ),
        );
        continue;
      }

      if (line.trimLeft().startsWith('≈')) {
        blocks.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 0, 4),
            child: Text(
              line.trim(),
              style: _body.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        );
        continue;
      }

      blocks.add(Text(line, style: _body));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: blocks,
    );
  }
}

class _Starter extends StatelessWidget {
  const _Starter({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 13),
        decoration: BoxDecoration(
          color: AppColors.infoSurface,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppColors.navy,
          ),
        ),
      ),
    );
  }
}

class _SendButton extends StatelessWidget {
  const _SendButton({required this.enabled, required this.onTap});

  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: enabled ? onTap : null,
      customBorder: const CircleBorder(),
      child: Container(
        width: 54,
        height: 54,
        decoration: BoxDecoration(
          color: enabled ? AppColors.green : const Color(0xFFD5DCE2),
          shape: BoxShape.circle,
        ),
        child: const Icon(LucideIcons.send, color: Colors.white, size: 22),
      ),
    );
  }
}
