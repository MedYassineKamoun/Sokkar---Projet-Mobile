# Sokkar

Assistant IA pour les patients diabétiques (type 1 et type 2).
Projet Mobile · INDP2A · 2026-2027.

Les décisions de conception viennent du [cahier des charges](../Documents%20et%20Livrables/Cahier%20des%20charges%20Sokkar.pdf) ; les écrans suivent les maquettes du dossier `Pages`.

## Installer et tester

Trois chemins selon ce que vous voulez faire. Le premier suffit pour voir
l'application fonctionner.

### 1. Juste tester l'application

Rien à configurer, aucune clé, aucun compte à créer. Il faut seulement
[Flutter](https://docs.flutter.dev/get-started/install) et Chrome.

```bash
git clone https://github.com/MedYassineKamoun/Sokkar---Projet-Mobile.git
cd "Sokkar---Projet-Mobile/sokkar"
flutter pub get
flutter run -d chrome --web-port=8080
```

Chrome s'ouvre sur l'écran de connexion, avec l'adresse du compte de
démonstration **déjà remplie**. Il ne reste que le mot de passe :

| Adresse | Mot de passe |
| --- | --- |
| `demo@sokkar.tn` | `demo2026` |

Ce compte existe dès la première ouverture : un patient fictif de 54 ans,
diabétique de type 2, avec trois semaines de journal — 66 mesures de
glycémie, 14 repas, 5 activités et 4 conversations avec l'assistant. Les
dates sont calculées au chargement, donc le graphique des sept jours est
toujours garni.

Ce qu'il y a à voir : l'**Accueil** et sa courbe, le **Journal** et ses
trois vues, le **Chat** — dont la conversation « Je me sens mal », qui
déclenche l'alerte de sécurité en rouge — le **Scan** d'un code-barres, et
le **Profil**.

Deux points à connaître avant de juger :

- **l'assistant répond sans clé Gemini**, mais avec l'agent local, et
  chaque réponse le dit sous le message. C'est aussi ce qui se passe tant
  que votre navigateur n'a pas son jeton App Check de débogage (voir la
  section « Firebase »). Les idées de repas tiennent
  compte du profil et des aliments exclus ; elles sont simplement moins
  fines. Pour l'IA complète, voir le chemin 2 ;
- **les rappels sont grisés.** Un navigateur ne sait pas programmer une
  notification à heure fixe. Cette fonction n'existe que dans l'APK
  Android, et l'application l'explique plutôt que de faire semblant.

Le `--web-port=8080` n'est pas décoratif : les données vivent dans le
navigateur, qui les range **par numéro de port**. Sans cette option
Flutter en tire un au hasard, et le compte semble disparaître d'un
lancement à l'autre.

### 2. Reprendre le développement, avec l'IA complète

Après le chemin 1, pour que le chat passe par Gemini plutôt que par
l'agent local :

```bash
cp dart_define.example.json dart_define.json
```

Créez **votre propre clé** sur [Google AI
Studio](https://aistudio.google.com/apikey) — c'est gratuit et immédiat —
et collez-la dans `dart_define.json`, puis :

```bash
flutter run -d chrome --web-port=8080 --dart-define-from-file=dart_define.json
```

Chacun sa clé : `dart_define.json` n'est pas dans le dépôt, et ne doit
jamais y entrer. Une clé partagée, c'est un quota partagé, et la fuite de
l'un engage le compte de l'autre.

Pour vérifier avant de proposer une modification :

```bash
flutter analyze
```

```bash
flutter test
```

### 3. Construire l'APK Android

Demande le SDK Android (via Android Studio), puis :

```bash
flutter build apk --release
```

L'APK sort dans `build/app/outputs/flutter-apk/app-release.apk`.

C'est la seule version où **les rappels fonctionnent**. Trois choses à
savoir :

- il faut **Android 10 ou plus récent**. En dessous, l'installation
  échoue sans explication claire : c'est le `minSdk = 29` choisi pour la
  sécurité, pas une panne ;
- sans `--dart-define-from-file`, l'APK n'emporte pas de clé : le chat
  essaie Firebase AI Logic, que l'App Check de production (Play
  Integrity, pas encore branché) refuse, puis répond avec l'agent local.
  Avec l'option, **la clé est en clair dans l'APK** : un tel fichier ne se
  partage pas ;
- `--no-tree-shake-icons` traînait dans nos commandes sans raison. Vérifié
  en construisant sans : l'APK passe de 81,7 à 79,7 Mo, parce que Flutter
  réduit alors `lucide.ttf` de 916 Ko à 17 Ko. Le drapeau n'est utile que
  si des icônes sont composées à l'exécution, ce que l'application ne fait
  pas — les siennes viennent toutes de constantes.

À tester en priorité sur un vrai téléphone, ce qu'aucun de nous n'a
encore fait : **les rappels après un redémarrage**. R8 renomme le code, et
le greffon de notifications lit ses rappels par réflexion. Les règles de
`proguard-rules.pro` sont faites pour l'empêcher et le `mapping.txt`
confirme que les 52 classes du greffon gardent leur nom — mais personne
n'a encore redémarré un téléphone pour le constater.

### Versions

