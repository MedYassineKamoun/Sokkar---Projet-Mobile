# Sokkar

Assistant IA pour les patients diabétiques (type 1 et type 2).
Projet Mobile · INDP2A · 2026-2027.

Les décisions de conception viennent du [cahier des charges](../Documents%20et%20Livrables/Cahier%20des%20charges%20Sokkar.pdf) ; les écrans suivent les maquettes du dossier `Pages`.

## Démarrer

```bash
flutter pub get
```

```bash
flutter run -d chrome
```

Testé avec Flutter 3.47.9 (Dart 3.13.7). Identifiant d'application :
`tn.indp2a.sokkar`.

Sans Android Studio, Chrome suffit pour développer. L'émulateur Android
demande le SDK Android (voir le [README du dépôt](../README.md)).

## Architecture locale

**L'application ne dépend d'aucun serveur.** Firebase n'est pas utilisé :
tout est stocké sur l'appareil et la base d'aliments est embarquée.

```
Écrans  ──►  AppState (ChangeNotifier)  ──►  LocalStore
                    │                        (shared_preferences, JSON)
                    ├──►  SafetyRules        règles codées, hors réseau
                    ├──►  FoodRepository     assets/aliments.json
                    └──►  SokkarAgent        Gemini, sinon repli local
```

`AppState` est la source unique de vérité. Les écrans y accèdent avec
`AppScope.of(context)` et se reconstruisent à chaque changement.
`LocalStore` fonctionne sur Android, iOS, web et bureau : le même code tourne
sur Chrome et sur téléphone.

## Organisation

```
lib/
  core/
    theme/         palette et thème repris des maquettes
    constants/     textes imposés (rappel médical, mention d'estimation)
  data/
    app_state.dart       état de l'application, écoute par les écrans
    local_store.dart     persistance JSON sur l'appareil
    food_repository.dart base d'aliments embarquée
  models/          compte, profil, glycémie, repas, activité, message, produit
  services/
    glucose_units.dart   conversion g/L · mg/dL · mmol/L
    safety_rules.dart    règles d'alerte codées en dur
    agent_service.dart   contrat de l'agent + repli local
    gemini_agent.dart    appel à l'API Gemini
  features/        un dossier par écran (01 à 08)
  widgets/
    main_shell.dart  navigation à 4 onglets + scan au centre
assets/
  aliments.json    produits extraits d'Open Food Facts
tool/
  extraire_aliments.py  régénère assets/aliments.json
test/              34 tests
```

## Trois règles à ne pas casser

**1. Les alertes passent avant l'IA.** `SafetyRules` est du Dart pur, sans
dépendance au modèle ni au réseau. `AppState.sendMessage` appelle
`SafetyRules.check` d'abord ; si le résultat a `skipsAi == true`, l'alerte
s'affiche et aucune requête n'est envoyée. C'est ce qui rend l'alerte fiable
même si le modèle se trompe ou n'est pas joignable.

**2. L'identité du patient ne sort jamais.** `PatientProfile.toAiContext()`
construit le contexte envoyé au modèle : le nom et l'e-mail n'y figurent pas
et ne doivent jamais y être ajoutés. Un test le vérifie.

**3. Les valeurs nutritionnelles ne s'inventent pas.** Tout ce qui est dans
`assets/aliments.json` vient d'Open Food Facts. N'ajoutez jamais un produit
avec des chiffres estimés de tête.

## Clé Gemini

La clé n'est **jamais** écrite dans un fichier du dépôt. Elle est injectée au
lancement :

```bash
flutter run -d chrome --dart-define=GEMINI_API_KEY=votre_cle
```

Si le nom du modèle change côté Google :

```bash
flutter run -d chrome --dart-define=GEMINI_API_KEY=votre_cle --dart-define=GEMINI_MODEL=gemini-2.5-flash
```

**Sans clé, l'application fonctionne quand même.** `SokkarAgent` bascule sur
`LocalAgent`, qui répond à partir du profil, des mesures et de la base
d'aliments, et affiche la raison du repli sous la réponse. Le développement
ne dépend donc pas d'une clé. Le repli prend aussi le relais si l'appel
échoue.

## Base d'aliments

`assets/aliments.json` contient des produits vendus en Tunisie, extraits
d'Open Food Facts, avec leurs codes-barres et leurs valeurs pour 100 g.

Source : Open Food Facts, sous licence **ODbL 1.0**. L'attribution doit
rester dans le fichier et visible dans l'application.

Pour régénérer la base (le script fusionne avec l'existant, on peut le
relancer sans rien perdre) :

```bash
python tool/extraire_aliments.py assets/aliments.json
```

Open Food Facts limite les recherches à environ 10 par minute ; le script
attend 15 secondes entre deux pages et réessaie en cas de coupure.

Limite à connaître : la base ne se met pas à jour toute seule, et un produit
absent doit être saisi à la main.

## Compte local

Le mot de passe n'est pas stocké en clair : `Account` garde une empreinte
SHA-256 avec un sel aléatoire par compte. Ce n'est pas une authentification
sérieuse — quelqu'un qui a accès à l'appareil contourne tout cela. C'est
suffisant pour le MVP, pas pour un usage réel.

## Écarts assumés par rapport au cahier des charges

| Prévu | Fait | Pourquoi |
|---|---|---|
| Firebase Authentication | compte local avec empreinte | pas de serveur |
| Firestore | `shared_preferences` + JSON | pas de serveur |
| Cloud Function devant Gemini | appel direct depuis l'application | pas de serveur |
| Clé API côté serveur (section 11) | clé injectée au lancement | **la clé finit dans le binaire** |
| Open Food Facts en direct | base extraite et embarquée | fonctionne hors ligne |

Le quatrième écart est le seul qui pose un vrai problème : ne publiez pas un
APK contenant une clé que vous tenez à garder. La Cloud Function reste la
bonne réponse si le projet va plus loin.

## Tests

```bash
flutter test
```

34 tests : seuils d'alerte aux bornes exactes, conversions d'unités, compte
local, repérage des symptômes, sérialisation du journal.

Les seuils de `safety_rules.dart` viennent des recommandations de l'ADA et
**n'ont pas encore été relus par un professionnel de santé** (point ouvert du
cahier des charges, section 13).

## État des exigences

| | Exigence | État |
|---|---|---|
| F1 | Compte et consentement | compte local, inscription et connexion |
| F2 | Profil en 5 écrans | fait, modifiable depuis l'onglet Profil |
| F3 | Chat avec l'agent | fait, Gemini ou repli local |
| F4 | Repas en texte libre et estimation | fait, correction possible |
| F5 | Fiche produit et avis | recherche par nom ou code-barres ; **caméra non branchée** |
| F6 | Conseils sportifs | fait, dans le chat et à la saisie d'activité |
| F7 | Alertes de sécurité | fait, déclenchées aussi à la saisie d'une mesure |
| F8 | Journal de glycémie | fait, avec graphique et conversion d'unités |
| F9 | Journal d'activités | fait |
| F10 | Rappels | interrupteur seulement, pas de notification |

## Reste à faire

- Scan du code-barres par la caméra (`mobile_scanner`)
- Notifications pour les rappels (F10)
- Compléter `assets/aliments.json` : l'extraction s'est arrêtée à 666 produits
  sur environ 4 000 (Open Food Facts a limité le débit)
- Fidélité au pixel des maquettes du dossier `Pages`
