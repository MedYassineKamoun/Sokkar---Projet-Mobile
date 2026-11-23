import 'package:flutter/material.dart';

import 'app_colors.dart';

abstract final class AppTheme {
  /// La police des maquettes.
  ///
  /// À citer explicitement dans tout `TextStyle` confié à un `ButtonStyle` :
  /// ce style-là ne se fond pas dans le style ambiant, il le remplace. Un
  /// `TextStyle` sans famille y retombe donc sur la police par défaut de la
  /// plateforme — Roboto sur le web — et le libellé du bouton se retrouve
  /// dans une autre police que le reste de l'écran.
  static const fontFamily = 'Poppins';

  /// Le style des libellés de boutons, famille comprise.
  static TextStyle buttonLabel({double fontSize = 17}) => TextStyle(
        fontFamily: fontFamily,
        fontSize: fontSize,
        fontWeight: FontWeight.w700,
      );

  /// Le bouton qui valide et fait avancer : bleu nuit.
  ///
  /// Les maquettes emploient deux couleurs de bouton plein, et la règle se
  /// lit en les comparant : le bleu nuit valide (« Créer mon compte » sur la
  /// 01, « Continuer » sur les cinq écrans 02a à 02e, le « + » du journal),
  /// le vert ouvre le dialogue avec Sokkar (« Demander à Sokkar » sur la 03)
  /// ou le scan (05). Le thème met le vert par défaut ; les boutons de
  /// validation passent par ce style.
  ///
  /// Seul `backgroundColor` est posé : le reste — hauteur, rayon, police —
  /// vient du thème, qu'on ne veut surtout pas réécrire ici.
  static ButtonStyle get confirmButton =>
      FilledButton.styleFrom(backgroundColor: AppColors.navy);

  static ThemeData get light {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.green,
      primary: AppColors.green,
      secondary: AppColors.navy,
      surface: AppColors.surface,
      error: AppColors.alert,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      // Poppins, la police des maquettes : géométrique, bols circulaires,
      // « a » à un seul étage. Embarquée dans assets/fonts.
      fontFamily: fontFamily,
      scaffoldBackgroundColor: AppColors.background,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        foregroundColor: AppColors.navy,
      ),
      // Le thème des Card n'est pas fixé ici : son type a changé entre les
      // versions de Flutter (CardTheme puis CardThemeData). Les Card gardent
      // donc le style Material 3 par défaut.
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(56),
          backgroundColor: AppColors.green,
          foregroundColor: Colors.white,
          disabledBackgroundColor: const Color(0xFFD5DCE2),
          disabledForegroundColor: const Color(0xFF9AA6B2),
          textStyle: buttonLabel(),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(56),
          foregroundColor: AppColors.navy,
          side: const BorderSide(color: AppColors.navy, width: 1.5),
          textStyle: buttonLabel(),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.green, width: 1.5),
        ),
        hintStyle: const TextStyle(color: AppColors.textSecondary),
      ),
      // Texte lisible pour des patients de tout âge (exigence NF4).
      textTheme: const TextTheme(
        headlineMedium: TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.w800,
          height: 1.2,
          color: AppColors.textPrimary,
        ),
        titleMedium: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary,
        ),
        bodyMedium: TextStyle(fontSize: 16, color: AppColors.textPrimary),
        bodySmall: TextStyle(fontSize: 14, color: AppColors.textSecondary),
      ),
    );
  }
}
