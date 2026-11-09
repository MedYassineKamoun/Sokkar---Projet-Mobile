import 'package:flutter/material.dart';

/// Palette de Sokkar, reprise des maquettes du dossier `Pages`.
abstract final class AppColors {
  /// Bleu nuit : titres, barres, boutons secondaires.
  static const navy = Color(0xFF0D2137);
  static const navySoft = Color(0xFF14365A);

  /// Vert Sokkar : action principale, états valides.
  static const green = Color(0xFF157A5E);
  static const greenLight = Color(0xFFD9EDE4);
  static const greenSurface = Color(0xFFEAF4EF);

  /// Fonds.
  static const background = Color(0xFFF3F8F5);
  static const surface = Color(0xFFFFFFFF);

  /// Alerte de sécurité (écran 07).
  static const alert = Color(0xFFB03A2E);
  static const alertSurface = Color(0xFFFBE4DE);

  /// Information neutre.
  static const info = Color(0xFF2B5F8A);
  static const infoSurface = Color(0xFFE6EEF7);

  static const textPrimary = navy;
  static const textSecondary = Color(0xFF5B7085);
}
