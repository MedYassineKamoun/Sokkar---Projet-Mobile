import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'app.dart';
import 'data/app_state.dart';
import 'firebase_options.dart';

Future<void> main() async {
  // Nécessaire avant de lire le stockage local et les assets.
  WidgetsFlutterBinding.ensureInitialized();

  // Firebase n'est qu'un miroir : s'il ne démarre pas, l'application doit
  // démarrer quand même. `SokkarAgent` regarde `Firebase.apps` et retombe
  // sur l'agent local, et `CloudService` rattrape ses propres erreurs.
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    await FirebaseAppCheck.instance.activate(
      providerAndroid: kDebugMode
          ? const AndroidDebugProvider()
          : const AndroidPlayIntegrityProvider(),
      providerApple: kDebugMode
          ? const AppleDebugProvider()
          : const AppleAppAttestProvider(),
      // Remplissage : la clé reCAPTCHA de production n'existe pas encore.
      // En développement, c'est le jeton de débogage de `web/index.html`
      // qui sert ; une version web publiée ne joindra donc pas AI Logic.
      providerWeb: ReCaptchaV3Provider('recaptcha-v3-site-key'),
    );
  } catch (e) {
    debugPrint('Sokkar : Firebase indisponible au démarrage — $e');
  }

  final state = await AppState.load();
  runApp(SokkarApp(state: state));
}
