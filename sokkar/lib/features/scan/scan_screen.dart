import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Écran 05 : scan d'un produit (F5).
///
/// Objectif 2 : `mobile_scanner` pour lire le code-barres, puis appel à
/// Open Food Facts. L'agent donne ensuite son avis selon le profil.
///
/// Attention : Open Food Facts ne fournit pas d'index glycémique. L'avis
/// s'appuie sur les glucides, les sucres, les fibres et le Nutri-Score
/// (point à corriger dans la présentation, section 13 du cahier des charges).
class ScanScreen extends StatelessWidget {
  const ScanScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.navy,
      appBar: AppBar(
        foregroundColor: Colors.white,
        title: const Text('Scanner un produit'),
      ),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Expanded(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Container(
                      width: 260,
                      height: 150,
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.white54, width: 2),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Icon(
                        Icons.qr_code_scanner,
                        color: Colors.white38,
                        size: 64,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Placez le code-barres dans le cadre',
                      style: TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
              ),
            ),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Fiche produit',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Le lecteur de code-barres et Open Food Facts seront '
                    'branchés à l’objectif 2. La fiche affichera les '
                    'glucides, les sucres, les fibres et le Nutri-Score, '
                    'puis l’avis de Sokkar selon votre profil.',
                    style: Theme.of(context).textTheme.bodySmall,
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
