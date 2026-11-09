import 'package:flutter/material.dart';

import '../../core/constants/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../services/demo_data.dart';
import '../../services/glucose_units.dart';

/// Écran 03 : accueil. Dernière glycémie, résumé du jour et deux raccourcis.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final latest = DemoData.latestReading;
    final unit = DemoData.profile.preferredUnit;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Bonjour',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  Text(
                    'Votre journée',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                ],
              ),
              const CircleAvatar(
                backgroundColor: AppColors.greenLight,
                child: Icon(Icons.water_drop, color: AppColors.green),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.navy,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  'Dernière glycémie',
                  style: TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 4),
                Text(
                  GlucoseUnits.format(latest.mgPerDl, unit),
                  style: const TextStyle(
                    fontSize: 40,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                Text(
                  '${latest.moment.label} · aujourd’hui',
                  style: const TextStyle(color: Colors.white60, fontSize: 13),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text('Résumé du jour',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              _SummaryTile(
                icon: Icons.restaurant,
                value: '${DemoData.meals.length}',
                label: 'repas',
              ),
              const SizedBox(width: 10),
              _SummaryTile(
                icon: Icons.directions_walk,
                value: '${DemoData.activities.first.durationMinutes} min',
                label: 'activité',
              ),
              const SizedBox(width: 10),
              _SummaryTile(
                icon: Icons.water_drop_outlined,
                value: '${DemoData.readings.length}',
                label: 'mesures',
              ),
            ],
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: () {},
            icon: const Icon(Icons.chat_bubble_outline),
            label: const Text('Demander à Sokkar'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () {},
            icon: const Icon(Icons.qr_code_scanner),
            label: const Text('Scanner un produit'),
          ),
          const SizedBox(height: 24),
          Text(
            AppStrings.medicalDisclaimer,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _SummaryTile extends StatelessWidget {
  const _SummaryTile({
    required this.icon,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Column(
            children: <Widget>[
              Icon(icon, color: AppColors.green, size: 20),
              const SizedBox(height: 6),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppColors.navy,
                ),
              ),
              Text(label, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}