Testé avec Flutter 3.47.9 (Dart 3.13.7). Identifiant d'application :
`tn.indp2a.sokkar`. Sans Android Studio, Chrome suffit pour tout le
développement sauf l'APK.

## Architecture locale

**L'application fonctionne sans serveur.** Tout est stocké sur l'appareil
(SQLite), la base d'aliments est embarquée, et Firebase n'ajoute que trois
choses en arrière-plan : un miroir du compte (Authentication), un miroir du
profil (Firestore) et l'accès à Gemini sans clé dans l'application (AI
Logic). Hors connexion, rien ne s'arrête.

```
Écrans  ──►  AppState (ChangeNotifier)  ──►  Repository  ──►  SQLite (drift)
                    │
                    ├──►  SafetyRules        règles codées, hors réseau
                    ├──►  FoodRepository     assets/aliments.json
                    ├──►  CloudService       miroir Firebase, erreurs avalées
                    └──►  SokkarAgent        Gemini, sinon repli local
                                │
                                └──►  JournalTools   lecture seule du journal
```

`AppState` est la source unique de vérité. Les écrans y accèdent avec
`AppScope.of(context)` et se reconstruisent à chaque changement. Ils ne
voient jamais une ligne de base : `Repository` est le seul traducteur entre
les lignes et les modèles.

Le même code tourne sur Chrome et sur téléphone — sur le web, SQLite passe
par IndexedDB (voir « Sur le web » plus bas). `shared_preferences` ne garde
plus que les préférences d'affichage.

## Organisation

```
lib/
  firebase_options.dart   généré par FlutterFire CLI (identifiants, pas de secret)
  core/
    theme/         palette, ombres et thème repris des maquettes
    constants/     textes imposés (rappel médical, mention d'estimation)
  data/
    app_state.dart        état de l'application, écoute par les écrans
    database.dart         schéma des 7 tables (drift)
    repository.dart       seul traducteur entre lignes et modèles
    db_executor*.dart     ouverture de la base, native ou web
    migration.dart        reprise unique des anciennes données JSON
    journal_tools.dart    exécution des outils de l'agent, lecture seule
    local_store.dart      préférences d'affichage seulement
    food_repository.dart  base d'aliments embarquée
  models/          compte, profil, glycémie, repas, activité, message, produit
  services/
    glucose_units.dart   conversion g/L · mg/dL · mmol/L
    safety_rules.dart    règles d'alerte codées en dur
    agent_service.dart   contrat de l'agent + repli local
    agent_prompt.dart    consigne système — du texte, pas du code
    agent_tools.dart     déclaration des outils et leurs bornes
    gemini_agent.dart    appel à l'API Gemini (clé de développement)
    firebase_agent.dart  appel à Gemini par Firebase AI Logic, sans clé
    cloud_service.dart   miroir Firebase du compte et du profil
    reminders.dart       rappels quotidiens (F10)
  features/        un dossier par écran (01 à 08)
    scan/barcode_camera.dart  lecture du code-barres (F5)
  widgets/
    main_shell.dart       navigation à 4 onglets + scan au centre
    segmented_picker.dart sélecteur à segments des maquettes
    app_card.dart         carte blanche à ombre
assets/
  aliments.json    produits extraits d'Open Food Facts
  fonts/           Poppins, 5 graisses, licence SIL OFL
web/
  sqlite3.wasm     indispensable à la version web
tool/
  extraire_aliments.py  régénère assets/aliments.json
test/              173 tests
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

## Firebase

Projet `sokkar-dae90`, plan gratuit Spark. `firebase_options.dart` et
`android/app/google-services.json` sont dans le dépôt : pour compiler, il
n'y a rien à configurer.

**Ce qui est branché**

| Service | Rôle | Où |
|---|---|---|
| Authentication (e-mail, mot de passe) | miroir du compte local, créé à l'inscription ou à la première connexion | `CloudService.connecte` |
| Firestore | miroir à sens unique du profil, dans `users/{uid}` ; effacé par « Effacer mes données » | `CloudService.saveProfile`, `erase` |
| AI Logic | Gemini sans clé dans l'application | `FirebaseAgent` |
| App Check | exigé par AI Logic depuis le 2 novembre 2026 | `main.dart` |

**Le compte local reste la référence.** `CloudService` avale toutes ses
erreurs et les écritures Firestore ne sont jamais attendues : sans réseau,
Firestore met les écritures en file, et un `await` y gèlerait l'écran. La
connexion depuis un autre appareil n'existe donc pas encore (voir « Reste à
faire »).

**Règles Firestore** : `firestore.rules`, à la racine du projet Flutter.
Chacun ne lit et n'écrit que `users/{uid}` ; tout le reste est refusé, pour
qu'une collection ajoutée plus tard ne soit pas ouverte par défaut.

```
match /users/{uid}/{document=**} {
  allow read, write: if request.auth != null && request.auth.uid == uid;
}
match /{document=**} {
  allow read, write: if false;
}
```

**Ce fichier ne protège rien tant qu'il n'est pas déployé** :

```
firebase deploy --only firestore:rules
```

Tant que la console est restée en mode test, le profil de santé de chaque
patient est lisible par quiconque a la clé — et la clé est dans le dépôt.
C'est la première chose à vérifier dans la console, avant toute saisie de
vraies données.

**Qui répond au chat**, dans cet ordre : `GeminiAgent` si une clé est
passée par `--dart-define` ; sinon `FirebaseAgent` si Firebase est
initialisé ; dans tous les cas `LocalAgent` si l'appel échoue. Les tests ne
initialisent pas Firebase et restent donc sur l'agent local.
`FirebaseAgent` est plus simple que `GeminiAgent` : il n'utilise pas les
outils `JournalTools`, il reçoit directement les mesures et repas récents.

### App Check : jeton de débogage, une fois par navigateur

Sans jeton enregistré, le chat affiche « Réponse locale : Firebase App Check
token is invalid ». En développement :

1. lancer l'application sur le port habituel :
   `flutter run -d chrome --web-port=8080` ;
2. ouvrir la console du navigateur (F12) et copier la ligne
   `AppCheck debug token: …` ;
3. console Firebase → *Security → App Check → Apps* → l'application web →
   ⋮ → *Manage debug tokens* → ajouter le jeton.

Le jeton est lié au navigateur et au port : chaque développeur fait cette
opération pour lui. **Ne jamais committer un jeton.** Le drapeau
`FIREBASE_APPCHECK_DEBUG_TOKEN` de `web/index.html` est conditionné à
`localhost` : sur une version web publiée, il ne s'active pas. Le retirer à
la main avant chaque build aurait fini par être oublié une fois. Sur
Android, le jeton apparaît dans la sortie de `flutter run`.

Seul le fournisseur de **débogage** est branché. Play Integrity (Android) et
reCAPTCHA Enterprise (web publié) ne le sont pas : un APK distribué ne peut
donc pas encore joindre Gemini par AI Logic.

## Clé Gemini

La clé n'est **jamais** écrite dans un fichier suivi par git.

Copiez le modèle une fois pour toutes, puis mettez votre clé dedans :

```bash
cp dart_define.example.json dart_define.json
```

`dart_define.json` est dans le `.gitignore`. Le modèle à côté,
`dart_define.example.json`, est suivi et reste vide : c'est lui qui dit aux
autres quoi remplir.

Ensuite, **F5 dans VS Code** suffit : la configuration « Sokkar sur Chrome »
lit ce fichier. En ligne de commande :

```bash
flutter run -d chrome --dart-define-from-file=dart_define.json
```

Le fichier accepte aussi `GEMINI_MODEL` et `GEMINI_JSON`.

### Le nom du modèle vieillit vite

Vérifié avec une vraie clé : **`gemini-2.5-flash` n'est plus servi aux clés
récentes**, l'API répond 404 en nommant un remplaçant.

Les modèles les plus demandés renvoient par ailleurs des 503 « forte
demande ». Le 23/12, `gemini-3.5-flash`, `-3.6`, `-3.7`, `-3.8` et
`flash-latest` étaient tous saturés en même temps, pendant des heures.
Le défaut est donc **`gemini-3.5-flash-lite`**, qui répondait en trois à
six secondes, appels d'outils compris. Les réponses sont un peu plus
courtes qu'avec un modèle complet ; un modèle saturé n'en donne aucune.

Pour voir ce que votre clé accepte, et basculer sur un modèle complet
quand la demande retombe :

```bash
curl -H "x-goog-api-key: VOTRE_CLE" \
  https://generativelanguage.googleapis.com/v1beta/models
