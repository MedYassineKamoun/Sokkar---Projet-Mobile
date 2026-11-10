import 'package:flutter/material.dart';

import '../../core/constants/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../data/app_state.dart';
import '../../models/patient_profile.dart';
import '../onboarding/profile_wizard_screen.dart';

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

  Future<void> _erase(BuildContext context) async {
    final state = AppScope.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Effacer mes données ?'),
        content: const Text(
          'Votre compte, votre profil, vos mesures, vos repas et vos '
          'activités seront supprimés de cet appareil. Cette action est '
          'définitive.',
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
        padding: const EdgeInsets.all(20),
        children: <Widget>[
          Row(
            children: <Widget>[
              const CircleAvatar(
                radius: 26,
                backgroundColor: AppColors.navy,
                child: Icon(Icons.person, color: Colors.white),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('Mon profil',
                        style: Theme.of(context).textTheme.headlineMedium),
                    Text(
                      '${profile.diabetesType.label} · '
                      '${profile.treatment.label}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Modifier mon profil',
                onPressed: () => _edit(context, profile),
                icon: const Icon(Icons.edit_outlined),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Card(
            child: Column(
              children: <Widget>[
                _ProfileRow(
                  icon: Icons.water_drop_outlined,
                  label: 'Type de diabète',
                  value: profile.diabetesType.label,
                  onTap: () => _edit(context, profile),
                ),
                _ProfileRow(
                  icon: Icons.person_outline,
                  label: 'Âge',
                  value: '${profile.age} ans',
                  onTap: () => _edit(context, profile),
                ),
                _ProfileRow(
                  icon: Icons.monitor_weight_outlined,
                  label: 'Poids · taille',
                  value: '${profile.weightKg.round()} kg · '
                      '${profile.heightCm.round()} cm',
                  onTap: () => _edit(context, profile),
                ),
                _ProfileRow(
                  icon: Icons.medication_outlined,
                  label: 'Traitement',
                  value: profile.treatment.label,
                  onTap: () => _edit(context, profile),
                ),
                _ProfileRow(
                  icon: Icons.restaurant_outlined,
                  label: 'Aliments exclus',
                  value: profile.excludedFoods.isEmpty
                      ? 'Aucun'
                      : profile.excludedFoods.join(', '),
                  onTap: () => _edit(context, profile),
                  isLast: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: <Widget>[
                ListTile(
                  leading: const Icon(Icons.shield_outlined,
                      color: AppColors.green),
                  title: const Text('Données de santé'),
                  subtitle: Text(
                    state.account == null
                        ? AppStrings.consentDetail
                        : 'Consentement donné le '
                            '${_date(state.account!.consentGivenAt)}. '
                            '${AppStrings.consentDetail}',
                  ),
                ),
                SwitchListTile(
                  value: state.remindersEnabled,
                  activeThumbColor: AppColors.green,
                  onChanged: (v) => state.setReminders(enabled: v),
                  secondary: const Icon(Icons.notifications_outlined,
                      color: AppColors.green),
                  title: const Text('Rappels'),
                  subtitle: const Text('Mesure, repas, activité (optionnel)'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              leading: const Icon(Icons.inventory_2_outlined,
                  color: AppColors.green),
              title: const Text('Base d’aliments'),
              subtitle: Text(
                '${state.foods.count} produits · '
                '${state.foods.source}, extraits le '
                '${state.foods.extractedOn}',
              ),
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () => _erase(context),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.alert,
              side: const BorderSide(color: AppColors.alert),
            ),
            icon: const Icon(Icons.delete_outline),
            label: const Text('Effacer mes données'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: state.signOut,
            icon: const Icon(Icons.logout),
            label: const Text('Se déconnecter'),
          ),
          const SizedBox(height: 16),
          Text(
            AppStrings.medicalDisclaimer,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  static String _date(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/${date.year}';
}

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
  final String value;
  final VoidCallback onTap;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        ListTile(
          leading: CircleAvatar(
            backgroundColor: AppColors.greenLight,
            child: Icon(icon, color: AppColors.green, size: 18),
          ),
          title: Text(label, style: Theme.of(context).textTheme.bodySmall),
          subtitle: Text(
            value,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: AppColors.navy,
            ),
          ),
          trailing: const Icon(Icons.chevron_right, size: 20),
          onTap: onTap,
        ),
        if (!isLast) const Divider(height: 1, indent: 72),
      ],
    );
  }
}
