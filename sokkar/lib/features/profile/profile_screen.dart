import 'package:flutter/material.dart';

import '../../core/constants/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../services/demo_data.dart';

/// Écran 08 : mon profil. Toutes les réponses du questionnaire restent
/// modifiables (F2).
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    const profile = DemoData.profile;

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
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Mon profil',
                    style: Theme.of(context).textTheme.headlineMedium,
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
          const SizedBox(height: 20),
          Card(
            child: Column(
              children: <Widget>[
                _ProfileRow(
                  icon: Icons.water_drop_outlined,
                  label: 'Type de diabète',
                  value: profile.diabetesType.label,
                ),
                _ProfileRow(
                  icon: Icons.person_outline,
                  label: 'Âge',
                  value: '${profile.age} ans',
                ),
                _ProfileRow(
                  icon: Icons.monitor_weight_outlined,
                  label: 'Poids · taille',
                  value: '${profile.weightKg.round()} kg · '
                      '${profile.heightCm.round()} cm',
                ),
                _ProfileRow(
                  icon: Icons.medication_outlined,
                  label: 'Traitement',
                  value: profile.treatment.label,
                ),
                _ProfileRow(
                  icon: Icons.restaurant_outlined,
                  label: 'Aliments exclus',
                  value: profile.excludedFoods.isEmpty
                      ? 'Aucun'
                      : profile.excludedFoods.join(', '),
                  isLast: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: <Widget>[
                SwitchListTile(
                  value: true,
                  activeThumbColor: AppColors.green,
                  onChanged: (_) {},
                  secondary: const Icon(
                    Icons.shield_outlined,
                    color: AppColors.green,
                  ),
                  title: const Text('Données de santé'),
                  subtitle: const Text(
                    'Consentement donné. ${AppStrings.consentDetail}',
                  ),
                ),
                SwitchListTile(
                  value: false,
                  activeThumbColor: AppColors.green,
                  onChanged: (_) {},
                  secondary: const Icon(
                    Icons.notifications_outlined,
                    color: AppColors.green,
                  ),
                  title: const Text('Rappels'),
                  subtitle: const Text('Mesure, repas, activité (optionnel)'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () {},
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.alert,
              side: const BorderSide(color: AppColors.alert),
            ),
            icon: const Icon(Icons.logout),
            label: const Text('Se déconnecter'),
          ),
        ],
      ),
    );
  }
}

class _ProfileRow extends StatelessWidget {
  const _ProfileRow({
    required this.icon,
    required this.label,
    required this.value,
    this.isLast = false,
  });

  final IconData icon;
  final String label;
  final String value;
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
          trailing: const Icon(Icons.edit_outlined, size: 18),
          onTap: () {},
        ),
        if (!isLast) const Divider(height: 1, indent: 72),
      ],
    );
  }
}