```

Un détail qui coûte du temps si on l'ignore : **les modèles `-lite`
refusent `thinkingConfig`** et répondent 400 « Request contains an invalid
argument » dès que le champ est présent. L'application l'omet pour eux ;
c'est `_refuseThinkingConfig`, dans `gemini_agent.dart`.

Pour vérifier qu'une clé fonctionne, sans lancer l'application :

```bash
flutter test tool/essai_agent_test.dart --dart-define-from-file=dart_define.json
```

Ces épisodes peuvent être francs : le 20/12/2026, toute la famille `flash`
était injoignable pendant près d'une heure — 503, puis des requêtes qui ne
revenaient plus du tout, y compris pour une question de cinq mots. Rien à
corriger dans l'application ce jour-là, et c'est précisément pour cela que
le repli compte.

Donc, dans `SokkarAgent` et `GeminiAgent` :

- un appel qui dépasse **60 secondes** est abandonné, et **n'est pas
  relancé** : relancer une attente, c'est la doubler ;
- l'**échange entier** dispose de **2 minutes**, tours d'outils compris.
  Le délai ci-dessus borne un appel, pas la question : sans budget commun,
  quatre appels lents d'affilée faisaient attendre quatre minutes. Le
  budget est pris au début de la question et chaque appel n'obtient que ce
  qu'il en reste ;
- **toute** erreur bascule sur le repli local, pas seulement une
  `AgentUnavailable`. Une coupure réseau ou un défaut imprévu remontait
  jusqu'à l'écran de chat, qui restait sur son rond tournant sans jamais
  répondre ni expliquer ;
- la réponse locale porte toujours la raison, en petits caractères sous le
  message. Le patient doit savoir qui lui parle.

### Pourquoi 60 secondes et non 30

Le délai était de 30 secondes. Sur une connexion mobile lente il était
atteint **alors que le modèle allait répondre** : le patient recevait la
réponse de secours sans savoir que sa connexion, et non Sokkar, en était
la cause. Mieux vaut attendre que répondre à côté.

Deux minutes est long pour un écran qui tourne, mais c'est une borne, pas
une attente ordinaire. Pour que l'attente reste supportable, le rond
tournant du chat se double d'une phrase : « Sokkar réfléchit… » au bout de
8 secondes, puis « La connexion est lente, je patiente… » au bout de 25.
Sans elle, un patient renvoie sa question et ajoute une attente à la
première.

Ces bornes se vérifient : `test/delai_agent_test.dart` simule le temps avec
`fake_async`, et l'échéance est lue sur `clock.now()` plutôt que sur
`DateTime.now()`, qui n'avance pas dans un test. Les quatre tests durent
quelques millisecondes.

Pour voir ce que votre clé accepte :

```bash
curl -s -H "x-goog-api-key: $VOTRE_CLE" "https://generativelanguage.googleapis.com/v1beta/models" | grep '"name"'
```

Une clé peut toujours être passée directement, par exemple pour un essai
ponctuel — elle sera visible dans l'historique du terminal :

```bash
flutter run -d chrome --dart-define=GEMINI_API_KEY=votre_cle
```

**Sans clé, l'application fonctionne quand même.** `SokkarAgent` bascule sur
`LocalAgent`, qui répond à partir du profil, des mesures et de la base
d'aliments, et affiche la raison du repli sous la réponse. Le développement
ne dépend donc pas d'une clé. Le repli prend aussi le relais si l'appel
échoue, si le modèle refuse de répondre, ou si la réponse est vide.

### Ce que le modèle reçoit

Trois choses, et rien d'autre :

1. La **consigne système**, dans `lib/services/agent_prompt.dart`. Elle n'y
   est pas par hasard : les consignes données à un modèle sont de la
   spécification, pas de l'implémentation. Elles doivent pouvoir être
   relues par quelqu'un qui ne lit pas le Dart — et **discutées avec un
   soignant**.
2. Le **profil clinique** : type, âge, poids, taille, traitement, mode
   d'administration de l'insuline, aliments exclus, unité d'affichage. Ni
   nom ni e-mail : `PatientProfile.toAiContext()` ne les expose pas, et un
   test le vérifie.
3. Les **mesures, repas et activités récents**, plus les dix derniers
   messages.

### Ce que le modèle rend

Une réponse **structurée** (`responseSchema`), pas un paragraphe : le texte
montré au patient d'un côté, l'estimation de glucides et le repas décrit de
l'autre. C'est ce qui permet d'inscrire au journal un repas raconté dans le
chat (F4). Si le modèle rend du texte libre malgré tout, ce texte est
affiché tel quel : on perd l'inscription au journal, pas la réponse.

Si le modèle choisi refuse le schéma :

```bash
flutter run -d chrome --dart-define=GEMINI_API_KEY=votre_cle --dart-define=GEMINI_JSON=false
```

### Les outils

L'agent consulte le journal lui-même, au lieu de recevoir d'office sept
jours de mesures à chaque message. Trois outils, déclarés dans
`lib/services/agent_tools.dart`, exécutés par `lib/data/journal_tools.dart` :

| Outil | Rend |
|---|---|
| `lire_glycemies(jours)` | les mesures, avec moyenne, minimum et maximum |
| `lire_repas(jours)` | les repas et leurs glucides estimés |
| `lire_activites(jours)` | les séances, durée, intensité, glycémie avant |

**Aucun outil n'écrit.** C'est le point important : les règles de sécurité
(F7) sont évaluées par du code avant l'appel au modèle, et un outil
d'écriture lui permettrait de contourner ce tri. Un test vérifie qu'aucun
nom d'outil ne contient de verbe d'écriture.

Trois garde-fous :

- Les valeurs sortent déjà converties dans l'unité du patient. Demander au
  modèle de convertir des mg/dL en g/L, c'est un calcul de plus à rater sur
  des chiffres qui comptent.
- Les listes sont plafonnées à 60 entrées, et le résultat dit qu'il est
  tronqué. Les statistiques, elles, portent sur tout.
- La boucle d'appel s'arrête après trois tours. Un modèle qui redemande
  sans conclure céderait sinon la place au repli local après avoir vidé le
  quota.

Seule la dernière mesure est encore poussée d'office : presque toute
question de sécurité en dépend, et un aller-retour d'outil pour ce seul
chiffre coûterait une seconde à chaque message.

### Ce que le modèle ne décide pas

Les règles de sécurité (F7) sont évaluées **avant** l'appel, par du code, et
une alerte court-circuite le modèle. La consigne le lui dit explicitement :
il ne refait pas ce tri et ne le contredit pas. Un modèle qui se trompe ne
doit pas pouvoir transformer une hypoglycémie en conseil rassurant.

## Essayer sur un téléphone

Pour un iPhone, il n'y a pas d'autre choix : Flutter ne construit pour iOS
que sur macOS. La version web s'ouvre dans Safari comme dans n'importe
quel navigateur de téléphone. Pour Android, l'APK du chemin 3 est
préférable — c'est la seule façon de voir les rappels fonctionner.

```bash
flutter build web --release --dart-define-from-file=dart_define.json
python tool/tester_sur_telephone.py
```

Le script affiche l'adresse à ouvrir — il la cherche au lieu de l'écrire en
dur, car elle change avec le réseau. Sur le téléphone, même Wi-Fi, puis
*Partager → Sur l'écran d'accueil* pour l'avoir en plein écran avec son
icône. Windows demandera d'autoriser Python sur les réseaux privés.

**La clé Gemini est en clair dans un build fait avec
`--dart-define-from-file`.** À ne servir que sur un réseau de confiance.
Sans l'option, l'application tourne sur son repli local.

## Caméra et rappels : ce qui dépend de la plateforme

Deux fonctions ne valent pas partout, et l'application le dit plutôt que de
faire semblant.

**La caméra (F5).** Le cadre de visée de l'écran de scan ouvre la caméra en
plein écran ; elle ne tourne que le temps du scan. Seuls les formats des
produits de supermarché sont lus (EAN-13, EAN-8, UPC-A, UPC-E) : restreindre
accélère la détection et évite qu'un QR code traînant dans le champ soit lu à
la place de l'étiquette.

Dans un navigateur, la caméra ne s'ouvre qu'en **contexte sécurisé** : HTTPS,
ou `localhost`. Sur `http://192.168.x.x` elle reste fermée quelle que soit
l'autorisation accordée — c'est une règle du navigateur, pas un défaut de
l'application. L'écran l'explique au lieu d'afficher une erreur muette, et le
code-barres reste tapable à la main.

