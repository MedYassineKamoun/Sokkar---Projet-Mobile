import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../data/app_state.dart';
import '../../models/activity.dart';
import '../../services/safety_rules.dart';

/// Saisie d'une activité physique (F9), avec le conseil sportif de F6.
///
/// La glycémie du moment conditionne l'avis : il est affiché avant
/// l'enregistrement, pas après.
class AddActivitySheet extends StatefulWidget {
  const AddActivitySheet({super.key});

  static Future<void> show(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: AppColors.background,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (_) => const AddActivitySheet(),
      );

  @override
  State<AddActivitySheet> createState() => _AddActivitySheetState();
}

class _AddActivitySheetState extends State<AddActivitySheet> {
  final _type = TextEditingController();
  int _minutes = 25;
  ActivityIntensity _intensity = ActivityIntensity.moderate;

  @override
  void dispose() {
    _type.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_type.text.trim().isEmpty) {
      return;
    }
    final state = AppScope.of(context);
    final navigator = Navigator.of(context);
    await state.addActivity(
      Activity(
        type: _type.text.trim(),
        durationMinutes: _minutes,
        intensity: _intensity,
        startedAt: DateTime.now(),
        glucoseBeforeMgPerDl: state.latestReading?.mgPerDl,
      ),
    );
    if (mounted) {
      navigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final profile = state.profile;
    final reading = state.latestReading;

    final advice = (profile == null || reading == null)
        ? null
        : SafetyRules.checkBeforeExercise(
            profile: profile,
            mgPerDl: reading.mgPerDl,
          );

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('Noter une activité',
                style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 12),
            if (reading == null)
              const _Advice(
                color: AppColors.infoSurface,
                icon: LucideIcons.info,
                text: 'Aucune glycémie récente : notez-en une pour que '
                    'Sokkar puisse vous conseiller avant l’effort.',
              )
            else if (advice != null && advice.level == SafetyLevel.none)
              _Advice(
                color: AppColors.greenLight,
                icon: LucideIcons.circleCheck,
                text: 'Dernière glycémie ${reading.formatted(state.unit)} : '
                    'activité possible.',
              )
            else if (advice != null)
              _Advice(
                color: AppColors.alertSurface,
                icon: LucideIcons.triangleAlert,
                text: '${reading.formatted(state.unit)} · '
                    '${advice.message}',
              ),
            const SizedBox(height: 16),
            TextField(
              controller: _type,
              decoration: const InputDecoration(labelText: 'Type d’activité'),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: <Widget>[
                for (final suggestion in Activity.suggestions)
                  ActionChip(
                    label: Text(suggestion),
                    onPressed: () => setState(() {
                      _type.text = suggestion;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text('Durée : $_minutes min',
                style: const TextStyle(fontWeight: FontWeight.w600)),
            Slider(
              value: _minutes.toDouble(),
              min: 5,
              max: 180,
              divisions: 35,
              activeColor: AppColors.green,
              onChanged: (v) => setState(() => _minutes = v.round()),
            ),
            const Text('Intensité',
                style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            SegmentedButton<ActivityIntensity>(
              segments: <ButtonSegment<ActivityIntensity>>[
                for (final intensity in ActivityIntensity.values)
                  ButtonSegment<ActivityIntensity>(
                    value: intensity,
                    label: Text(intensity.label),
                  ),
              ],
              selected: <ActivityIntensity>{_intensity},
              onSelectionChanged: (s) => setState(() => _intensity = s.first),
            ),
            const SizedBox(height: 20),
            FilledButton(
              style: AppTheme.confirmButton,
              onPressed: _type.text.trim().isEmpty ? null : _save,
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Advice extends StatelessWidget {
  const _Advice({
    required this.color,
    required this.icon,
    required this.text,
  });

  final Color color;
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 20, color: AppColors.navy),
          const SizedBox(width: 10),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}
