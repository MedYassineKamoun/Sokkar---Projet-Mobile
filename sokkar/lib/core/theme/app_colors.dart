import 'package:flutter/material.dart';

/// Palette de Sokkar.
///
/// Les valeurs sont relevées au pixel dans les maquettes du dossier `Pages`,
/// pas choisies à l'œil : si une maquette change, il faut les réechantillonner.
abstract final class AppColors {
  /// Bleu nuit : fonds d'en-tête, cartes pleines, titres.
  static const navy = Color(0xFF0F2A57);

  /// Variante plus claire, utilisée pour les bulles du patient.
  static const navySoft = Color(0xFF223B64);

  /// Vert Sokkar : action principale.
  static const green = Color(0xFF17706C);

  /// Vert clair : consentement, puces de profil, onglets.
  static const greenLight = Color(0xFFDDF3EA);

  /// Même famille, un cran plus pâle.
  static const greenSurface = Color(0xFFEAF6F1);

  /// Vert du texte secondaire sur fond sombre.
  static const greenOnNavy = Color(0xFF7FD2B4);

  /// Barres des jours passés dans le graphique d'activité (maquette 06c).
  static const greenBar = Color(0xFF5FC4A9);

  /// Barre d'un jour sans activité : présente, mais presque effacée.
  static const greenBarEmpty = Color(0xFFC7EAE1);

  /// Fonds.
  static const background = Color(0xFFF4FAF7);
  static const surface = Color(0xFFFFFFFF);

  /// Bordure des champs de saisie.
  static const border = Color(0xFFE4E9EE);

  /// Bordure discrète des conteneurs blancs posés sur le fond menthe : elle
  /// tire légèrement sur le vert, là où `border` est franchement grise.
  static const borderSurface = Color(0xFFD5E0DA);

  /// Alerte de sécurité (écran 07).
  static const alert = Color(0xFFB8483C);

  /// Corail des points hors zone de suivi dans la courbe (maquette 06a) :
  /// il signale sans crier, là où `alert` sert aux vraies alertes.
  static const alertSoft = Color(0xFFF77F6E);
  static const alertSurface = Color(0xFFFDE3DE);

  /// Pastille des repas dans le résumé du jour.
  static const mealSurface = Color(0xFFF6D3CE);

  /// Information neutre, et puces de suggestion du chat.
  static const info = Color(0xFF2B5F8A);
  static const infoSurface = Color(0xFFDCE8F7);

  static const textPrimary = navy;
  static const textSecondary = Color(0xFF6B7F94);

  /// Couleurs du Nutri-Score, adoucies comme dans la maquette 05.
  static const nutriscore = <String, Color>{
    'a': Color(0xFF58B890),
    'b': Color(0xFF96C93D),
    'c': Color(0xFFF2DB6E),
    'd': Color(0xFFF08A24),
    'e': Color(0xFFED7B6A),
  };
}