**Les rappels (F10).** Trois notifications quotidiennes : glycémie à 8 h,
repas à 13 h 30, activité à 18 h 30. Elles invitent à noter, jamais à agir —
une notification est écrite des heures avant d'être lue et ne connaît pas la
glycémie du moment ; tout conseil supposerait un contexte qu'elle n'a pas.
Un test vérifie qu'aucun rappel ne contient de verbe de conseil.

`zonedSchedule` lève `UnsupportedError` sur le web : un navigateur ne sait pas
programmer une notification. L'interrupteur du profil est donc grisé, avec la
raison écrite à côté.

Le mode d'alarme Android est volontairement **inexact** : le mode exact
réclame une autorisation supplémentaire depuis Android 12, et un rappel qui
arrive à 8 h 05 remplit exactement le même rôle.

## Base de données

Tout est dans **SQLite**, sur l'appareil, via `drift`. Le schéma est dans
[`lib/data/database.dart`](lib/data/database.dart) ; `lib/data/repository.dart`
est le seul fichier qui traduit entre les lignes de la base et les modèles
de l'application. Les écrans ne voient jamais une ligne.

| Table | Rôle |
|---|---|
| `accounts` | identité : e-mail, empreinte du mot de passe, consentement |
| `profiles` | profil clinique, séparé parce qu'il change souvent |
| `glucose_readings`, `meals`, `activities` | le journal |
| `conversations` | titre, dates — **pas** les messages |
| `messages` | un message, rattaché à sa conversation |

