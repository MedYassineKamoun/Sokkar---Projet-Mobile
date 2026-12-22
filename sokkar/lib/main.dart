import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'app.dart';
import 'data/app_state.dart';
import 'firebase_options.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';

Future<void> main() async {
  // Nécessaire avant de lire le stockage local et les assets.
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
    try {
    await FirebaseAppCheck.instance.activate(
      providerAndroid: kDebugMode
          ? const AndroidDebugProvider()
          : const AndroidPlayIntegrityProvider(),
      providerApple:
         kDebugMode ? const AppleDebugProvider() 
          : const  AppleAppAttestProvider(),
      // Placeholder : en mode debug, la clé reCAPTCHA n'est pas utilisée.
      providerWeb: ReCaptchaV3Provider('recaptcha-v3-site-key'),
    );
  } catch (e) {
    debugPrint('Sokkar : App Check indisponible — $e');
  }
  final state = await AppState.load();
  runApp(SokkarApp(state: state));
}