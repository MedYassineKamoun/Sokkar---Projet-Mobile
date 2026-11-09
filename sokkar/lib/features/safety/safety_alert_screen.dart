import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../models/glucose_reading.dart';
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
    super.key,
  });

  final SafetyAlert alert;
  final GlucoseReading? reading;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.alertSurface,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: <Widget>[
            const SizedBox(height: 12),
            const Center(
              child: CircleAvatar(
                radius: 34,
                backgroundColor: Colors.white,
                child: Icon(
                  Icons.warning_amber_rounded,
                  color: AppColors.alert,
                  size: 36,
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              alert.title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: AppColors.alert,
              ),
            ),
            if (reading != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                reading!.formatted(),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 40,
                  fontWeight: FontWeight.w700,
                  color: AppColors.alert,
                ),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              alert.message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 24),
            if (alert.steps.isNotEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      for (var i = 0; i < alert.steps.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              CircleAvatar(
                                radius: 13,
                                backgroundColor: AppColors.alert,
                                child: Text(
                                  '${i + 1}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(child: Text(alert.steps[i])),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            if (alert.blocksExercise) ...<Widget>[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Row(
                  children: <Widget>[
                    Icon(Icons.directions_run, color: AppColors.alert),
                    SizedBox(width: 10),
                    Expanded(child: Text('Pas de sport pour le moment.')),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 20),
            if (alert.requiresMedicalContact)
              FilledButton.icon(
                onPressed: () {
                  // Objectif 2 : ouvrir le composeur telephonique.
                },
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.alert,
                ),
                icon: const Icon(Icons.phone),
                label: const Text('Contacter un médecin ou les urgences'),
              ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () => Navigator.of(context).maybePop(),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.alert,
                side: const BorderSide(color: AppColors.alert),
              ),
              child: const Text('J’ai remesuré'),
            ),
            const SizedBox(height: 16),
            Text(
              'Alerte fixe, sans appel à l’IA.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
