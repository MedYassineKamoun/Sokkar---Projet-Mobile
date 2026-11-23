import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../../models/glucose_reading.dart';
import '../../services/glucose_units.dart';
import '../../services/safety_rules.dart';

/// Écran 07 : alerte de sécurité (F7).
///
/// Cet écran est fixe : son contenu vient des règles codées, jamais d'un
/// appel à l'IA. C'est ce qui garantit qu'une alerte reste fiable même si
/// le modèle se trompe ou n'est pas joignable.
class SafetyAlertScreen extends StatelessWidget {
  const SafetyAlertScreen({
    required this.alert,
    this.reading,
    this.unit,
    super.key,
  });

  final SafetyAlert alert;
  final GlucoseReading? reading;
  final GlucoseUnit? unit;

  @override
  Widget build(BuildContext context) {
    final reading = this.reading;
    final parts = reading == null
        ? const <String>[]
        : GlucoseUnits.format(reading.mgPerDl, unit ?? reading.enteredUnit)
            .split(' ');

    return Scaffold(
      backgroundColor: AppColors.alertSurface,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                children: <Widget>[
                  Center(
                    child: Container(
                      width: 96,
                      height: 96,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        LucideIcons.triangleAlert,
                        color: AppColors.alert,
                        size: 46,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    alert.title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      color: AppColors.alert,
                    ),
                  ),
                  if (parts.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: <Widget>[
                        Text(
                          parts.first,
                          style: const TextStyle(
                            fontSize: 52,
                            fontWeight: FontWeight.w800,
                            height: 1.1,
                            // La valeur reste en bleu nuit : seul le titre
                            // est rouge, comme dans la maquette 07.
                            color: AppColors.navy,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          parts.length > 1 ? parts[1] : '',
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (alert.subtitle != null) ...<Widget>[
                    const SizedBox(height: 4),
                    Text(
                      alert.subtitle!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 15,
                        color: Color(0xFF875E56),
                      ),
                    ),
                  ],
                  const SizedBox(height: 22),
                  if (alert.steps.isNotEmpty)
                    _StepsCard(
                      title: alert.stepsTitle ?? alert.message,
                      steps: alert.steps,
                    )
                  else
                    _PlainCard(text: alert.message),
                  if (alert.blocksExercise) ...<Widget>[
                    const SizedBox(height: 14),
                    const _SportNotice(),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Column(
                children: <Widget>[
                  if (alert.requiresMedicalContact) ...<Widget>[
                    FilledButton.icon(
                      onPressed: () {
                        // Objectif suivant : ouvrir le composeur téléphonique.
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.alert,
                      ),
                      icon: const Icon(LucideIcons.phone),
                      label: const Text('Contacter un médecin ou les urgences'),
                    ),
                    const SizedBox(height: 10),
                  ],
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.alertOnSurface,
                      side: const BorderSide(color: AppColors.alertOnSurface, width: 1.5),
                    ),
                    child: const Text('J’ai remesuré'),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Alerte fixe, sans appel à l’IA',
                    style: TextStyle(fontSize: 13, color: Color(0xFF875E56)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepsCard extends StatelessWidget {
  const _StepsCard({required this.title, required this.steps});

  final String title;
  final List<String> steps;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: AppColors.navy,
            ),
          ),
          const SizedBox(height: 14),
          for (var i = 0; i < steps.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    width: 30,
                    height: 30,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: AppColors.alert,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '${i + 1}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(
                        steps[i],
                        style: const TextStyle(
                          fontSize: 16,
                          height: 1.35,
                          color: AppColors.navy,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _PlainCard extends StatelessWidget {
  const _PlainCard({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 16,
          height: 1.35,
          color: AppColors.navy,
        ),
      ),
    );
  }
}

class _SportNotice extends StatelessWidget {
  const _SportNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.alert, width: 1.2),
      ),
      child: const Row(
        children: <Widget>[
          Icon(LucideIcons.footprints, color: AppColors.alert, size: 22),
          SizedBox(width: 12),
          Expanded(
            child: Text.rich(
              TextSpan(
                style: TextStyle(fontSize: 16, color: AppColors.navy),
                children: <InlineSpan>[
                  TextSpan(
                    text: 'Pas de sport',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  TextSpan(text: ' pour le moment.'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
