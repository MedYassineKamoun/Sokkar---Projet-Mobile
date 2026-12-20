import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../data/app_state.dart';
import '../../models/patient_profile.dart';
import '../../services/glucose_units.dart';
import '../../widgets/segmented_picker.dart';
import '../../widgets/app_card.dart';

/// Écrans 02a à 02e : questionnaire de profil en 5 étapes (F2).
///
/// Le traitement est demandé sans jamais la dose : on veut seulement savoir
/// si le risque d'hypoglycémie est élevé (section 7).
class ProfileWizardScreen extends StatefulWidget {
  const ProfileWizardScreen({this.initial, super.key});

  /// Profil existant à modifier. `null` à la première inscription.
  final PatientProfile? initial;

  bool get isEditing => initial != null;

  @override
  State<ProfileWizardScreen> createState() => _ProfileWizardScreenState();
}

class _ProfileWizardScreenState extends State<ProfileWizardScreen> {
  static const _stepCount = 5;
  static const _commonAllergens = <String>[
    'Gluten',
    'Arachides',
    'Lait',
    'Œufs',
    'Poisson',
    'Porc',
    'Fruits à coque',
    'Soja',
  ];

  final _controller = PageController();
  int _step = 0;

  DiabetesType? _type;
  int _age = 40;
  Sex _sex = Sex.unspecified;
  double _weight = 75;
  double _height = 170;
  Treatment? _treatment;
  final Set<String> _excluded = <String>{};
  ActivityLevel? _activityLevel;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    if (initial == null) {
      return;
    }
    _type = initial.diabetesType;
    _age = initial.age;
    _sex = initial.sex;
    _weight = initial.weightKg;
    _height = initial.heightCm;
    _treatment = initial.treatment;
    _excluded.addAll(initial.excludedFoods);
    _activityLevel = initial.activityLevel;
  }

  bool get _canContinue => switch (_step) {
        0 => _type != null,
        3 => _treatment != null,
        _ => true,
      };

  void _next() {
    if (!_canContinue) {
      return;
    }
    if (_step == _stepCount - 1) {
      _finish();
      return;
    }
    setState(() => _step++);
    _controller.animateToPage(
      _step,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  void _back() {
    if (_step == 0) {
      Navigator.of(context).maybePop();
      return;
    }
    setState(() => _step--);
    _controller.animateToPage(
      _step,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  Future<void> _finish() async {
    final previous = widget.initial;
    final profile = PatientProfile(
      diabetesType: _type!,
      age: _age,
      sex: _sex,
      weightKg: _weight,
      heightCm: _height,
      treatment: _treatment!,
      excludedFoods: _excluded.toList(),
      activityLevel: _activityLevel,
      // L'unité préférée et le mode d'insuline ne sont pas demandés ici :
      // on garde ce qui était déjà enregistré.
      insulinDelivery: previous?.insulinDelivery ?? InsulinDelivery.unknown,
      preferredUnit: previous?.preferredUnit ?? GlucoseUnit.gPerL,
    );

    final state = AppScope.of(context);
    final navigator = Navigator.of(context);
    await state.saveProfile(profile);
    if (!mounted) {
      return;
    }
    // En modification, cet écran a été empilé : il faut le dépiler. À la
    // première inscription, `_Root` bascule tout seul vers l'application.
    if (widget.isEditing) {
      navigator.pop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: <Widget>[
                  IconButton(
                    onPressed: _back,
                    icon: const Icon(LucideIcons.chevronLeft),
                  ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: (_step + 1) / _stepCount,
                        minHeight: 6,
                        backgroundColor: AppColors.greenLight,
                        color: AppColors.green,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text('${_step + 1}/$_stepCount'),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _controller,
                physics: const NeverScrollableScrollPhysics(),
                children: <Widget>[
                  _buildTypeStep(),
                  _buildAgeStep(),
                  _buildMeasuresStep(),
                  _buildTreatmentStep(),
                  _buildAllergiesStep(),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: FilledButton(
                style: AppTheme.confirmButton,
                onPressed: _canContinue ? _next : null,
                child: Text(
                  _step == _stepCount - 1 ? 'Terminer mon profil' : 'Continuer',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTypeStep() => _StepLayout(
        step: 1,
        title: 'Quel est votre type de diabète ?',
        subtitle: "Cela permet d'adapter la prudence des conseils.",
        children: <Widget>[
          for (final type in DiabetesType.values)
            _ChoiceTile(
              icon: LucideIcons.droplet,
              title: type.label,
              subtitle: type.hint,
              selected: _type == type,
              onTap: () => setState(() => _type = type),
            ),
        ],
      );

  Widget _buildAgeStep() => _StepLayout(
        step: 2,
        title: 'Votre âge et votre sexe',
        subtitle: 'Les besoins et les précautions changent avec l’âge.',
        children: <Widget>[
          AppCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: <Widget>[
                Text(
                  '$_age',
                  style: const TextStyle(
                    fontSize: 56,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy,
                  ),
                ),
                const Text('ans'),
                Slider(
                  value: _age.toDouble(),
                  min: 18,
                  max: 100,
                  divisions: 82,
                  activeColor: AppColors.green,
                  onChanged: (v) => setState(() => _age = v.round()),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Sexe',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.navy,
              ),
            ),
          ),
          const SizedBox(height: 10),
          // Le sélecteur rend le choix nul quand on retouche le segment
          // retenu : ici cela revient à ne pas préciser, ce qui est une
          // réponse valable et non une absence de réponse.
          SegmentedPicker<Sex>(
            values: Sex.values,
            labelOf: (sex) => sex.label,
            value: _sex,
            onChanged: (sex) => setState(() => _sex = sex ?? Sex.unspecified),
          ),
        ],
      );

  Widget _buildMeasuresStep() => _StepLayout(
        step: 3,
        title: 'Votre poids et votre taille',
        subtitle: 'Ces mesures servent à estimer vos besoins alimentaires.',
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: _NumberCard(
                  label: 'Poids',
                  value: _weight,
                  unit: 'kg',
                  min: 30,
                  max: 200,
                  onChanged: (v) => setState(() => _weight = v),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _NumberCard(
                  label: 'Taille',
                  value: _height,
                  unit: 'cm',
                  min: 120,
                  max: 220,
                  onChanged: (v) => setState(() => _height = v),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const _InfoBanner(
            text: 'Vous pourrez modifier ces informations à tout moment '
                'dans votre profil.',
          ),
        ],
      );

  Widget _buildTreatmentStep() => _StepLayout(
        step: 4,
        title: 'Quel traitement suivez-vous ?',
        subtitle: 'Sans dose : nous voulons seulement savoir si le risque '
            "d'hypoglycémie est élevé.",
        children: <Widget>[
          for (final treatment in Treatment.values)
            _ChoiceTile(
              icon: switch (treatment) {
                Treatment.insulin => LucideIcons.droplet,
                Treatment.tablets => LucideIcons.pill,
                Treatment.none => LucideIcons.utensils,
              },
              title: treatment.label,
              subtitle: treatment.hint,
              selected: _treatment == treatment,
              onTap: () => setState(() => _treatment = treatment),
            ),
        ],
      );

  Widget _buildAllergiesStep() => _StepLayout(
        step: 5,
        title: 'Allergies et aliments exclus',
        subtitle: 'Sokkar ne vous proposera jamais ces aliments.',
        children: <Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final food in _commonAllergens)
                FilterChip(
                  label: Text(food),
                  selected: _excluded.contains(food),
                  selectedColor: AppColors.green,
                  checkmarkColor: Colors.white,
                  labelStyle: TextStyle(
                    color: _excluded.contains(food)
                        ? Colors.white
                        : AppColors.navy,
                  ),
                  onSelected: (on) => setState(() {
                    if (on) {
                      _excluded.add(food);
                    } else {
                      _excluded.remove(food);
                    }
                  }),
                ),
            ],
          ),
          const SizedBox(height: 28),
          // « facultatif » est une précision, pas un titre : elle reste dans
          // la même ligne mais pas dans la même graisse.
          const Text.rich(
            TextSpan(
              children: <InlineSpan>[
                TextSpan(
                  text: "Niveau d'activité",
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy,
                  ),
                ),
                TextSpan(
                  text: ' (facultatif)',
                  style: TextStyle(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SegmentedPicker<ActivityLevel>(
            values: ActivityLevel.values,
            labelOf: (level) => level.label,
            value: _activityLevel,
            onChanged: (level) => setState(() => _activityLevel = level),
          ),
        ],
      );
}

class _StepLayout extends StatelessWidget {
  const _StepLayout({
    required this.step,
    required this.title,
    required this.subtitle,
    required this.children,
  });

  final int step;
  final String title;
  final String subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.greenLight,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              'Mon profil · étape $step',
              style: const TextStyle(fontSize: 12, color: AppColors.green),
            ),
          ),
          const SizedBox(height: 16),
          Text(title, style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 6),
          Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 24),
          ...children,
        ],
      ),
    );
  }
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: selected ? AppColors.greenSurface : AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? AppColors.green : Colors.black12,
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            children: <Widget>[
              CircleAvatar(
                backgroundColor: AppColors.greenLight,
                child: Icon(icon, color: AppColors.green, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              Icon(
                selected ? LucideIcons.circleCheckBig : LucideIcons.circle,
                color: selected ? AppColors.green : Colors.black26,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NumberCard extends StatelessWidget {
  const _NumberCard({
    required this.label,
    required this.value,
    required this.unit,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final double value;
  final String unit;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      child: Column(
        children: <Widget>[
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          Text(
            value.round().toString(),
            style: const TextStyle(
              fontSize: 34,
              fontWeight: FontWeight.w700,
              color: AppColors.navy,
            ),
          ),
          Text(unit, style: Theme.of(context).textTheme.bodySmall),
          Slider(
            value: value,
            min: min,
            max: max,
            activeColor: AppColors.green,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _InfoBanner extends StatelessWidget {
  const _InfoBanner({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.infoSurface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: <Widget>[
          const Icon(LucideIcons.shield, color: AppColors.info, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}
