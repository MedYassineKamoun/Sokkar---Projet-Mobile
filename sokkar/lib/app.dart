import 'package:flutter/material.dart';

import 'core/constants/app_strings.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/signup_screen.dart';

class SokkarApp extends StatelessWidget {
  const SokkarApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppStrings.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      // L'application est en francais uniquement dans le MVP (section 4).
      home: const SignupScreen(),
    );
  }
}
