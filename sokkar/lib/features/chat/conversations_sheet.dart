import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_shadows.dart';
import '../../data/app_state.dart';
import '../../data/repository.dart';

/// La liste des conversations.
///
/// Elle n'affiche que des métadonnées — titre, date, nombre de messages —
/// et c'est voulu : les messages sont dans leur propre table, et ouvrir
/// cette liste ne doit en charger aucun.
class ConversationsSheet extends StatelessWidget {
  const ConversationsSheet({super.key});

  static Future<void> show(BuildContext context) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: AppColors.background,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (_) => const ConversationsSheet(),
      );

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final conversations = state.conversations;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Expanded(
                  child: Text(
                    'Mes conversations',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: AppColors.navy,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Fermer',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(LucideIcons.x, color: AppColors.navy),
                ),
              ],
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: () {
                state.startNewConversation();
                Navigator.of(context).pop();
              },
              icon: const Icon(LucideIcons.plus, size: 20),
              label: const Text('Nouvelle conversation'),
            ),
            const SizedBox(height: 18),
            if (conversations.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Text(
                  'Aucune conversation pour le moment.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: conversations.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, i) => _ConversationTile(
                    conversation: conversations[i],
                    selected:
                        conversations[i].id == state.currentConversationId,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ConversationTile extends StatelessWidget {
  const _ConversationTile({
    required this.conversation,
    required this.selected,
  });

  final ConversationSummary conversation;
  final bool selected;

  Future<void> _rename(BuildContext context) async {
    final state = AppScope.of(context);
    final controller = TextEditingController(text: conversation.title);
    final titre = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Renommer'),
        content: TextField(controller: controller, autofocus: true),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Annuler'),
          ),
          FilledButton(
            style: AppTheme.confirmButton,
            onPressed: () =>
                Navigator.of(dialogContext).pop(controller.text.trim()),
            child: const Text('Valider'),
          ),
        ],
      ),
    );
    if (titre != null && titre.isNotEmpty) {
      await state.renameConversation(conversation.id, titre);
    }
  }

  Future<void> _delete(BuildContext context) async {
    final state = AppScope.of(context);
    final confirme = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Supprimer cette conversation ?'),
        content: Text(
          '« ${conversation.title} » et ses '
          '${conversation.messageCount} messages seront effacés. '
          'Cette action est définitive.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.alert),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirme ?? false) {
      await state.deleteConversation(conversation.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: selected
            ? Border.all(color: AppColors.green, width: 1.5)
            : Border.all(color: AppColors.borderSurface),
        boxShadow: AppShadows.card,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () async {
            await state.openConversation(conversation.id);
            if (context.mounted) {
              Navigator.of(context).pop();
            }
          },
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
            child: Row(
              children: <Widget>[
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: selected
                        ? AppColors.green
                        : AppColors.greenLight,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    LucideIcons.messageCircle,
                    size: 19,
                    color: selected ? Colors.white : AppColors.green,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        conversation.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.navy,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${_quand(conversation.updatedAt)} · '
                        '${conversation.messageCount} message'
                        '${conversation.messageCount > 1 ? 's' : ''}',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Options',
                  icon: const Icon(
                    LucideIcons.ellipsisVertical,
                    size: 18,
                    color: AppColors.textSecondary,
                  ),
                  onSelected: (choix) async {
                    if (choix == 'renommer') {
                      await _rename(context);
                    } else {
                      await _delete(context);
                    }
                  },
                  itemBuilder: (_) => <PopupMenuEntry<String>>[
                    const PopupMenuItem<String>(
                      value: 'renommer',
                      child: Text('Renommer'),
                    ),
                    const PopupMenuItem<String>(
                      value: 'supprimer',
                      child: Text('Supprimer'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// « aujourd'hui, 14:30 », « hier », puis la date.
  static String _quand(DateTime date) {
    final now = DateTime.now();
    final jour = DateTime(date.year, date.month, date.day);
    final aujourdhui = DateTime(now.year, now.month, now.day);
    final ecart = aujourdhui.difference(jour).inDays;
    final heure = '${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}';
    if (ecart == 0) {
      return "aujourd'hui, $heure";
    }
    if (ecart == 1) {
      return 'hier, $heure';
    }
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/${date.year}';
  }
}
