# Sokkar

Assistant IA pour les patients diabétiques (type 1 et type 2).
Projet Mobile · INDP2A · 2026-2027.

Les décisions de conception viennent du [cahier des charges](../Documents%20et%20Livrables/Cahier%20des%20charges%20Sokkar.pdf) ; les écrans suivent les maquettes du dossier `Pages`.

## Démarrer

Le projet est complet : code Dart, `android/`, `ios/` et `web/`.
Identifiant d'application : `tn.indp2a.sokkar`.

```bash
flutter pub get
```

```bash
flutter run
```

Testé avec Flutter 3.47.9 (Dart 3.13.7).

Sans Android Studio, `flutter run -d chrome` suffit pour voir l'application
tourner. L'émulateur Android demande l'étape 2 de l'installation
(voir le [README du dépôt](../README.md)).

## Organisation

```
lib/
  core/
    theme/         palette et thème repris des maquettes
    constants/     textes imposés (rappel médical, mention d'estimation)
  models/          profil patient, glycémie, repas, activité, message
  services/
    glucose_units.dart   conversion g/L · mg/dL · mmol/L
    safety_rules.dart    règles d'alerte codées en dur
    demo_data.dart       données de démonstration, à retirer à l'objectif 2
  features/
    auth/          01 · inscription et consentement
    onboarding/    02 · profil en 5 étapes
    home/          03 · accueil
    chat/          04 · chat avec l'agent
    scan/          05 · scan d'un produit
    journal/       06 · journal en 3 onglets
    profile/       08 · mon profil
    safety/        07 · alerte de sécurité
  widgets/
    main_shell.dart  navigation à 4 onglets + scan au centre
test/              tests des conversions et des règles d'alerte
```

## Deux règles à ne pas casser

**1. Les alertes passent avant l'IA.** `SafetyRules` est du Dart pur, sans
dépendance au modèle. Toute question part d'abord dans `SafetyRules.check` ;
si le résultat a `skipsAi == true`, l'alerte s'affiche et Gemini n'est jamais
appelé. C'est ce qui rend l'alerte fiable même si le modèle se trompe ou n'est
pas joignable.

**2. L'identité du patient ne sort jamais.** `PatientProfile.toAiContext()`
construit le contexte envoyé au modèle : le nom et l'e-mail n'y figurent pas et
ne doivent jamais y être ajoutés.

Les seuils de `safety_rules.dart` viennent des recommandations de l'ADA et
**n'ont pas encore été relus par un professionnel de santé** (point ouvert du
cahier des charges, section 13).

## Tests

```bash
flutter test
```

## Ce qui reste à brancher (objectif 2)

| Quoi | Où |
|---|---|
| Firebase Auth + Firestore | `main.dart`, `signup_screen.dart`, `profile_wizard_screen.dart` |
| Cloud Function + Gemini | `chat_screen.dart` |
| Open Food Facts + lecteur de code-barres | `scan_screen.dart` |
| Graphique de glycémie (`fl_chart`) | `journal_screen.dart` |
| Rappels (F10, optionnel) | `profile_screen.dart` |

Les dépendances correspondantes sont déjà listées, commentées, dans
`pubspec.yaml`.

Ne jamais versionner `firebase_options.dart`, `google-services.json` ni la clé
API Gemini : elle reste côté serveur, dans la Cloud Function.
