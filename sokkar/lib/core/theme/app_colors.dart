import 'package:flutter/material.dart';

/// Palette de Sokkar.
///
/// Les valeurs sont relevées au pixel dans les maquettes du dossier `Pages`,
/// pas choisies à l'œil : si une maquette change, il faut les réechantillonner.
///
/// Une exception, et une seule : quand la couleur relevée ne tient pas le
/// contraste WCAG AA sur les fonds où elle sert réellement, elle est
/// assombrie du strict minimum pour passer le seuil. La maquette est une
/// intention, pas une excuse pour un texte illisible — et un patient qui
/// consulte sa glycémie en plein soleil est précisément le cas limite.
/// `test/contrast_test.dart` vérifie chaque paire et tombera si quelqu'un
/// remet la valeur d'origine.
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

  /// Alerte de sécurité (écran 07). Valeur de la maquette, inchangée.
  ///
  /// Elle tient le contraste partout où elle sert ici : fond des boutons
  /// pleins (le blanc dessus donne 5.21), texte et icônes sur du blanc ou
  /// sur le fond menthe. Sur le fond saumon, voir `alertOnSurface`.
  static const alert = Color(0xFFB8483C);

  /// La même alerte, mais posée sur `alertSurface`.
  ///
  /// `alert` n'y donne que 4.27, et c'est précisément le fond des puces du
  /// chat et du journal, en petit corps. Un jeton séparé plutôt qu'un
  /// `alert` assombri : sinon on paie l'écart sur les boutons, qui n'ont
  /// aucun problème de contraste et doivent rester ceux de la maquette.
  static const alertOnSurface = Color(0xFFB1453A);

  /// Corail des points hors zone de suivi dans la courbe (maquette 06a) :
  /// il signale sans crier, là où `alert` sert aux vraies alertes.
  ///
  /// Maquette : #F77F6E, soit 2.56 sur blanc. Un anneau qui porte une
  /// information doit tenir 3.0 ; le rayon et l'épaisseur du trait le
  /// distinguent déjà, mais la couleur ne pouvait pas rester seule en échec.
  static const alertSoft = Color(0xFFE37565);
  static const alertSurface = Color(0xFFFDE3DE);

  /// Pastille des repas dans le résumé du jour.
  static const mealSurface = Color(0xFFF6D3CE);

  /// Information neutre, et puces de suggestion du chat.
  static const info = Color(0xFF2B5F8A);
  static const infoSurface = Color(0xFFDCE8F7);

  static const textPrimary = navy;

  /// Texte secondaire — c'est `bodySmall`, donc du 14 px très répandu.
  ///
  /// Maquette : #6B7F94. Il échouait sur ses quatre fonds à la fois (3.55
  /// sur `greenLight`, 3.90 sur le fond menthe, 4.13 sur blanc). Assombri
  /// de 13 %, il passe partout sans changer de teinte.
  static const textSecondary = Color(0xFF5D6E81);

  /// Couleurs du Nutri-Score, adoucies comme dans la maquette 05.
  static const nutriscore = <String, Color>{
    'a': Color(0xFF58B890),
    'b': Color(0xFF96C93D),
    'c': Color(0xFFF2DB6E),
    'd': Color(0xFFF08A24),
    'e': Color(0xFFED7B6A),
  };
}
