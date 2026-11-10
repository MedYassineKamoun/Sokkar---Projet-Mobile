import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';
import '../../data/app_state.dart';
import '../../models/glucose_reading.dart';
import '../../services/glucose_units.dart';
import '../../services/safety_rules.dart';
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
              errorText: error,
            ),
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _save(),
          ),
          const SizedBox(height: 16),
          const Text('Unité', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          SegmentedButton<GlucoseUnit>(
            segments: <ButtonSegment<GlucoseUnit>>[
              for (final unit in GlucoseUnit.values)
                ButtonSegment<GlucoseUnit>(
                  value: unit,
                  label: Text(unit.label),
                ),
            ],
            selected: <GlucoseUnit>{_unit},
            onSelectionChanged: (s) => setState(() => _unit = s.first),
          ),
          const SizedBox(height: 16),
          const Text('Moment', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: <Widget>[
              for (final moment in MeasurementMoment.values)
                ChoiceChip(
                  label: Text(moment.label),
                  selected: _moment == moment,
                  selectedColor: AppColors.green,
                  labelStyle: TextStyle(
                    color:
                        _moment == moment ? Colors.white : AppColors.navy,
                  ),
                  onSelected: (_) => setState(() => _moment = moment),
                ),
            ],
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: (_value != null && error == null) ? _save : null,
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );
  }
}
