import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'app.dart';
import 'data/app_state.dart';
import 'firebase_options.dart';

Future<void> main() async {
  // Nécessaire avant de lire le stockage local et les assets.
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  final state = await AppState.load();
  runApp(SokkarApp(state: state));
}