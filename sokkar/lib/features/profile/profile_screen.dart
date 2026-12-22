import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/constants/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../data/app_state.dart';
import '../../models/patient_profile.dart';
import '../../widgets/sokkar_logo.dart';
import '../onboarding/profile_wizard_screen.dart';
import '../../core/theme/app_shadows.dart';

/// Écran 08 : mon profil. Toutes les réponses du questionnaire restent
/// modifiables (F2).
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _edit(BuildContext context, PatientProfile profile) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ProfileWizardScreen(initial: profile),
        ),
      );

  /// Bascule les rappels, et dit ce qui s'est passé.
  ///
  /// L'activation peut échouer — le patient refuse l'autorisation système.
  /// Dans ce cas l'interrupteur doit revenir seul : `setReminders` n'a rien
  /// changé, donc il suffit de le signaler.
  Future<void> _toggleRappels(
    BuildContext context,
    AppState state, {
    required bool enabled,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await state.setReminders(enabled: enabled);
    if (!ok && enabled) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Les notifications sont refusées. Autorisez-les dans les '
            'réglages de votre téléphone pour recevoir les rappels.',
          ),
        ),
      );
    }
  }

  Future<void> _erase(BuildContext context) async {
    final state = AppScope.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Effacer mes données ?'),
        content: const Text(
          'Votre compte, votre profil, vos mesures, vos repas et vos '
          'activités seront supprimés de cet appareil, et la copie de '
          'sauvegarde chez Firebase sera supprimée aussi. Cette action '
          'est définitive.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.alert),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Effacer'),
          ),
        ],
      ),
    );
    if (confirmed ?? false) {
      await state.eraseEverything();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final profile = state.profile;
    if (profile == null) {
      return const SizedBox.shrink();
    }

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
        children: <Widget>[
          Row(
            children: <Widget>[
              const SokkarLogoAvatar(radius: 28),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      state.account?.displayName ?? 'Mon profil',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    Text(
                      '${profile.diabetesType.label} · '
                      '${profile.treatment.label}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _Card(
            children: <Widget>[
              _ProfileRow(
                icon: LucideIcons.droplet,
                label: 'Type de diabète',
                value: Text(
                  profile.diabetesType == DiabetesType.type1
                      ? 'Type 1'
                      : 'Type 2',
                  style: _valueStyle,
                ),
                onTap: () => _edit(context, profile),
              ),
              _ProfileRow(
                icon: LucideIcons.user,
                label: 'Âge',
                value: Text('${profile.age} ans', style: _valueStyle),
                onTap: () => _edit(context, profile),
              ),
              _ProfileRow(
                icon: LucideIcons.personStanding,
                label: 'Sexe',
                value: Text(profile.sex.label, style: _valueStyle),
                onTap: () => _edit(context, profile),
              ),
              _ProfileRow(
                icon: LucideIcons.activity,
                label: 'Poids · taille',
                value: Text(
                  '${profile.weightKg.round()} kg · '
                  '${profile.heightCm.round()} cm',
                  style: _valueStyle,
                ),
                onTap: () => _edit(context, profile),
              ),
              _ProfileRow(
                icon: LucideIcons.pill,
                label: 'Traitement',
                value: Text(profile.treatment.label, style: _valueStyle),
                onTap: () => _edit(context, profile),
              ),
              _ProfileRow(
                icon: LucideIcons.utensils,
                label: 'Aliments exclus',
                value: profile.excludedFoods.isEmpty
                    ? const Text('Aucun', style: _valueStyle)
                    : Wrap(
                        alignment: WrapAlignment.end,
                        spacing: 6,
                        runSpacing: 6,
                        children: <Widget>[
                          for (final food in profile.excludedFoods)
                            _ExcludedChip(label: food),
                        ],
                      ),
                onTap: () => _edit(context, profile),
                isLast: true,
              ),
            ],
          ),
          const SizedBox(height: 16),
          _Card(
            children: <Widget>[
              _ToggleRow(
                icon: LucideIcons.shieldCheck,
                title: 'Données de santé',
                subtitle: state.account == null
                    ? AppStrings.consentDetail
                    : 'Consentement donné le '
                        '${_date(state.account!.consentGivenAt)}. '
                        '${AppStrings.consentDetail}',
                value: true,
                // Le consentement ne se retire pas d'un interrupteur : il
                // faut effacer ses données, ce que propose le bouton plus bas.
                onChanged: null,
              ),
              _ToggleRow(
                icon: LucideIcons.bell,
                title: 'Rappels',
                subtitle: state.remindersSupported
                    ? 'Mesure à 8 h, repas à 13 h 30, activité à 18 h 30'
                    : 'Indisponible dans un navigateur : seule '
                        'l’application installée sait programmer un rappel.',
                value: state.remindersEnabled,
                // Grisé plutôt qu'inerte : un interrupteur qui s'allume
                // sans rien programmer promettrait des rappels qui
                // n'arriveraient jamais.
                onChanged: state.remindersSupported
                    ? (v) => _toggleRappels(context, state, enabled: v)
                    : null,
                isLast: true,
              ),
            ],
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: state.signOut,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.alert,
              side: const BorderSide(color: AppColors.alert, width: 1.5),
            ),
            icon: const Icon(LucideIcons.logOut, size: 20),
            label: const Text('Se déconnecter'),
          ),
          const SizedBox(height: 14),
          Center(
            child: TextButton.icon(
              onPressed: () => _erase(context),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.textSecondary,
              ),
              icon: const Icon(LucideIcons.trash2, size: 16),
              label: const Text('Effacer mes données de cet appareil'),
            ),
          ),
        ],
      ),
    );
  }

  static const _valueStyle = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w700,
    color: AppColors.navy,
  );

  static String _date(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/${date.year}';
}

class _Card extends StatelessWidget {
  const _Card({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: AppShadows.card,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(children: children),
    );
  }
}

/// Une ligne du profil : pastille, libellé à gauche, valeur à droite,
/// crayon au bout — comme dans la maquette 08.
class _ProfileRow extends StatelessWidget {
  const _ProfileRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
    this.isLast = false,
  });

  final IconData icon;
  final String label;
  final Widget value;
  final VoidCallback onTap;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Row(
              children: <Widget>[
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AppColors.greenLight,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: AppColors.green, size: 18),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontSize: 15,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                // La valeur prend sa largeur naturelle, plafonnée ; le
                // libellé occupe le reste. Rendre les deux flexibles leur
                // ferait partager la place à parts égales et couperait les
                // mots.
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 160),
                  child: Align(
                    alignment: Alignment.centerRight,
                    // Sans widthFactor, l'Align occuperait les 160 px même
                    // pour un texte court, et le libellé serait écrasé.
                    widthFactor: 1,
                    child: value,
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(
                  LucideIcons.pencil,
                  size: 16,
                  color: Color(0xFF8B95A1),
                ),
              ],
            ),
          ),
        ),
        if (!isLast) const Divider(height: 1, color: AppColors.border),
      ],
    );
  }
}

class _ExcludedChip extends StatelessWidget {
  const _ExcludedChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.mealSurface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: Color(0xFF9F4234),
        ),
      ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    this.isLast = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(icon, color: AppColors.green, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.navy,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Switch(
                value: value,
                onChanged: onChanged,
                activeThumbColor: Colors.white,
                activeTrackColor: AppColors.green,
              ),
            ],
          ),
        ),
        if (!isLast) const Divider(height: 1, color: AppColors.border),
      ],
    );
  }
}
