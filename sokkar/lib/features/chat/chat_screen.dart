import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/constants/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../data/app_state.dart';
import '../../models/chat_message.dart';
import '../../models/patient_profile.dart';
import '../../widgets/sokkar_logo.dart';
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
    final profile = state.profile;

    return SafeArea(
      child: Column(
        children: <Widget>[
          _ChatHeader(usesModel: state.usesModel),
          Expanded(
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              children: <Widget>[
                if (profile != null) _ProfileChip(profile: profile),
                if (messages.isEmpty) const _EmptyChat(),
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
        ],
      ),
    );
  }
}

/// Puce verte qui rappelle sur quoi l'agent se base.
class _ProfileChip extends StatelessWidget {
  const _ProfileChip({required this.profile});

  final PatientProfile profile;

  /// « a », « a et b », « a, b et c » : une énumération qui se lit.
  static String _enumerate(List<String> items) {
    if (items.length <= 1) {
      return items.join();
    }
    return '${items.sublist(0, items.length - 1).join(', ')} et ${items.last}';
  }

  @override
  Widget build(BuildContext context) {
    final bits = <String>[
      profile.diabetesType == DiabetesType.type1 ? 'type 1' : 'type 2',
      profile.treatment.label.toLowerCase(),
      if (profile.excludedFoods.isNotEmpty)
        'sans ${_enumerate(profile.excludedFoods).toLowerCase()}',
    ];

    return Center(
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: BoxDecoration(
          color: AppColors.greenLight,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          'Profil : ${bits.join(' · ')}',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 14, color: AppColors.navy),
        ),
      ),
    );
  }
}

class _EmptyChat extends StatelessWidget {
  const _EmptyChat();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 60, horizontal: 24),
      child: Text(
        'Posez votre question à Sokkar.\n\n${AppStrings.medicalDisclaimer}',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodySmall,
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
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
          decoration: BoxDecoration(
            color: AppColors.navySoft,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Text(
            message.text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              height: 1.3,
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
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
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
                borderRadius: BorderRadius.circular(22),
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
                              size: 17, color: AppColors.alert),
                          SizedBox(width: 6),
                          Text(
                            'Alerte de sécurité',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: AppColors.alert,
                            ),
                          ),
                        ],
                      ),
                    ),
                  Text(
                    message.text,
                    style: const TextStyle(
                      fontSize: 16,
                      height: 1.35,
                      color: AppColors.navy,
                    ),
                  ),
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
