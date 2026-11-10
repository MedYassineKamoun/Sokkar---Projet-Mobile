import 'package:flutter/material.dart';

import '../../core/constants/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../data/app_state.dart';
import '../../services/safety_rules.dart';
import '../journal/add_reading_sheet.dart';
import '../scan/scan_screen.dart';

/// Écran 03 : accueil. Dernière glycémie, résumé du jour et deux raccourcis.
class HomeScreen extends StatelessWidget {
  const HomeScreen({this.onOpenTab, super.key});

  /// Permet aux boutons d'ouvrir un autre onglet de la barre du bas.
  final ValueChanged<int>? onOpenTab;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final latest = state.latestReading;
    final minutes = state.todayActivities
        .fold<int>(0, (sum, a) => sum + a.durationMinutes);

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
                  Text('Bonjour',
                      style: Theme.of(context).textTheme.bodySmall),
                  Text('Votre journée',
                      style: Theme.of(context).textTheme.headlineMedium),
                ],
              ),
              const CircleAvatar(
                backgroundColor: AppColors.greenLight,
                child: Icon(Icons.water_drop, color: AppColors.green),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (latest == null)
            _EmptyReadingCard(
              onAdd: () => AddReadingSheet.show(context),
            )
          else
            _LatestReadingCard(
              value: latest.formatted(state.unit),
              moment: latest.moment.label,
              takenAt: latest.takenAt,
              alert: SafetyRules.checkGlucose(latest.mgPerDl),
            ),
          const SizedBox(height: 20),
          Text('Résumé du jour',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              _SummaryTile(
                icon: Icons.restaurant,
                value: '${state.todayMeals.length}',
                label: 'repas',
              ),
              const SizedBox(width: 10),
              _SummaryTile(
                icon: Icons.directions_walk,
                value: '$minutes min',
                label: 'activité',
              ),
              const SizedBox(width: 10),
              _SummaryTile(
                icon: Icons.water_drop_outlined,
                value: '${state.todayReadings.length}',
                label: 'mesures',
              ),
            ],
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: () => onOpenTab?.call(1),
            icon: const Icon(Icons.chat_bubble_outline),
            label: const Text('Demander à Sokkar'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const ScanScreen()),
            ),
            icon: const Icon(Icons.qr_code_scanner),
            label: const Text('Scanner un produit'),
          ),
          const SizedBox(height: 10),
          TextButton.icon(
            onPressed: () => AddReadingSheet.show(context),
            icon: const Icon(Icons.add),
            label: const Text('Noter ma glycémie'),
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
}

class _LatestReadingCard extends StatelessWidget {
  const _LatestReadingCard({
    required this.value,
    required this.moment,
    required this.takenAt,
    required this.alert,
  });

  final String value;
  final String moment;
  final DateTime takenAt;
  final SafetyAlert alert;

  @override
  Widget build(BuildContext context) {
    final risky = alert.level != SafetyLevel.none;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: risky ? AppColors.alert : AppColors.navy,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text('Dernière glycémie',
              style: TextStyle(color: Colors.white70)),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              fontSize: 40,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          Text(
            '$moment · ${_when(takenAt)}',
            style: const TextStyle(color: Colors.white60, fontSize: 13),
          ),
          if (risky) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              alert.message,
              style: const TextStyle(color: Colors.white),
            ),
          ],
        ],
      ),
    );
  }

  static String _when(DateTime date) {
    final now = DateTime.now();
    final heure = '${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}';
    final sameDay =
        date.year == now.year && date.month == now.month && date.day == now.day;
    return sameDay ? 'aujourd’hui, $heure' : '${date.day}/${date.month}, $heure';
  }
}

class _EmptyReadingCard extends StatelessWidget {
  const _EmptyReadingCard({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.navy,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'Aucune mesure pour le moment',
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Notez votre glycémie : Sokkar pourra alors adapter ses conseils '
            'et vous alerter si besoin.',
            style: TextStyle(color: Colors.white70),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: onAdd,
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: const BorderSide(color: Colors.white54),
            ),
            icon: const Icon(Icons.add),
            label: const Text('Noter ma glycémie'),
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
