import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/constants/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../data/app_state.dart';
import '../../models/activity.dart';
import '../../models/glucose_reading.dart';
import '../../models/meal.dart';
import '../../services/glucose_units.dart';
import '../../services/safety_rules.dart';
import 'add_activity_sheet.dart';
import 'add_meal_sheet.dart';
import 'add_reading_sheet.dart';

/// Écran 06 : journal en 3 onglets (F8 et F9).
///
/// Le sélecteur d'unité change l'affichage sans toucher aux valeurs
/// stockées, qui restent en mg/dL.
class JournalScreen extends StatefulWidget {
  const JournalScreen({super.key});

  @override
  State<JournalScreen> createState() => _JournalScreenState();
}

class _JournalScreenState extends State<JournalScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 3, vsync: this)
    ..addListener(() => setState(() {}));

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _add() {
    switch (_tabs.index) {
      case 1:
        return AddMealSheet.show(context);
      case 2:
        return AddActivitySheet.show(context);
      default:
        return AddReadingSheet.show(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);

    return SafeArea(
      child: Stack(
        children: <Widget>[
          Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Text('Journal',
                        style: Theme.of(context).textTheme.headlineMedium),
                    _UnitSwitch(
                      unit: state.unit,
                      onChanged: state.setUnit,
                    ),
                  ],
                ),
              ),
              // Onglets en pastilles, comme dans la maquette 06.
              Container(
                margin: const EdgeInsets.fromLTRB(20, 14, 20, 4),
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.greenLight,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: TabBar(
                  controller: _tabs,
                  indicator: BoxDecoration(
                    color: AppColors.green,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  indicatorSize: TabBarIndicatorSize.tab,
                  dividerColor: Colors.transparent,
                  splashBorderRadius: BorderRadius.circular(12),
                  labelColor: Colors.white,
                  unselectedLabelColor: AppColors.navy,
                  labelStyle: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                  unselectedLabelStyle: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                  tabs: const <Widget>[
                    Tab(text: 'Glycémie'),
                    Tab(text: 'Repas'),
                    Tab(text: 'Activités'),
                  ],
                ),
              ),
              Expanded(
                child: TabBarView(
                  controller: _tabs,
                  children: const <Widget>[
                    _GlucoseTab(),
                    _MealsTab(),
                    _ActivitiesTab(),
                  ],
                ),
              ),
            ],
          ),
          Positioned(
            right: 20,
            bottom: 20,
            child: FloatingActionButton(
              heroTag: 'journal-add',
              onPressed: _add,
              backgroundColor: AppColors.navy,
              foregroundColor: Colors.white,
              child: const Icon(LucideIcons.plus),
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
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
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

class _EmptyTab extends StatelessWidget {
  const _EmptyTab({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 40, color: AppColors.textSecondary),
            const SizedBox(height: 12),
            Text(
              text,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _GlucoseTab extends StatelessWidget {
  const _GlucoseTab();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final readings = state.readings;
    if (readings.isEmpty) {
      return const _EmptyTab(
        icon: LucideIcons.droplet,
        text: 'Aucune mesure enregistrée.\nAppuyez sur + pour en noter une.',
      );
    }

    final week = state.readingsLast7Days;
    final average = state.averageLast7DaysMgPerDl;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 90),
      children: <Widget>[
        if (week.length >= 2)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text('7 derniers jours',
                          style: Theme.of(context).textTheme.titleMedium),
                      if (average != null)
                        Text(
                          'Moyenne ${GlucoseUnits.format(average, state.unit)}',
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 170,
                    child: _GlucoseChart(
                      readings: week.reversed.toList(),
                      unit: state.unit,
                    ),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 16),
        for (final reading in readings)
          _ReadingTile(reading: reading, unit: state.unit),
      ],
    );
  }
}

/// Courbe des mesures, avec la zone de suivi en fond.
class _GlucoseChart extends StatelessWidget {
  const _GlucoseChart({required this.readings, required this.unit});

  /// Bornes de la zone de suivi, en mg/dL : au-dessus de l'hypoglycémie et
  /// en dessous du seuil au-delà duquel l'agent devient prudent.
  static const _targetHighMgPerDl = 180.0;

  final List<GlucoseReading> readings;
  final GlucoseUnit unit;

  static const _dayLetters = <String>['L', 'M', 'M', 'J', 'V', 'S', 'D'];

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
    final low = GlucoseUnits.fromMgPerDl(SafetyRules.hypoLevel1, unit);
    final target = GlucoseUnits.fromMgPerDl(_targetHighMgPerDl, unit);
    final minY = <double>[...values, low].reduce((a, b) => a < b ? a : b);
    final maxY = <double>[...values, target].reduce((a, b) => a > b ? a : b);
    final marge = (maxY - minY) * 0.18 + 0.01;

    return LineChart(
      LineChartData(
        minY: minY - marge,
        maxY: maxY + marge,
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          leftTitles: const AxisTitles(),
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 24,
              interval: 1,
              getTitlesWidget: (value, meta) {
                final index = value.round();
                if (index < 0 || index >= readings.length) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    _dayLetters[readings[index].takenAt.weekday - 1],
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipItems: (spots) => spots
                .map(
                  (s) => LineTooltipItem(
                    '${s.y.toStringAsFixed(unit.decimals).replaceAll('.', ',')}'
                    ' ${unit.label}',
                    const TextStyle(color: Colors.white, fontSize: 12),
                  ),
                )
                .toList(),
          ),
        ),
        // La zone de suivi, en fond, comme dans la maquette 06.
        rangeAnnotations: RangeAnnotations(
          horizontalRangeAnnotations: <HorizontalRangeAnnotation>[
            HorizontalRangeAnnotation(
              y1: low,
              y2: target,
              color: AppColors.greenLight.withValues(alpha: 0.55),
            ),
          ],
        ),
        // Repère visuel : en dessous, c'est une hypoglycémie.
        extraLinesData: ExtraLinesData(
          horizontalLines: <HorizontalLine>[
            HorizontalLine(
              y: low,
              color: AppColors.alert.withValues(alpha: 0.4),
              strokeWidth: 1,
              dashArray: <int>[4, 4],
              label: HorizontalLineLabel(
                show: true,
                alignment: Alignment.topLeft,
                padding: const EdgeInsets.only(left: 2, bottom: 2),
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textSecondary,
                ),
                labelResolver: (_) => 'zone de suivi',
              ),
            ),
          ],
        ),
        lineBarsData: <LineChartBarData>[
          LineChartBarData(
            spots: spots,
            isCurved: true,
            curveSmoothness: 0.25,
            color: AppColors.green,
            barWidth: 3,
            dotData: FlDotData(
              getDotPainter: (spot, _, __, ___) => FlDotCirclePainter(
                radius: 4,
                color: spot.y < low ? AppColors.alert : AppColors.green,
                strokeColor: Colors.white,
                strokeWidth: 2,
              ),
            ),
            belowBarData: BarAreaData(
              show: true,
              color: AppColors.greenLight.withValues(alpha: 0.5),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReadingTile extends StatelessWidget {
  const _ReadingTile({required this.reading, required this.unit});

  final GlucoseReading reading;
  final GlucoseUnit unit;

  @override
  Widget build(BuildContext context) {
    final alert = SafetyRules.checkGlucose(reading.mgPerDl);
    final risky = alert.level != SafetyLevel.none;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor:
              risky ? AppColors.alertSurface : AppColors.greenLight,
          child: Icon(
            LucideIcons.droplet,
            size: 18,
            color: risky ? AppColors.alert : AppColors.green,
          ),
        ),
        title: Text(reading.moment.label),
        subtitle: Text(_stamp(reading.takenAt)),
        trailing: Text(
          reading.formatted(unit),
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 16,
            color: risky ? AppColors.alert : AppColors.navy,
          ),
        ),
      ),
    );
  }

  static String _stamp(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')} · '
      '${date.hour.toString().padLeft(2, '0')}:'
      '${date.minute.toString().padLeft(2, '0')}';
}

class _MealsTab extends StatelessWidget {
  const _MealsTab();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final meals = state.meals;
    if (meals.isEmpty) {
      return const _EmptyTab(
        icon: LucideIcons.utensils,
        text: 'Aucun repas enregistré.\nDécrivez-le dans le chat, ou '
            'appuyez sur +.',
      );
    }

    final today = state.todayMeals;
    final total = today
        .map((m) => m.estimatedCarbsG ?? 0)
        .fold<double>(0, (a, b) => a + b);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 90),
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
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Text("Aujourd'hui",
                      style: TextStyle(color: Colors.white70)),
                  Text(
                    '≈ ${total.round()} g de glucides',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              Text(
                '${today.length} repas',
                style: const TextStyle(color: Colors.white70),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        for (final meal in meals) _MealCard(meal: meal),
        const SizedBox(height: 8),
        Text(
          AppStrings.mealEstimateNotice,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

class _MealCard extends StatelessWidget {
  const _MealCard({required this.meal});

  final Meal meal;

  Future<void> _correct(BuildContext context) async {
    final state = AppScope.of(context);
    final controller = TextEditingController(
      text: meal.estimatedCarbsG?.round().toString() ?? '',
    );
    final value = await showDialog<double>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Corriger l’estimation'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(suffixText: 'g de glucides'),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(
              double.tryParse(controller.text.trim().replaceAll(',', '.')),
            ),
            child: const Text('Valider'),
          ),
        ],
      ),
    );
    if (value != null && value >= 0) {
      await state.updateMealCarbs(meal, value);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text(
                  meal.label ?? 'Repas',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(
                  '${meal.eatenAt.hour.toString().padLeft(2, '0')}:'
                  '${meal.eatenAt.minute.toString().padLeft(2, '0')}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
            Text(meal.description),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Flexible(
                  child: Text(
                    meal.isEstimated
                        ? '≈ ${meal.estimatedCarbsG!.round()} g de '
                            'glucides · approximatif'
                        : 'Pas encore estimé',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _correct(context),
                  icon: const Icon(LucideIcons.pencil, size: 16),
                  label: const Text('Corriger'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ActivitiesTab extends StatelessWidget {
  const _ActivitiesTab();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final activities = state.activities;
    if (activities.isEmpty) {
      return const _EmptyTab(
        icon: LucideIcons.footprints,
        text: 'Aucune activité enregistrée.\nAppuyez sur + pour en noter une.',
      );
    }

    final week = activities
        .where(
          (a) => a.startedAt
              .isAfter(DateTime.now().subtract(const Duration(days: 7))),
        )
        .fold<int>(0, (sum, a) => sum + a.durationMinutes);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 90),
      children: <Widget>[
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text('Cette semaine',
                    style: Theme.of(context).textTheme.titleMedium),
                Text(
                  '$week min',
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
        for (final activity in activities)
          _ActivityCard(activity: activity, state: state),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.alertSurface,
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Row(
            children: <Widget>[
              Icon(LucideIcons.triangleAlert, color: AppColors.alert),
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

class _ActivityCard extends StatelessWidget {
  const _ActivityCard({required this.activity, required this.state});

  final Activity activity;
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final before = activity.glucoseBeforeMgPerDl;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: const CircleAvatar(
          backgroundColor: AppColors.greenLight,
          child: Icon(LucideIcons.footprints, color: AppColors.green, size: 18),
        ),
        title: Text(activity.type),
        subtitle: Text(
          before == null
              ? activity.intensity.label
              : '${activity.intensity.label} · glycémie avant : '
                  '${GlucoseUnits.format(before, state.unit)}',
        ),
        trailing: Text(
          '${activity.durationMinutes} min',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}
