/// Textes récurrents imposés par le cahier des charges.
///
/// Le rappel médical doit rester visible (exigence non fonctionnelle
/// « honnetete des réponses »), et l'estimation d'un repas doit toujours
/// être présentée comme approximative (F4).
abstract final class AppStrings {
  static const appName = 'Sokkar';
  static const tagline = 'Votre partenaire IA';

  static const medicalDisclaimer =
      'Sokkar conseille, il ne remplace pas votre médecin.';

  /// Même rappel, sans point final : il accompagne une icône de bouclier
  /// en bas des écrans de compte.
  static const medicalDisclaimerShort =
      'Sokkar conseille, il ne remplace pas votre médecin';

  static const mealEstimateNotice =
      'Estimation approximative : vous pouvez la corriger.';

  static const consentLabel =
      'J\'accepte le traitement de mes données de santé.';

  /// Le détail du consentement. Il dit où vont les données, parce qu'elles
  /// ne restent plus sur l'appareil : depuis le miroir Firebase, le profil
  /// de santé et l'e-mail sont aussi sauvegardés chez Google. Le nom, lui,
  /// ne quitte jamais l'appareil — ni vers l'IA, ni vers le cloud.
  static const consentDetail =
      'Mon profil de santé et mon e-mail sont sauvegardés chez Firebase. '
      'Mon nom n\'est envoyé ni à l\'IA, ni au cloud.';
}