### Pourquoi deux tables pour le chat

1. Afficher la liste des conversations ne doit charger **aucun** message.
2. Un message qui arrive ne doit pas réécrire la conversation entière.
3. `conversations.updated_at` trie la liste. Sans lui, il faudrait un
   `MAX(sent_at)` par conversation affichée.

Deux détails qui mordent :

- L'index est `(conversation_id, sent_at, id)`. Une question et sa réponse
  peuvent tomber sur la même seconde ; sans l'`id` en second critère, elles
  s'inversent à l'affichage.
- `PRAGMA foreign_keys = ON` à chaque ouverture. SQLite n'applique pas les
  clés étrangères par défaut : sans cela, `ON DELETE CASCADE` ne fait rien,
  et « effacer mes données » laisserait tout en place.

### Sur le web

SQLite tourne dans le fil principal, avec IndexedDB comme système de
fichiers (`lib/data/db_executor_web.dart`). Le mode recommandé par drift
passe par un *shared worker* et exige `SharedArrayBuffer`, donc des en-têtes
d'isolation d'origine côté serveur : trop fragile pour un banc d'essai.

**`web/sqlite3.wasm` (732 Ko) doit être livré avec la version web.** Sur
Android, rien de tout cela : SQLite est natif.

### Reprise des anciennes données

La version précédente écrivait sept blocs JSON dans `shared_preferences`.
`lib/data/migration.dart` les recopie une fois, puis pose un drapeau. Les
anciennes clés ne sont pas effacées : tant que la reprise n'a pas fait ses
preuves sur de vrais appareils, les jeter serait un pari sans filet.

`shared_preferences` ne garde plus que les préférences d'affichage — c'est
sa place.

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

### Le mur des 1000 résultats

La première extraction s'était arrêtée à 666 produits alors qu'Open Food
Facts en recense plus de 4000 vendus en Tunisie. Ce n'était pas le filtre
sur les glucides : **la pagination anonyme s'arrête à 1000 résultats**. À
partir de la page 11, l'API ne renvoie pas une erreur mais une page HTML,
« Page accessible to users with an Open Food Facts account » — que le
script lisait comme un échec réseau et réessayait indéfiniment.

