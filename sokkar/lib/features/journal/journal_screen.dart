import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../data/app_state.dart';
import '../../models/activity.dart';
import '../../models/glucose_reading.dart';
import '../../models/meal.dart';
import '../../services/glucose_units.dart';
import '../../services/safety_rules.dart';
import 'add_activity_sheet.dart';
import 'add_meal_sheet.dart';
import 'add_reading_sheet.dart';
import 'journal_pieces.dart';
import '../../core/theme/app_shadows.dart';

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
                  children: <Widget>[
                    Text('Journal',
                        style: Theme.of(context).textTheme.headlineMedium),
                    const Spacer(),
                    _UnitSwitch(unit: state.unit, onChanged: state.setUnit),
                  ],
                ),
              ),
              // Onglets en pastilles, comme dans la maquette 06.
              Container(
                margin: const EdgeInsets.fromLTRB(20, 14, 20, 4),
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.greenLight,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: TabBar(
                  controller: _tabs,
                  indicator: BoxDecoration(
                    color: AppColors.green,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  indicatorSize: TabBarIndicatorSize.tab,
                  dividerColor: Colors.transparent,
                  splashBorderRadius: BorderRadius.circular(14),
                  labelPadding: EdgeInsets.zero,
                  labelColor: Colors.white,
                  // Dans la maquette, un onglet au repos est vert, pas bleu
                  // nuit : il reste rattaché à la pastille active.
                  unselectedLabelColor: AppColors.green,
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
            bottom: 24,
            // Carré arrondi, et non un disque : c'est ce qui le distingue du
            // bouton de scan, rond et vert, au centre de la barre.
            child: Material(
              color: AppColors.navy,
              borderRadius: BorderRadius.circular(20),
              elevation: 0,
              shadowColor: Colors.transparent,
              child: InkWell(
                onTap: _add,
                borderRadius: BorderRadius.circular(20),
                child: const SizedBox(
                  width: 60,
                  height: 60,
                  child: Icon(LucideIcons.plus, color: Colors.white, size: 28),
                ),
              ),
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

  /// L'ordre de la maquette, et non celui de l'énumération : en Tunisie le
  /// g/L vient en premier parce que c'est l'unité des laboratoires.
  static const _order = <GlucoseUnit>[
    GlucoseUnit.gPerL,
    GlucoseUnit.mgPerDl,
    GlucoseUnit.mmolPerL,
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: AppShadows.card,
      ),
      padding: const EdgeInsets.all(3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (final u in _order)
            GestureDetector(
              onTap: () => onChanged(u),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: u == unit ? AppColors.navy : Colors.transparent,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Text(
                  u.label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: u == unit ? FontWeight.w700 : FontWeight.w500,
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

// ---------------------------------------------------------------- glycémie

class _GlucoseTab extends StatelessWidget {
  const _GlucoseTab();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    if (state.readings.isEmpty) {
      return const _EmptyTab(
        icon: LucideIcons.droplet,
        text: 'Aucune mesure enregistrée.\nAppuyez sur + pour en noter une.',
      );
    }

    final today = _todayEntries(state);
    final older = _olderEntries(state);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
      children: <Widget>[
        _WeekChartCard(state: state),
        const SizedBox(height: 6),
        const SectionTitle("Aujourd'hui"),
        if (today.isEmpty)
          const JournalCard(
            child: Text(
              'Rien de noté aujourd’hui.',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          )
        else
          for (final entry in today) entry.build(state),
        // La maquette ne montre que la journée en cours ; les jours passés
        // restent accessibles en dessous plutôt que d'être perdus.
        if (older.isNotEmpty) ...<Widget>[
          const SizedBox(height: 10),
          const SectionTitle('Jours précédents'),
          for (final entry in older) entry.build(state),
        ],
      ],
    );
  }

  /// Le fil de la journée mêle les trois sortes d'entrées, comme dans la
  /// maquette 06a : une glycémie, un repas et une marche s'y suivent.
  static List<_Entry> _todayEntries(AppState state) {
    final entries = <_Entry>[
      for (final r in state.todayReadings) _Entry.reading(r),
      for (final m in state.todayMeals) _Entry.meal(m),
      for (final a in state.todayActivities) _Entry.activity(a),
    ]..sort((a, b) => a.at.compareTo(b.at));
    return entries;
  }

  static List<_Entry> _olderEntries(AppState state) {
    bool isToday(DateTime d) {
      final now = DateTime.now();
      return d.year == now.year && d.month == now.month && d.day == now.day;
    }

    final entries = <_Entry>[
      for (final r in state.readings)
        if (!isToday(r.takenAt)) _Entry.reading(r),
      for (final m in state.meals)
        if (!isToday(m.eatenAt)) _Entry.meal(m),
      for (final a in state.activities)
        if (!isToday(a.startedAt)) _Entry.activity(a),
    ]..sort((a, b) => b.at.compareTo(a.at));
    return entries;
  }
}

/// Une entrée du fil, quelle que soit sa nature.
class _Entry {
  _Entry.reading(this._reading)
      : at = _reading!.takenAt,
        _meal = null,
        _activity = null;
  _Entry.meal(this._meal)
      : at = _meal!.eatenAt,
        _reading = null,
        _activity = null;
  _Entry.activity(this._activity)
      : at = _activity!.startedAt,
        _reading = null,
        _meal = null;

  final DateTime at;
  final GlucoseReading? _reading;
  final Meal? _meal;
  final Activity? _activity;

  Widget build(AppState state) {
    final reading = _reading;
    if (reading != null) {
      final risky =
          SafetyRules.checkGlucose(reading.mgPerDl).level != SafetyLevel.none;
      return TimelineRow(
        icon: LucideIcons.droplet,
        background: risky ? AppColors.alertSurface : AppColors.greenLight,
        foreground: risky ? AppColors.alertOnSurface : AppColors.green,
        title: 'Glycémie',
        subtitle: '${reading.moment.label} · ${_hhmm(reading.takenAt)}',
        trailing: reading.formatted(state.unit),
        trailingColor: risky ? AppColors.alert : AppColors.navy,
      );
    }

    final meal = _meal;
    if (meal != null) {
      return TimelineRow(
        icon: LucideIcons.utensils,
        background: AppColors.alertSurface,
        foreground: AppColors.alertOnSurface,
        title: meal.label ?? 'Repas',
        subtitle: meal.isEstimated
            ? '${meal.description} · ≈ ${meal.estimatedCarbsG!.round()} g '
                'glucides'
            : meal.description,
        trailing: _hhmm(meal.eatenAt),
      );
    }

    final activity = _activity!;
    return TimelineRow(
      icon: _activityIcon(activity.type),
      background: _intensityBackground(activity.intensity),
      foreground: _intensityForeground(activity.intensity),
      title: activity.type,
      subtitle: '${activity.durationMinutes} min · intensité '
          '${activity.intensity.label.toLowerCase()}',
      trailing: '${activity.durationMinutes} min',
    );
  }
}

/// Initiale du jour, du lundi au dimanche.
const _dayLetters = <String>['L', 'M', 'M', 'J', 'V', 'S', 'D'];

String _hhmm(DateTime date) => '${date.hour.toString().padLeft(2, '0')}:'
    '${date.minute.toString().padLeft(2, '0')}';

/// Une icône par famille d'activité, comme dans la maquette 06c où la marche
/// et le vélo d'appartement n'ont pas la même.
IconData _activityIcon(String type) {
  final t = type.toLowerCase();
  if (t.contains('marche') || t.contains('course') || t.contains('rando')) {
    return LucideIcons.footprints;
  }
  if (t.contains('vélo') || t.contains('velo')) {
    return LucideIcons.bike;
  }
  if (t.contains('natation') || t.contains('nage')) {
    return LucideIcons.waves;
  }
  if (t.contains('muscu') || t.contains('renfor')) {
    return LucideIcons.dumbbell;
  }
  return LucideIcons.activity;
}

/// La couleur suit l'intensité : dans la maquette 06c, la pastille d'une
/// activité et sa puce d'intensité sont relevées de la même couleur.
Color _intensityBackground(ActivityIntensity intensity) => switch (intensity) {
      ActivityIntensity.light => AppColors.greenLight,
      ActivityIntensity.moderate => AppColors.infoSurface,
      ActivityIntensity.intense => AppColors.alertSurface,
    };

Color _intensityForeground(ActivityIntensity intensity) => switch (intensity) {
      ActivityIntensity.light => AppColors.green,
      ActivityIntensity.moderate => AppColors.info,
      ActivityIntensity.intense => AppColors.alertOnSurface,
    };

/// Carte « 7 derniers jours » : moyenne et courbe.
class _WeekChartCard extends StatelessWidget {
  const _WeekChartCard({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final average = state.averageLast7DaysMgPerDl;
    final days = _dailyAverages(state);

    return JournalCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Expanded(
                child: Text(
                  '7 derniers jours',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy,
                  ),
                ),
              ),
              if (average != null)
                Text.rich(
                  TextSpan(
                    children: <InlineSpan>[
                      const TextSpan(
                        text: 'Moyenne ',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                      TextSpan(
                        text: GlucoseUnits.format(average, state.unit),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.navy,
                        ),
                      ),
                    ],
                  ),
                  style: const TextStyle(fontSize: 15),
                ),
            ],
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 150,
            child: days.length < 2
                ? const Center(
                    child: Text(
                      'Deux mesures sur deux jours suffisent à tracer la '
                      'courbe.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  )
                : _GlucoseChart(days: days, unit: state.unit),
          ),
        ],
      ),
    );
  }

  /// Un point par jour, et non un par mesure : c'est ce que montre la
  /// maquette, sept points pour sept lettres. La valeur du jour est la
  /// moyenne de ses mesures.
  static Map<int, double> _dailyAverages(AppState state) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final sums = <int, List<double>>{};
    for (final r in state.readingsLast7Days) {
      final day = DateTime(r.takenAt.year, r.takenAt.month, r.takenAt.day);
      final index = 6 - today.difference(day).inDays;
      if (index >= 0 && index <= 6) {
        sums.putIfAbsent(index, () => <double>[]).add(r.mgPerDl);
      }
    }
    return <int, double>{
      for (final e in sums.entries)
        e.key: e.value.reduce((a, b) => a + b) / e.value.length,
    };
  }
}

/// Courbe des sept derniers jours, avec la zone de suivi en fond.
class _GlucoseChart extends StatelessWidget {
  const _GlucoseChart({required this.days, required this.unit});

  /// Borne haute de la zone de suivi, en mg/dL : au-delà, l'agent devient
  /// prudent. La borne basse est le seuil d'hypoglycémie.
  static const _targetHighMgPerDl = 180.0;

  final Map<int, double> days;
  final GlucoseUnit unit;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final low = GlucoseUnits.fromMgPerDl(SafetyRules.hypoLevel1, unit);
    final high = GlucoseUnits.fromMgPerDl(_targetHighMgPerDl, unit);

    final spots = <FlSpot>[
      for (final index in days.keys.toList()..sort())
        FlSpot(index.toDouble(), GlucoseUnits.fromMgPerDl(days[index]!, unit)),
    ];
    final values = spots.map((s) => s.y).toList();
    final minY = <double>[...values, low].reduce((a, b) => a < b ? a : b);
    final maxY = <double>[...values, high].reduce((a, b) => a > b ? a : b);
    final margin = (maxY - minY) * 0.22 + 0.01;
    final bas = minY - margin;
    final haut = maxY + margin;

    // La bande de suivi est posée ici, derrière le graphique, et non par
    // `rangeAnnotations` : fl_chart ne sait tracer qu'un rectangle à angles
    // vifs, là où la maquette l'arrondit. Les deux doivent rester d'accord,
    // donc la conversion valeur → pixel reprend exactement les bornes
    // passées au graphique, et retranche la place réservée aux initiales
    // des jours (`reservedSize` plus bas).
    const placeDesJours = 26.0;

    return LayoutBuilder(
      builder: (context, contraintes) {
        final hauteurTrace = contraintes.maxHeight - placeDesJours;
        double enPixels(double valeur) =>
            (haut - valeur) / (haut - bas) * hauteurTrace;

        return Stack(
          children: <Widget>[
            Positioned(
              left: 0,
              right: 0,
              top: enPixels(high),
              height: enPixels(low) - enPixels(high),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.greenLight,
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
            LineChart(
              LineChartData(
                minX: -0.3,
                maxX: 6.3,
                minY: bas,
                maxY: haut,
                gridData: const FlGridData(show: false),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  leftTitles: const AxisTitles(),
                  topTitles: const AxisTitles(),
                  rightTitles: const AxisTitles(),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 26,
                      interval: 1,
                      getTitlesWidget: (value, meta) {
                        final index = value.round();
                        if (index < 0 ||
                            index > 6 ||
                            (value - index).abs() > 0.01) {
                          return const SizedBox.shrink();
                        }
                        final day = now.subtract(Duration(days: 6 - index));
                        return Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            _dayLetters[day.weekday - 1],
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: index == 6
                                  ? FontWeight.w700
                                  : FontWeight.w400,
                              color: index == 6
                                  ? AppColors.navy
                                  : AppColors.textSecondary,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                lineTouchData: LineTouchData(
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipItems: (touched) => touched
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
                // Le libellé se pose en haut à gauche de la bande. Le trait qui le
                // porte est transparent : seule l'étiquette doit se voir.
                extraLinesData: ExtraLinesData(
                  horizontalLines: <HorizontalLine>[
                    HorizontalLine(
                      y: high,
                      color: Colors.transparent,
                      strokeWidth: 0,
                      label: HorizontalLineLabel(
                        show: true,
                        alignment: Alignment.bottomLeft,
                        padding: const EdgeInsets.only(left: 4, top: 2),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.green,
                        ),
                        labelResolver: (_) => 'zone de suivi',
                      ),
                    ),
                  ],
                ),
                lineBarsData: <LineChartBarData>[
                  LineChartBarData(
                    spots: spots,
                    // Courbe adoucie plutôt que ligne brisée. `preventCurveOverShooting`
                    // empêche le lissage de dépasser sous un creux marqué, ce qui
                    // dessinerait une glycémie plus basse qu'aucune mesure relevée.
                    isCurved: true,
                    curveSmoothness: 0.28,
                    preventCurveOverShooting: true,
                    color: AppColors.green,
                    barWidth: 3.5,
                    isStrokeCapRound: true,
                    isStrokeJoinRound: true,
                    // Le dégradé sous la courbe donne du corps au tracé sans
                    // masquer la bande de suivi : il s'éteint avant le bas.
                    belowBarData: BarAreaData(
                      show: true,
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: <Color>[
                          AppColors.green.withValues(alpha: 0.22),
                          AppColors.green.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                    dotData: FlDotData(
                      getDotPainter: (spot, _, __, ___) {
                        // Un point sorti de la zone de suivi est plein corail : il
                        // doit sauter aux yeux. Les autres sont des pastilles
                        // blanches cerclées de vert, comme dans la maquette.
                        final outside = spot.y < low || spot.y > high;
                        return FlDotCirclePainter(
                          radius: outside ? 6.5 : 5.5,
                          color: outside ? AppColors.alertSoft : Colors.white,
                          strokeColor: outside ? Colors.white : AppColors.green,
                          strokeWidth: outside ? 2.5 : 3,
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

// ------------------------------------------------------------------ repas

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
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
      children: <Widget>[
        _CarbsSummary(totalG: total, mealCount: today.length),
        const SizedBox(height: 18),
        const SectionTitle('Repas enregistrés'),
        for (final meal in meals) _MealCard(meal: meal),
        const SizedBox(height: 4),
        const NoticeCard(
          icon: LucideIcons.sparkles,
          text: 'Décrivez simplement votre repas dans le chat : Sokkar '
              'l’estime et l’ajoute ici.',
          background: AppColors.infoSurface,
          foreground: AppColors.info,
        ),
      ],
    );
  }
}

/// La carte bleu nuit du haut de l'onglet repas.
class _CarbsSummary extends StatelessWidget {
  const _CarbsSummary({required this.totalG, required this.mealCount});

  final double totalG;
  final int mealCount;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      decoration: BoxDecoration(
        color: AppColors.navy,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  "Aujourd'hui",
                  style: TextStyle(fontSize: 15, color: AppColors.greenOnNavy),
                ),
                const SizedBox(height: 4),
                Text.rich(
                  TextSpan(
                    children: <InlineSpan>[
                      TextSpan(
                        text: '≈ ${totalG.round()} g',
                        style: const TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      const TextSpan(
                        text: '  de glucides',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w400,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                '$mealCount',
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                  color: Colors.white,
                ),
              ),
              const Text(
                'repas',
                style: TextStyle(fontSize: 14, color: Colors.white70),
              ),
            ],
          ),
        ],
      ),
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
            style: AppTheme.confirmButton,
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
    return JournalCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const IconChip(
                icon: LucideIcons.utensils,
                background: AppColors.alertSurface,
                foreground: AppColors.alertOnSurface,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            meal.label ?? 'Repas',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.navy,
                            ),
                          ),
                        ),
                        Text(
                          _hhmm(meal.eatenAt),
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      meal.description,
                      style: const TextStyle(
                        fontSize: 15,
                        height: 1.25,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // La phrase entière et le bouton ne tiennent sur une ligne qu'à
          // partir d'environ 400 px. La puce prend donc la place qui reste
          // et sa phrase passe à la ligne à l'intérieur : « Corriger »
          // garde sa place à droite, comme dans la maquette, à toutes les
          // largeurs.
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Expanded(
                child: Pill(
                  text: meal.isEstimated
                      ? '≈ ${meal.estimatedCarbsG!.round()} g de glucides · '
                          'approximatif'
                      : 'Pas encore estimé',
                  background: AppColors.background,
                  foreground: AppColors.navy,
                  fontSize: 12,
                ),
              ),
              const SizedBox(width: 4),
              TextButton.icon(
                onPressed: () => _correct(context),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.green,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  visualDensity: VisualDensity.compact,
                  textStyle: AppTheme.buttonLabel(fontSize: 13),
                ),
                icon: const Icon(LucideIcons.pencil, size: 15),
                label: const Text('Corriger'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// -------------------------------------------------------------- activités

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

    final today = state.todayActivities;
    final older = activities.where((a) => !today.contains(a)).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
      children: <Widget>[
        _WeekActivityCard(activities: activities),
        const SizedBox(height: 6),
        const SectionTitle("Aujourd'hui"),
        if (today.isEmpty)
          const JournalCard(
            child: Text(
              'Pas encore d’activité aujourd’hui.',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          )
        else
          for (final activity in today)
            _ActivityCard(activity: activity, unit: state.unit),
        const SizedBox(height: 4),
        const NoticeCard(
          icon: LucideIcons.triangleAlert,
          text: 'Pas de sport en cas d’hypoglycémie : Sokkar vous le '
              'rappelle.',
          background: AppColors.alertSurface,
          foreground: AppColors.alertOnSurface,
        ),
        if (older.isNotEmpty) ...<Widget>[
          const SizedBox(height: 18),
          const SectionTitle('Jours précédents'),
          for (final activity in older)
            _ActivityCard(activity: activity, unit: state.unit),
        ],
      ],
    );
  }
}

/// Carte « Cette semaine » : total et barres par jour.
class _WeekActivityCard extends StatelessWidget {
  const _WeekActivityCard({required this.activities});

  final List<Activity> activities;

  @override
  Widget build(BuildContext context) {
    final perDay = _minutesPerDay(activities);
    final total = perDay.fold<int>(0, (a, b) => a + b);
    final peak = perDay.fold<int>(0, (a, b) => a > b ? a : b);
    final now = DateTime.now();

    return JournalCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Expanded(
                child: Text(
                  'Cette semaine',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy,
                  ),
                ),
              ),
              Text.rich(
                TextSpan(
                  children: <InlineSpan>[
                    TextSpan(
                      text: '$total',
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        color: AppColors.green,
                      ),
                    ),
                    const TextSpan(
                      text: ' min',
                      style: TextStyle(
                        fontSize: 14,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 96,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: _DayBar(
                      minutes: perDay[i],
                      peak: peak,
                      letter: _dayLetters[
                          now.subtract(Duration(days: 6 - i)).weekday - 1],
                      isToday: i == 6,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static List<int> _minutesPerDay(List<Activity> activities) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final perDay = List<int>.filled(7, 0);
    for (final a in activities) {
      final day = DateTime(
        a.startedAt.year,
        a.startedAt.month,
        a.startedAt.day,
      );
      final index = 6 - today.difference(day).inDays;
      if (index >= 0 && index <= 6) {
        perDay[index] += a.durationMinutes;
      }
    }
    return perDay;
  }
}

class _DayBar extends StatelessWidget {
  const _DayBar({
    required this.minutes,
    required this.peak,
    required this.letter,
    required this.isToday,
  });

  final int minutes;
  final int peak;
  final String letter;
  final bool isToday;

  /// Hauteur du cadre réservé aux barres, étiquette non comprise.
  static const _span = 66.0;

  /// Un jour sans activité garde une barre, réduite à un trait : la semaine
  /// reste lisible d'un coup d'œil, trous compris.
  static const _emptyHeight = 6.0;

  @override
  Widget build(BuildContext context) {
    final height = peak == 0 || minutes == 0
        ? _emptyHeight
        : _emptyHeight + (_span - _emptyHeight) * (minutes / peak);

    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: <Widget>[
        Tooltip(
          message: minutes == 0 ? 'Aucune activité' : '$minutes min',
          child: Container(
            height: height,
            // La maquette donne à la barre un peu moins de 60 % de sa
            // colonne : ce sont les blancs qui font lire la semaine.
            margin: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: minutes == 0
                  ? AppColors.greenBarEmpty
                  : isToday
                      ? AppColors.green
                      : AppColors.greenBar,
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          letter,
          style: TextStyle(
            fontSize: 13,
            fontWeight: isToday ? FontWeight.w700 : FontWeight.w400,
            color: isToday ? AppColors.navy : AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _ActivityCard extends StatelessWidget {
  const _ActivityCard({required this.activity, required this.unit});

  final Activity activity;
  final GlucoseUnit unit;

  @override
  Widget build(BuildContext context) {
    final before = activity.glucoseBeforeMgPerDl;

    return JournalCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              IconChip(
                icon: _activityIcon(activity.type),
                background: _intensityBackground(activity.intensity),
                foreground: _intensityForeground(activity.intensity),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      activity.type,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.navy,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _hhmm(activity.startedAt),
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Text(
                    '${activity.durationMinutes} min',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: AppColors.navy,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Pill(
                    text: activity.intensity.label,
                    background: _intensityBackground(activity.intensity),
                    foreground: _intensityForeground(activity.intensity),
                  ),
                ],
              ),
            ],
          ),
          if (before != null) ...<Widget>[
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                const Icon(
                  LucideIcons.droplet,
                  size: 16,
                  color: AppColors.green,
                ),
                const SizedBox(width: 8),
                const Text(
                  'Glycémie avant : ',
                  style: TextStyle(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                  ),
                ),
                Text(
                  GlucoseUnits.format(before, unit),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
