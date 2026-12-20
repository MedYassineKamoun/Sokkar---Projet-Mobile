import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/constants/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../data/app_state.dart';
import '../../models/glucose_reading.dart';
import '../../services/glucose_units.dart';
import '../../services/safety_rules.dart';
import '../../widgets/sokkar_logo.dart';
import '../journal/add_reading_sheet.dart';
import '../scan/scan_screen.dart';
import '../../core/theme/app_shadows.dart';

/// Écran 03 : accueil. Dernière glycémie, résumé du jour et deux raccourcis.
class HomeScreen extends StatelessWidget {
  const HomeScreen({this.onOpenTab, super.key});

  /// Permet aux boutons d'ouvrir un autre onglet de la barre du bas.
  final ValueChanged<int>? onOpenTab;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final latest = state.latestReading;
    final minutes =
        state.todayActivities.fold<int>(0, (sum, a) => sum + a.durationMinutes);

    return SafeArea(
      child: ListView(
        // La marge basse dégage le bouton de scan, qui flotte au-dessus.
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    // Le prénom reste sur l'appareil : il sert à saluer,
                    // jamais à renseigner le modèle.
                    if (state.account != null)
                      Text(
                        'Bonjour ${state.account!.greetingName}',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    Text('Votre journée',
                        style: Theme.of(context).textTheme.headlineMedium),
                  ],
                ),
              ),
              const SokkarLogoAvatar(radius: 24),
            ],
          ),
          const SizedBox(height: 18),
          if (latest == null)
            _EmptyReadingCard(onAdd: () => AddReadingSheet.show(context))
          else
            _LatestReadingCard(
              reading: latest,
              unit: state.unit,
              week: state.readingsLast7Days,
              alert: SafetyRules.checkGlucose(latest.mgPerDl),
              onTap: () => AddReadingSheet.show(context),
            ),
          const SizedBox(height: 22),
          Text('Résumé du jour',
              style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              _SummaryTile(
                icon: LucideIcons.utensils,
                iconColor: const Color(0xFFC55B48),
                iconBackground: AppColors.mealSurface,
                value: '${state.todayMeals.length}',
                // « repas » ne prend pas de s au singulier.
                label: 'repas',
              ),
              const SizedBox(width: 12),
              _SummaryTile(
                icon: LucideIcons.activity,
                iconColor: AppColors.green,
                iconBackground: AppColors.greenLight,
                value: '$minutes min',
                label: 'activité',
              ),
              const SizedBox(width: 12),
              _SummaryTile(
                icon: LucideIcons.droplet,
                iconColor: AppColors.info,
                iconBackground: AppColors.infoSurface,
                value: '${state.todayReadings.length}',
                label: state.todayReadings.length > 1 ? 'mesures' : 'mesure',
              ),
            ],
          ),
          const SizedBox(height: 22),
          FilledButton.icon(
            onPressed: () => onOpenTab?.call(1),
            icon: const Icon(LucideIcons.messageCircle),
            label: const Text('Demander à Sokkar'),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const ScanScreen()),
            ),
            icon: const Icon(LucideIcons.scanBarcode),
            label: const Text('Scanner un produit'),
          ),
          const SizedBox(height: 28),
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
    required this.reading,
    required this.unit,
    required this.week,
    required this.alert,
    required this.onTap,
  });

  final GlucoseReading reading;
  final GlucoseUnit unit;
  final List<GlucoseReading> week;
  final SafetyAlert alert;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final risky = alert.level != SafetyLevel.none;
    final parts = GlucoseUnits.format(reading.mgPerDl, unit).split(' ');

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: Container(
        padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
        decoration: BoxDecoration(
          color: risky ? AppColors.alert : AppColors.navy,
          borderRadius: BorderRadius.circular(24),
          boxShadow: AppShadows.card,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Dernière glycémie',
                        style: TextStyle(
                          fontSize: 16,
                          color: risky ? Colors.white70 : AppColors.greenOnNavy,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: <Widget>[
                          Text(
                            parts.first,
                            style: const TextStyle(
                              fontSize: 46,
                              fontWeight: FontWeight.w800,
                              height: 1.1,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            parts.length > 1 ? parts[1] : '',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                              color: Colors.white70,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${reading.moment.label} · ${_when(reading.takenAt)}',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(
                    LucideIcons.droplet,
                    color: risky ? Colors.white : AppColors.greenOnNavy,
                  ),
                ),
              ],
            ),
            if (risky) ...<Widget>[
              const SizedBox(height: 10),
              Text(
                alert.message,
                style: const TextStyle(color: Colors.white, height: 1.3),
              ),
            ] else if (week.length >= 2) ...<Widget>[
              const SizedBox(height: 16),
              SizedBox(
                height: 64,
                child: _Sparkline(
                  readings: week.reversed.toList(),
                  unit: unit,
                ),
              ),
              const SizedBox(height: 8),
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text('Il y a 7 jours',
                      style: TextStyle(color: Colors.white60, fontSize: 13)),
                  Text("Aujourd'hui",
                      style: TextStyle(color: Colors.white60, fontSize: 13)),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  static String _when(DateTime date) {
    final now = DateTime.now();
    final heure = '${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}';
    final sameDay =
        date.year == now.year && date.month == now.month && date.day == now.day;
    return sameDay
        ? 'aujourd’hui, $heure'
        : '${date.day}/${date.month}, $heure';
  }
}

/// Courbe miniature dans la carte, sans axes ni repères.
class _Sparkline extends StatelessWidget {
  const _Sparkline({required this.readings, required this.unit});

  final List<GlucoseReading> readings;
  final GlucoseUnit unit;

  @override
  Widget build(BuildContext context) {
    final spots = <FlSpot>[
      for (var i = 0; i < readings.length; i++)
        FlSpot(
          i.toDouble(),
          GlucoseUnits.fromMgPerDl(readings[i].mgPerDl, unit),
        ),
    ];
    final values = spots.map((s) => s.y).toList();
    final minY = values.reduce((a, b) => a < b ? a : b);
    final maxY = values.reduce((a, b) => a > b ? a : b);
    final marge = (maxY - minY) * 0.35 + 0.01;

    return LineChart(
      LineChartData(
        minY: minY - marge,
        maxY: maxY + marge,
        gridData: const FlGridData(show: false),
        titlesData: const FlTitlesData(show: false),
        borderData: FlBorderData(show: false),
        lineTouchData: const LineTouchData(enabled: false),
        lineBarsData: <LineChartBarData>[
          LineChartBarData(
            spots: spots,
            isCurved: true,
            curveSmoothness: 0.2,
            color: AppColors.greenOnNavy,
            barWidth: 2.5,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[
                  AppColors.greenOnNavy.withValues(alpha: 0.35),
                  AppColors.greenOnNavy.withValues(alpha: 0.02),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyReadingCard extends StatelessWidget {
  const _EmptyReadingCard({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppColors.navy,
        borderRadius: BorderRadius.circular(24),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'Aucune mesure pour le moment',
            style: TextStyle(
              color: Colors.white,
              fontSize: 21,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Notez votre glycémie : Sokkar pourra alors adapter ses conseils '
            'et vous alerter si besoin.',
            style: TextStyle(color: Colors.white70, height: 1.35),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: onAdd,
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: const BorderSide(color: Colors.white54),
              minimumSize: const Size.fromHeight(48),
            ),
            icon: const Icon(LucideIcons.plus),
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
    required this.iconColor,
    required this.iconBackground,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBackground;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: AppShadows.card,
        ),
        child: Column(
          children: <Widget>[
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: iconBackground,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: iconColor, size: 22),
            ),
            const SizedBox(height: 10),
            FittedBox(
              child: Text(
                value,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppColors.navy,
                ),
              ),
            ),
            Text(label, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