Le script découpe donc la recherche en tranches qui tiennent chacune sous
la limite, par Nutri-Score, et recoupe par groupe NOVA une tranche encore
trop grande. Si vous changez la requête, vérifiez que chaque tranche
annonce un `count` inférieur à 1000, sinon la fin passera à la trappe
sans bruit.

Un second argument facultatif reprend à une tranche donnée, utile quand
une coupure réseau a interrompu une extraction à moitié faite :

```bash
python tool/extraire_aliments.py assets/aliments.json "sans Nutri-Score"
```

Les serveurs d'Open Food Facts répondent souvent `503` ; le script
réessaie, attend, et sauvegarde à chaque page, donc une extraction
interrompue ne perd rien.

### Après une nouvelle extraction, videz le cache du navigateur

`python -m http.server` n'envoie pas d'en-tête `Cache-Control` : le
navigateur garde l'ancien `aliments.json` et l'écran de scan continue
d'annoncer l'ancien nombre de produits, alors que le fichier servi est à
jour. Un rechargement forcé (Ctrl+Maj+R) suffit. Le symptôme est
trompeur : tout est bon côté fichier, seul l'affichage retarde.

Limite à connaître : la base ne se met pas à jour toute seule, et un produit
absent doit être saisi à la main.

## Identité du patient

L'inscription demande un prénom, un nom, une adresse et un mot de passe ;
le questionnaire demande le sexe en plus de l'âge. Le partage est
volontairement asymétrique, et deux tests le tiennent :

- le **sexe** part au modèle avec le reste du profil : il change les
  besoins énergétiques, donc une recommandation alimentaire ;
- le **prénom et le nom** ne quittent jamais l'appareil. Ils servent à
  saluer sur l'accueil et à intituler l'écran de profil, rien d'autre.
  C'est ce que la phrase de consentement promet depuis le début ;
- l'**e-mail et le mot de passe** partent à Firebase Authentication pour le
  miroir du compte, et le **profil de santé** (âge, poids, traitement…)
  est copié dans Firestore sous l'identifiant du compte. Ni le prénom ni
  le nom n'y figurent, et **la phrase de consentement le dit** : « Mon
  profil de santé et mon e-mail sont sauvegardés chez Firebase. Mon nom
  n'est envoyé ni à l'IA, ni au cloud. » Un consentement qui tairait le
  transfert ne vaudrait rien pour une application de santé.

Les trois colonnes sont arrivées avec la **version 2 du schéma**. Elles ont
une valeur par défaut et la migration les ajoute en place : un patient qui
met l'application à jour garde son compte et son journal, avec un nom vide
qu'il pourra remplir. Un compte sans nom est salué par la partie gauche de
son adresse.

## Compte local

Le mot de passe n'est pas stocké en clair : `Account` garde une empreinte
SHA-256 avec un sel aléatoire par compte. Ce n'est pas une authentification
sérieuse — quelqu'un qui a accès à l'appareil contourne tout cela. C'est
suffisant pour le MVP, pas pour un usage réel.

## Compte de démonstration

À la toute première ouverture, l'application s'installe avec un patient
déjà complet. On s'y connecte comme à n'importe quel compte :

| Adresse | Mot de passe |
| --- | --- |
| `demo@sokkar.tn` | `demo2026` |

Rien ne le distingue d'un compte ordinaire une fois ouvert : Karim Ben
Salah, 54 ans, trois semaines de mesures, des repas, des activités et
quatre conversations, dont une alerte d'hypoglycémie. Le questionnaire de profil est déjà répondu, donc la
connexion mène droit à l'accueil.

`AppState.installeLaDemonstration` le pose au démarrage et s'arrête net si
un compte existe déjà, quel qu'il soit : elle ne remplace jamais un patient
réel et ne se rejoue pas. Elle laisse la session **fermée**, pour que
l'application s'ouvre bien sur l'écran de connexion.

Ces identifiants ne protègent rien et n'ont pas à être cachés : ils ne
donnent accès qu'à des données inventées, sur la machine de celui qui les
tape. Créer son propre compte remplace celui-ci, comme n'importe quelle
inscription avec une autre adresse — c'est la règle « un appareil, un
patient ». Après un effacement complet, le compte de démonstration
réapparaît au démarrage suivant, puisque l'appareil est redevenu vierge.

Les chiffres ne sont pas écrits à la main. Les glucides d'un repas sont
calculés depuis la base d'aliments, comme le fait la feuille de saisie, et
les réponses du chat sortent de l'agent local et de `SafetyRules`. Un repas
dont les aliments manquent à la base reste sans estimation, ce que le
journal affiche très bien : mieux vaut pas de chiffre qu'un chiffre faux.

Le journal est daté par rapport à l'instant du chargement, donc l'historique
est toujours frais. Une réserve d'honnêteté : les entrées « du jour »
suivent l'heure réelle, si bien qu'une démonstration faite très tôt le matin
montrera peu de choses dans « Résumé du jour » — comme le journal d'un vrai
patient à la même heure.

## Durcissement de l'APK Android

Apporté par Chedi sur la branche GitHub, repris ici. Quatre mesures, et ce
qu'elles coûtent.

