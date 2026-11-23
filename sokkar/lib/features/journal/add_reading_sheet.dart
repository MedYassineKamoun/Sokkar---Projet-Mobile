import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../data/app_state.dart';
import '../../models/glucose_reading.dart';
import '../../services/glucose_units.dart';
import '../../services/safety_rules.dart';
import '../../widgets/segmented_picker.dart';
import '../safety/safety_alert_screen.dart';

/// Saisie manuelle d'une glycémie (F8).
///
/// À l'enregistrement, les règles de sécurité sont évaluées tout de suite :
/// une valeur basse ouvre l'écran d'alerte sans passer par le chat.
class AddReadingSheet extends StatefulWidget {
  const AddReadingSheet({super.key});

  static Future<void> show(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: AppColors.background,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (_) => const AddReadingSheet(),
      );

  @override
  State<AddReadingSheet> createState() => _AddReadingSheetState();
}

class _AddReadingSheetState extends State<AddReadingSheet> {
  /// L'ordre de la maquette 06 : le g/L d'abord, unité des laboratoires
  /// tunisiens.
  static const _unitOrder = <GlucoseUnit>[
    GlucoseUnit.gPerL,
    GlucoseUnit.mgPerDl,
    GlucoseUnit.mmolPerL,
  ];

  final _controller = TextEditingController();
  late GlucoseUnit _unit;
  MeasurementMoment _moment = MeasurementMoment.fasting;
  bool _initialised = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialised) {
      _unit = AppScope.of(context).unit;
      _initialised = true;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double? get _value {
    final text = _controller.text.trim().replaceAll(',', '.');
    final value = double.tryParse(text);
    if (value == null || value <= 0) {
      return null;
    }
    return value;
  }

  /// Garde-fou de saisie : une valeur hors de ces bornes est une erreur de
  /// frappe, pas une mesure. Les bornes sont larges à dessein.
  String? get _error {
    final value = _value;
    if (value == null) {
      return null;
    }
    final mgPerDl = GlucoseUnits.toMgPerDl(value, _unit);
    if (mgPerDl < 20 || mgPerDl > 700) {
      return 'Cette valeur semble être une erreur de saisie.';
    }
    return null;
  }

  Future<void> _save() async {
    final value = _value;
    if (value == null || _error != null) {
      return;
    }

    final state = AppScope.of(context);
    final navigator = Navigator.of(context);
    final reading = GlucoseReading.entered(
      value: value,
      unit: _unit,
      moment: _moment,
      takenAt: DateTime.now(),
    );

    await state.addReading(reading);

    // Contrôle immédiat : une hypoglycémie ne doit pas attendre que le
    // patient pose une question (F7).
    final alert = SafetyRules.checkGlucose(reading.mgPerDl);
    if (!mounted) {
      return;
    }
    navigator.pop();
    if (alert.skipsAi) {
      await navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => SafetyAlertScreen(
            alert: alert,
            reading: reading,
            unit: _unit,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('Noter ma glycémie',
              style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
            ],
            style: const TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.w700,
              color: AppColors.navy,
            ),
            decoration: InputDecoration(
              hintText: _unit == GlucoseUnit.gPerL ? '1,12' : '112',
              suffixText: _unit.label,
              // Sans style propre, le suffixe hérite des 32 px de la
              // valeur et lui dispute l'œil.
              suffixStyle: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
              errorText: error,
            ),
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _save(),
          ),
          const SizedBox(height: 20),
          const _FieldLabel('Unité'),
          const SizedBox(height: 8),
          SegmentedPicker<GlucoseUnit>(
            values: _unitOrder,
            labelOf: (u) => u.label,
            value: _unit,
            // L'unité est obligatoire : on ne peut pas la retirer, seulement
            // en choisir une autre.
            onChanged: (u) => setState(() => _unit = u ?? _unit),
          ),
          const SizedBox(height: 20),
          const _FieldLabel('Moment'),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              for (var i = 0; i < MeasurementMoment.values.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: _MomentTile(
                    moment: MeasurementMoment.values[i],
                    selected: _moment == MeasurementMoment.values[i],
                    onTap: () => setState(
                      () => _moment = MeasurementMoment.values[i],
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 24),
          FilledButton(
            style: AppTheme.confirmButton,
            onPressed: (_value != null && error == null) ? _save : null,
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: AppColors.navy,
        ),
      );
}

/// Un moment de mesure : icône au-dessus, libellé en dessous.
///
/// Trois cases de même largeur plutôt que des puces qui se replient :
/// « Après repas » est deux fois plus long que « À jeun », et des puces
/// ajustées au texte donnent une rangée bancale.
class _MomentTile extends StatelessWidget {
  const _MomentTile({
    required this.moment,
    required this.selected,
    required this.onTap,
  });

  final MeasurementMoment moment;
  final bool selected;
  final VoidCallback onTap;

  static IconData _icon(MeasurementMoment moment) => switch (moment) {
        MeasurementMoment.fasting => LucideIcons.sunrise,
        MeasurementMoment.beforeMeal => LucideIcons.utensils,
        MeasurementMoment.afterMeal => LucideIcons.utensilsCrossed,
      };

  @override
  Widget build(BuildContext context) {
    final foreground = selected ? Colors.white : AppColors.navy;

    return Material(
      color: selected ? AppColors.green : AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? AppColors.green : AppColors.borderSurface,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(_icon(moment), size: 22, color: foreground),
              const SizedBox(height: 8),
              Text(
                moment.label,
                textAlign: TextAlign.center,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  color: foreground,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
