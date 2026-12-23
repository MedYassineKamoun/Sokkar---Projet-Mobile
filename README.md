# Sokkar · Votre partenaire IA

Application mobile dont un agent IA accompagne les patients diabétiques
(type 1 et type 2) dans leurs repas, leur activité physique et leur suivi
quotidien. Les conseils sont personnalisés par le profil du patient, et les
alertes de sécurité sont décidées par l'application elle-même, jamais par le
modèle.

Projet Mobile · INDP2A · 2026-2027

Mohamed Yassine Kamoun · Chedi Ben Salem · Seifeddine Arfaoui ·
Rayhan Mokchaha · Ahmed Rayen Ben Hassine

---

## Essayer en deux minutes

Aucune clé, aucun compte à créer.

```bash
git clone https://github.com/MedYassineKamoun/Sokkar---Projet-Mobile.git
cd "Sokkar---Projet-Mobile/sokkar"
flutter pub get
flutter run -d chrome --web-port=8080
```

L'écran de connexion s'ouvre avec l'adresse déjà remplie.

| Adresse | Mot de passe |
|---|---|
| `demo@sokkar.tn` | `demo2026` |

Le compte s'installe au premier lancement avec trois semaines de journal :
66 mesures, 14 repas, 5 activités et 4 conversations. De quoi voir tous les
écrans remplis sans rien saisir.