**Les sauvegardes sont coupées** (`android:allowBackup="false"`). Par
défaut, Android copie les données d'une application vers Google Drive et
les laisse extraire par `adb backup`. Pour Sokkar, ce sont les glycémies,
les repas et les conversations avec l'IA qui partaient ainsi. C'est la
mesure la plus importante des quatre. En contrepartie, un patient qui
change de téléphone repart de zéro ; tant qu'il n'y a pas d'export, c'est
le prix de la confidentialité. Depuis le miroir Firebase, seul le profil
est copié dans le cloud : le journal, les repas et les conversations
restent sur l'appareil.

**Un récepteur exporté en moins.** Un greffon d'AndroidX déclare
`ProfileInstallReceiver` comme joignable par n'importe quelle application
installée. Il ne sert qu'à optimiser le démarrage. Vérifié dans le `.dex`
de l'APK construit : il n'y est plus.

**Android 10 au minimum** (`minSdk = 29`). En dessous, Google ne publie
plus de correctifs de sécurité. Cela écarte les téléphones sous Android 8
et 9, qui restent nombreux en Tunisie : c'est un arbitrage, pas une
évidence.

**La signature de production** vient de `key.properties`, jamais commité,
que l'atelier GitHub reconstitue depuis ses secrets. Sans ce fichier, la
construction retombe sur la clé de débogage, pour que chacun puisse
construire un APK de test sans détenir la vraie clé.

### R8, et pourquoi `proguard-rules.pro` existe

`isMinifyEnabled = true` retire le code inutilisé et renomme le reste.
Activé seul, **il fait échouer la construction** :

```
ERROR: R8: Missing class com.google.android.play.core.splitcompat.SplitCompatApplication
```

Le moteur Flutter sait charger des morceaux d'application depuis le Play
Store ; nous n'utilisons pas cette fonction, donc la bibliothèque n'est
pas là, mais R8 voit les références et refuse. Deux `-dontwarn` suffisent.

Le piège suivant est plus sournois, parce qu'il ne se voit pas à la
construction : `flutter_local_notifications` sérialise ses rappels
programmés avec Gson, qui lit les champs **par réflexion**. R8 ne voit
aucun appel vers ces champs et les renomme ; la construction passe, et les
rappels ne se rechargent plus après un redémarrage du téléphone. Les
règles de conservation l'empêchent. Vérifié dans le `mapping.txt` de
l'APK : les 52 classes du greffon gardent leur nom.

### L'atelier GitHub

`.github/workflows/build.yml`, lancé à la main depuis l'onglet Actions.

Deux corrections par rapport à la version d'origine :

- elle construisait l'APK **deux fois**, avec `--obfuscate` puis sans, et
  publiait le second. L'APK téléchargé n'était donc pas obfusqué, ce qui
  annulait l'intérêt de l'opération. Une seule construction maintenant,
  et c'est celle-là qui est publiée ;
- l'analyse et les tests passent avant la construction. Un APK qui plante
  ne sert à rien, même signé.

La table de symboles (`--split-debug-info`) est publiée à part : sans
elle, une pile d'appels d'un APK obfusqué est illisible.

**L'APK produit ici n'a pas de clé Gemini.** C'est volontaire : la clé
finirait en clair dans le `libapp.so`, donc entre les mains de quiconque
télécharge l'artefact. Il tente Firebase AI Logic, mais sans App Check de
production la requête est refusée et le chat répond avec l'agent local.
Pour une démonstration avec l'IA, construire en local avec sa propre clé.

Trois secrets sont à créer dans `Settings > Secrets and variables >
Actions` : `KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_PASSWORD`. Sans
eux, l'atelier s'arrête avec un message qui le dit.

## Écarts assumés par rapport au cahier des charges

| Prévu | Fait | Pourquoi |
|---|---|---|
| Firebase Authentication | compte local avec empreinte, **reflété** dans Firebase | le local reste la référence hors connexion ; pas de connexion depuis un autre appareil |
| Firestore | SQLite local (`drift`) et **miroir du profil** | le journal n'est pas synchronisé ; marche hors connexion |
| Cloud Function devant Gemini | Firebase AI Logic, sans Cloud Function | AI Logic marche sur le plan gratuit |
| Clé API côté serveur (section 11) | aucune clé via AI Logic ; clé de développement seulement avec `GeminiAgent` | **App Check de production manquant** |
| Open Food Facts en direct | base extraite et embarquée | fonctionne hors ligne |

L'écart sur la clé est refermé par AI Logic, à une condition qui n'est pas
remplie : l'App Check de production. Tant que seul le fournisseur de débogage
existe, le chat par Firebase ne marche que sur les navigateurs dont le jeton
est enregistré. Ne publiez pas un APK contenant une clé que vous tenez à
garder.

### Ce que Firebase apporte, et ce qui manque

Vérifié sur la documentation officielle de Firebase :

- **Les Cloud Functions ne sont pas disponibles sur le plan gratuit Spark.**
  Elles imposent le plan Blaze, donc un moyen de paiement.
- **Firebase AI Logic** fonctionne sur Spark avec l'API Gemini Developer et
  appelle Gemini **sans clé dans l'application** : l'authentification passe
  par le projet Firebase et App Check — obligatoire depuis le 2 novembre
  2026.

