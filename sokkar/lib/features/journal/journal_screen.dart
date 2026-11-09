import 'package:flutter/material.dart';

import '../../core/constants/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../services/demo_data.dart';
import '../../services/glucose_units.dart';

/// Écran 06 : journal en 3 onglets (F8 et F9).
///
/// Le selecteur d'unité en haut à droite change l'affichage sans toucher aux
/// valeurs stockées, qui restent en mg/dL.
class JournalScreen extends StatefulWidget {
  const JournalScreen({super.key});

  @override
  State<JournalScreen> createState() => _JournalScreenState();
}

class _JournalScreenState extends State<JournalScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 3, vsync: this);
  GlucoseUnit _unit = DemoData.profile.preferredUnit;

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text(
                  'Journal',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                _UnitSwitch(
                  unit: _unit,
                  onChanged: (u) => setState(() => _unit = u),
                ),
              ],
            ),
          ),
          TabBar(
            controller: _tabs,
            labelColor: AppColors.green,
            unselectedLabelColor: AppColors.textSecondary,
            indicatorColor: AppColors.green,
            tabs: const <Widget>[
              Tab(text: 'Glycémie'),
              Tab(text: 'Repas'),
              Tab(text: 'Activités'),
            ],
          ),
          Expanded(
            child: TabBarView(
              controller: _tabs,
              children: <Widget>[
                _GlucoseTab(unit: _unit),
                const _MealsTab(),
                const _ActivitiesTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _UnitSwitch extends StatelessWidget {
  const _UnitSwitch({required this.unit, required this.onChanged});

  final GlucoseUnit unit;
  final ValueChanged<GlucoseUnit> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.greenSurface,
        borderRadius: BorderRadius.circular(20),
      ),
      padding: const EdgeInsets.all(3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (final u in GlucoseUnit.values)
            GestureDetector(
              onTap: () => onChanged(u),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: u == unit ? AppColors.navy : Colors.transparent,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Text(
                  u.label,
                  style: TextStyle(
                    fontSize: 12,
                    color: u == unit ? Colors.white : AppColors.textSecondary,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _GlucoseTab extends StatelessWidget {
  const _GlucoseTab({required this.unit});

  final GlucoseUnit unit;

  @override
  Widget build(BuildContext context) {
    final readings = DemoData.readings.reversed.toList();
    final average =
        readings.map((r) => r.mgPerDl).reduce((a, b) => a + b) /
            readings.length;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: <Widget>[
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text(
                  '7 derniers jours',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text('Moyenne ${GlucoseUnits.format(average, unit)}'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        // Objectif 2 : remplacer par un graphique `fl_chart` (F8).
        const SizedBox(height: 8),
        for (final r in readings)
          Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: ListTile(
              leading: const CircleAvatar(
                backgroundColor: AppColors.greenLight,
                child: Icon(Icons.water_drop_outlined,
                    color: AppColors.green, size: 18),
              ),
              title: const Text('Glycémie'),
              subtitle: Text(r.moment.label),
              trailing: Text(
                GlucoseUnits.format(r.mgPerDl, unit),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
      ],
    );
  }
}

class _MealsTab extends StatelessWidget {
  const _MealsTab();

  @override
  Widget build(BuildContext context) {
    final meals = DemoData.meals;
    final total = meals
        .map((m) => m.estimatedCarbsG ?? 0)
        .fold<double>(0, (a, b) => a + b);

    return ListView(
      padding: const EdgeInsets.all(20),
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppColors.navy,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text(
                '≈ ${total.round()} g de glucides',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                '${meals.length} repas',
                style: const TextStyle(color: Colors.white70),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        for (final m in meals)
          Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    m.label ?? 'Repas',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Text(m.description),
                  const SizedBox(height: 8),
                  if (m.isEstimated)
                    Text(
                      '≈ ${m.estimatedCarbsG!.round()} g de glucides '
                      '· approximatif',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 8),
        Text(
          AppStrings.mealEstimateNotice,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

class _ActivitiesTab extends StatelessWidget {
  const _ActivitiesTab();

  @override
  Widget build(BuildContext context) {
    final activities = DemoData.activities;
    final total =
        activities.map((a) => a.durationMinutes).fold<int>(0, (a, b) => a + b);

    return ListView(
      padding: const EdgeInsets.all(20),
      children: <Widget>[
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text(
                  'Cette semaine',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  '$total min',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        for (final a in activities)
          Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: ListTile(
              leading: const CircleAvatar(
                backgroundColor: AppColors.greenLight,
                child: Icon(Icons.directions_run,
                    color: AppColors.green, size: 18),
              ),
              title: Text(a.type),
              subtitle: Text(a.intensity.label),
              trailing: Text(
                '${a.durationMinutes} min',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.alertSurface,
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Row(
            children: <Widget>[
              Icon(Icons.warning_amber_rounded, color: AppColors.alert),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Pas de sport en cas d’hypoglycémie : Sokkar vous le '
                  'rappelle.',
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
