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

  static const mealEstimateNotice =
      'Estimation approximative : vous pouvez la corriger.';

  static const consentLabel =
      'J\'accepte le traitement de mes données de santé.';

  static const consentDetail =
      'Mon nom et mon e-mail ne sont jamais envoyés à l\'IA.';
}
