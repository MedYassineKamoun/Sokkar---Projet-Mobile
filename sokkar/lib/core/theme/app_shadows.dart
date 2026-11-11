import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Les ombres des maquettes.
///
/// Relevées au pixel sous les cartes du dossier `Pages` : l'assombrissement
/// du fond y vaut 8/244 en rouge mais 6/247 en bleu. Une ombre noire
/// donnerait la même proportion sur les trois canaux ; celle des maquettes
/// est donc teintée, et c'est le bleu nuit de la palette qui recale les
/// trois mesures sur le même alpha (≈ 0,035 au plus sombre).
abstract final class AppShadows {
  /// Cartes posées sur le fond menthe : large, basse, à peine visible.
  static final card = <BoxShadow>[
    BoxShadow(
      color: AppColors.navy.withValues(alpha: 0.07),
      blurRadius: 14,
      offset: const Offset(0, 5),
    ),
  ];

  /// Bulles du chat et boutons flottants : plus serrée et plus franche,
  /// parce que l'élément est plus près de l'œil.
  static final raised = <BoxShadow>[
    BoxShadow(
      color: AppColors.navy.withValues(alpha: 0.10),
      blurRadius: 10,
      offset: const Offset(0, 3),
    ),
  ];
}
