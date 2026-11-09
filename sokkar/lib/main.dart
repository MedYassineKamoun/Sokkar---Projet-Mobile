import 'package:flutter/material.dart';

import 'app.dart';

void main() {
  // Objectif 2 : initialiser Firebase ici, avant runApp.
  //   WidgetsFlutterBinding.ensureInitialized();
  //   await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const SokkarApp());
}