C'est donc AI Logic, et non une Cloud Function, qui referme l'écart sur la
clé, et gratuitement. Elle est branchée : `FirebaseAgent` implémente
`AgentService` à côté de `GeminiAgent`, et le repli local est resté
intact. Il lui manque l'App Check de production.

Pour Firestore, le choix est de **ne pas remplacer SQLite** : les outils de
l'agent calculent des moyennes sur jusqu'à 180 jours, ce qui est du travail
de SQL, et un patient sans réseau est le cas normal. Un miroir Firestore à
sens unique par `uid` donne la sauvegarde et les règles par utilisateur
sans la résolution de conflits. Il ne couvre aujourd'hui que le profil ;
`Repository` est la couture prévue pour étendre au journal.

## Tests

```bash
flutter test
```

173 tests : seuils d'alerte aux bornes exactes, conversions d'unités, compte
local, repérage des symptômes, lectures et écritures du dépôt SQLite, tour
complet d'appel d'outil chez l'agent, budget de temps du modèle sur une
connexion lente, miroir Firebase qui ne bloque jamais l'écran, typographie
des boutons, et contraste des couleurs sur les fonds où elles servent.

Plusieurs de ces tests existent parce qu'un défaut est passé : un libellé de
bouton rendu dans la mauvaise police, deux messages de la même seconde
affichés à l'envers, un repas jamais mangé inscrit au journal. Ils ne sont
pas décoratifs.

Les seuils de `safety_rules.dart` suivent les recommandations de
l'**American Diabetes Association**, reprises telles quelles plutôt que
choisies ici. Les tests les vérifient aux bornes exactes — 54, 70, 90, 240,
250 et 300 mg/dL — parce qu'un écart d'un milligramme change la conduite à
tenir.

## État des exigences

| | Exigence | État |
|---|---|---|
| F1 | Compte et consentement | compte local, inscription et connexion, reflétés dans Firebase |
| F2 | Profil en 5 écrans | fait, modifiable depuis l'onglet Profil |
| F3 | Chat avec l'agent | fait, Gemini (Firebase AI Logic ou clé de développement) ou repli local |
| F4 | Repas en texte libre et estimation | fait, correction possible |
| F5 | Fiche produit et avis | fait — caméra, code-barres tapé, ou nom |
| F6 | Conseils sportifs | fait, dans le chat et à la saisie d'activité |
| F7 | Alertes de sécurité | fait, déclenchées aussi à la saisie d'une mesure |
| F8 | Journal de glycémie | fait, avec graphique et conversion d'unités |
| F9 | Journal d'activités | fait |
| F10 | Rappels | fait sur mobile ; un navigateur ne sait pas programmer |

## Reste à faire

Fonctionnalités :

- Compléter `assets/aliments.json` : l'extraction s'est arrêtée à 666 produits
  sur environ 4 000 (Open Food Facts a limité le débit)

Firebase (le projet, le miroir du compte et du profil, et AI Logic sont
faits ; voir « Firebase » plus haut), dans cet ordre :

1. **Déployer `firestore.rules`**, et vérifier dans la console que le mode
   test est bien terminé. Sans cela, le profil de santé de chaque patient
   est lisible par quiconque a la clé. À faire avant toute saisie de
   vraies données
2. **App Check de production** : Play Integrity pour l'APK (empreinte
   SHA-256 de la clé de signature à déclarer), reCAPTCHA Enterprise si la
   version web est publiée. Sans cela, un APK distribué ne joint pas Gemini
3. **Essayer sur un vrai téléphone.** L'APK se construit avec Firebase
   (84,7 Mo, contre 79,7 sans) et le durcissement a survécu : sauvegardes
   coupées, Android 10 minimum, caméra intacte, et les 52 classes du
   greffon de notifications gardent leur nom dans le `mapping.txt`. Mais
   rien n'a jamais tourné sur un appareil : les rappels après redémarrage
   et le jeton de débogage Android restent à voir
4. **Connexion depuis un autre appareil** : faire de Firebase Authentication
   la référence quand le compte local est absent, et rapatrier le profil
5. Étendre le miroir Firestore au **journal** (glycémies, repas, activités,
   conversations) par `Repository`
6. Donner à `FirebaseAgent` les outils de `JournalTools` : il reçoit
   aujourd'hui les 20 dernières mesures dans le texte, là où `GeminiAgent`
   peut calculer des moyennes sur 180 jours. L'IA est donc moins capable
   par Firebase qu'avec une clé directe

Qualité :

- Mode sombre, et résistance à l'agrandissement du texte du système
- Consolider l'échelle typographique (22 tailles distinctes aujourd'hui)
- Remonter dans `AppColors` les couleurs encore posées en dur dans les écrans

Et, venant du cahier des charges lui-même (section 13), deux points qui ne
sont pas du code :

- **Faire relire les seuils de `safety_rules.dart` par un professionnel de
  santé.** Rien ne devrait être utilisé pour de vrai avant cela.
- Corriger les slides 5, 7 et 8 de la présentation, qui citent encore un
  « index glycémique » qu'Open Food Facts ne fournit pas.