Deux réserves sur le navigateur, expliquées dans
[le README de l'application](https://github.com/MedYassineKamoun/Sokkar---Projet-Mobile/blob/main/sokkar/README.md) : sans clé Gemini l'assistant
répond en local et le dit, et les rappels sont grisés — un navigateur ne sait
pas programmer de notification. L'APK Android, lui, les gère.

---

## Ce que fait l'application

| | Fonctionnalité | État |
|---|---|---|
| F1 | Compte et consentement au traitement des données de santé | fait |
| F2 | Profil patient en cinq écrans | fait |
| F3 | Chat avec l'agent IA | fait |
| F4 | Repas en texte libre, avec estimation des glucides | fait |
| F5 | Scan de produit : fiche nutritionnelle et avis | fait |
| F6 | Conseils sportifs | fait |
| F7 | Alertes de sécurité (hypo- et hyperglycémie) | fait |
| F8 | Journal de glycémie, avec graphique | fait |
| F9 | Journal d'activités | fait |
| F10 | Rappels | fait sur mobile |

---

## Installation et exécution

### Le frontend

Flutter 3.47.9 ou plus récent, puis les trois commandes ci-dessus. Pour
l'assistant complet, chacun crée **sa propre** clé Gemini sur
[Google AI Studio](https://aistudio.google.com/apikey) :

```bash
cp dart_define.example.json dart_define.json   # y coller sa clé
flutter run -d chrome --web-port=8080 --dart-define-from-file=dart_define.json
```

La clé n'est jamais écrite dans le dépôt : `dart_define.json` est ignoré par
Git.

Pour Android :

```bash
flutter build apk --release
```

**Android 10 minimum.** L'APK produit est durci : code obfusqué par R8,
sauvegardes système coupées, aucune permission superflue.

Pour installer un APK déjà construit, copiez-le sur le téléphone et
ouvrez-le ; Android demandera d'autoriser l'installation depuis cette
source. Par câble : `adb install -r sokkar.apk`.

Un APK construit avec `--dart-define-from-file=dart_define.json` **porte la
clé Gemini en clair**. Il fonctionne sans elle — l'assistant répond alors en
local — donc un APK destiné à être distribué se construit sans le drapeau.

### Le backend

**Sokkar n'a pas de serveur à installer, et c'est un choix d'architecture.**

Les données de santé restent sur l'appareil, dans une base SQLite. Un patient
sans réseau est le cas normal, pas l'exception : il doit pouvoir noter une
glycémie dans une salle d'attente. La logique métier tourne donc dans
l'application — `SafetyRules` décide des alertes sans aucun appel réseau,
`Repository` tient la persistance, `JournalTools` calcule les moyennes sur
jusqu'à 180 jours.

Firebase vient par-dessus, sans rien à déployer ni à démarrer :

| Service | Rôle |
|---|---|
| Authentication | miroir du compte local |
| Firestore | miroir du profil, un document par compte |
| AI Logic | appelle Gemini **sans clé dans l'application** |
| App Check | ce qu'AI Logic exige pour cela |

La configuration (`firebase_options.dart`, `google-services.json`) est dans
le dépôt : il n'y a rien à faire pour compiler. Une seule commande concerne
le « backend », et elle ne se lance qu'une fois par projet Firebase :

```bash
firebase deploy --only firestore:rules
```

Elle applique [`sokkar/firestore.rules`](https://github.com/MedYassineKamoun/Sokkar---Projet-Mobile/blob/main/sokkar/firestore.rules), qui limite
chaque patient à son propre document. Elle **a été lancée** sur le projet du
groupe : une lecture de la collection des profils sans authentification
répond `403`.

Si vous repartez sur votre propre projet Firebase, relancez-la : tant
qu'elle ne l'a pas été, les profils ne sont pas protégés.

### La communication entre les deux

Les écrans ne parlent jamais au réseau ni à la base. Ils lisent `AppState`,
qui est la source unique de vérité, et se reconstruisent à chaque changement.
`AppState` délègue : à `Repository` pour SQLite, à `SokkarAgent` pour l'IA, à
`CloudService` pour le miroir Firebase. Aucune écriture Firebase n'est
attendue par un écran — sans réseau, un `await` gèlerait l'affichage.

```
Écrans ──► AppState ──► Repository ──► SQLite (drift)
               │
               ├──► SafetyRules     règles codées, hors réseau
               ├──► FoodRepository  assets/aliments.json
               ├──► CloudService    miroir Firebase
               └──► SokkarAgent     Gemini, sinon repli local
```

---

## Technologies

| Couche | Choix |
|---|---|
| Application | Flutter (Dart), Material 3 |
| Base de données | SQLite via `drift` ; IndexedDB sur le web |
| Sauvegarde | Cloud Firestore (profil seulement) |
| Authentification | Firebase Authentication |
| IA | Gemini, par Firebase AI Logic ou par clé de développement |
| Base alimentaire | 1063 produits tunisiens extraits d'Open Food Facts |
| Outils | Android Studio, VS Code, Git, GitHub, MobSF |

La base alimentaire est **embarquée**, pas interrogée en ligne : le scan
fonctionne donc sans réseau. Le script d'extraction est dans
`sokkar/tool/extraire_aliments.py`.

---

## Contenu du dépôt

| Dossier | Contenu |
|---|---|
| [`sokkar/`](https://github.com/MedYassineKamoun/Sokkar---Projet-Mobile/tree/main/sokkar/) | L'application Flutter, et [son README détaillé](https://github.com/MedYassineKamoun/Sokkar---Projet-Mobile/blob/main/sokkar/README.md) |
| [`maquettes/`](https://github.com/MedYassineKamoun/Sokkar---Projet-Mobile/tree/main/maquettes/) | Les 17 écrans dessinés avant le développement |

Le cahier des charges, les présentations et l'étude de marché sont déposés
sur l'espace du cours : ils alourdissaient le dépôt sans servir à qui vient
lire ou construire l'application.

---

## Tests

```bash
cd sokkar && flutter test
```

173 tests : seuils d'alerte aux bornes exactes, conversions d'unités,
persistance SQLite, tour complet d'appel d'outil chez l'agent, budget de
temps du modèle sur une connexion lente, miroir Firebase qui ne bloque jamais
l'écran, et contraste des couleurs.

Plusieurs existent parce qu'un défaut est passé : un repas jamais mangé
inscrit au journal, deux messages de la même seconde affichés à l'envers, un
libellé rendu dans la mauvaise police. Ils ne sont pas décoratifs.
