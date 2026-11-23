import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sokkar/core/theme/app_colors.dart';
import 'package:sokkar/core/theme/app_theme.dart';

/// Garde-fou de lisibilité.
///
/// Les couleurs de la palette sont relevées dans les maquettes, et plusieurs
/// d'entre elles n'y tenaient pas le contraste WCAG AA. Elles ont été
/// assombries du minimum nécessaire. Sans ce test, la prochaine personne qui
/// réechantillonne une maquette remettra les valeurs d'origine en toute
/// bonne foi, et le texte redeviendra illisible en plein soleil — sans que
/// rien ne la prévienne, parce qu'un contraste faible se voit mal sur un bon
/// écran de bureau.
///
/// On ne teste que les paires qui existent vraiment à l'écran : une paire
/// inventée imposerait des contraintes que le dessin n'a pas à respecter.
void main() {
  /// Luminance relative, formule WCAG 2.1.
  double luminance(Color c) {
    double canal(double v) =>
        v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4) as double;
    return 0.2126 * canal(c.r) + 0.7152 * canal(c.g) + 0.0722 * canal(c.b);
  }

  double ratio(Color a, Color b) {
    final double la = luminance(a);
    final double lb = luminance(b);
    return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
  }

  /// `4.5` pour du texte courant, `3.0` pour un texte large (>= 24 px, ou
  /// >= 18.66 px en gras) et pour un élément d'interface porteur de sens.
  void exige(String ou, Color texte, Color fond, double seuil) {
    final double r = ratio(texte, fond);
    expect(
      r,
      greaterThanOrEqualTo(seuil),
      reason: '$ou : contraste ${r.toStringAsFixed(2)}, '
          'il en faut $seuil.',
    );
  }

  group('Texte secondaire — c\'est bodySmall, 14 px, partout', () {
    // Ces quatre fonds sont ceux sur lesquels il se pose réellement.
    test('sur une carte blanche', () {
      exige('textSecondary / surface', AppColors.textSecondary,
          AppColors.surface, 4.5);
    });

    test('sur le fond menthe de l\'application', () {
      exige('textSecondary / background', AppColors.textSecondary,
          AppColors.background, 4.5);
    });

    test('sur la carte choisie du questionnaire', () {
      exige('textSecondary / greenSurface', AppColors.textSecondary,
          AppColors.greenSurface, 4.5);
    });

    test('sur une puce vert pâle', () {
      exige('textSecondary / greenLight', AppColors.textSecondary,
          AppColors.greenLight, 4.5);
    });
  });

  group('Alerte', () {
    // Deux jetons, parce que deux fonds. `alert` est la couleur de la
    // maquette et ne doit pas bouger : elle peint le fond des boutons
    // pleins, où elle n'a aucun problème. C'est seulement posée sur le
    // saumon qu'elle échoue, et c'est `alertOnSurface` qui sert là.
    test('les puces du chat et du journal, en petit corps', () {
      exige('alertOnSurface / alertSurface', AppColors.alertOnSurface,
          AppColors.alertSurface, 4.5);
    });

    test('le titre de l\'écran de sécurité, en 30 px gras', () {
      // Du texte large : le seuil est 3.0, et la couleur de la maquette
      // le tient. L'assombrir ici n'apporterait rien.
      exige('alert / alertSurface (grand)', AppColors.alert,
          AppColors.alertSurface, 3.0);
    });

    test('sur une carte blanche', () {
      exige('alert / surface', AppColors.alert, AppColors.surface, 4.5);
    });

    test('sur le fond menthe', () {
      exige('alert / background', AppColors.alert, AppColors.background, 4.5);
    });

    test('le libellé blanc d\'un bouton plein reste lisible', () {
      exige('blanc / alert', AppColors.surface, AppColors.alert, 4.5);
    });
  });

  group('Éléments graphiques porteurs d\'information', () {
    test('l\'anneau d\'un point hors zone, sur la courbe', () {
      // Le rayon et l'épaisseur du trait le distinguent déjà du point vert,
      // mais la couleur ne doit pas être le maillon faible.
      exige('alertSoft / surface', AppColors.alertSoft, AppColors.surface, 3.0);
    });

    test('le point vert d\'une mesure dans la zone', () {
      exige('green / surface', AppColors.green, AppColors.surface, 3.0);
    });
  });

  group('Couleurs d\'accent de la palette', () {
    test('le vert Sokkar sur ses trois fonds', () {
      exige('green / surface', AppColors.green, AppColors.surface, 4.5);
      exige('green / background', AppColors.green, AppColors.background, 4.5);
      exige('green / greenLight', AppColors.green, AppColors.greenLight, 4.5);
    });

    test('le bleu d\'information sur son fond', () {
      exige('info / infoSurface', AppColors.info, AppColors.infoSurface, 4.5);
      exige('info / surface', AppColors.info, AppColors.surface, 4.5);
    });

    test('le vert clair sur le bleu nuit', () {
      exige('greenOnNavy / navy', AppColors.greenOnNavy, AppColors.navy, 4.5);
    });

    test('le texte blanc des boutons et des bulles bleu nuit', () {
      exige('blanc / navy', AppColors.surface, AppColors.navy, 4.5);
      exige('blanc / navySoft', AppColors.surface, AppColors.navySoft, 4.5);
      exige('blanc / green', AppColors.surface, AppColors.green, 4.5);
    });

    test('le titre et le texte principal', () {
      exige('navy / surface', AppColors.textPrimary, AppColors.surface, 4.5);
      exige('navy / background', AppColors.textPrimary, AppColors.background,
          4.5);
    });
  });

  group('Couleurs posées hors de la palette', () {
    // Elles vivent dans les écrans. Le test les répète volontairement : tant
    // qu'elles ne sont pas remontées dans `AppColors`, c'est le seul endroit
    // qui les surveille.
    test('la pastille d\'un aliment exclu, sur le profil', () {
      exige('#9F4234 / mealSurface', const Color(0xFF9F4234),
          AppColors.mealSurface, 4.5);
    });

    test('l\'icône du résumé des repas, sur l\'accueil', () {
      exige('#C55B48 / mealSurface', const Color(0xFFC55B48),
          AppColors.mealSurface, 3.0);
    });

    test('le texte brun de l\'écran de sécurité', () {
      exige('#875E56 / alertSurface', const Color(0xFF875E56),
          AppColors.alertSurface, 4.5);
    });

    test('le crayon qui signale une ligne modifiable', () {
      // Une icône seule à porter l'information « ceci se modifie » : 3.0.
      exige('#8B95A1 / surface', const Color(0xFF8B95A1), AppColors.surface,
          3.0);
    });
  });

  group('Le thème lui-même', () {
    test('la couleur d\'erreur de Material reste lisible sur blanc', () {
      exige('colorScheme.error / surface', AppTheme.light.colorScheme.error,
          AppColors.surface, 4.5);
    });
  });
}
