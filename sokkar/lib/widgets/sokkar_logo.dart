import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';

/// La pierre du logo, depuis `assets/logo_sokkar.png`.
class SokkarLogo extends StatelessWidget {
  const SokkarLogo({this.size = 40, super.key});

  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
        'assets/logo_sokkar.png',
        width: size,
        height: size,
        filterQuality: FilterQuality.medium,
      );
}

/// Le logo dans un carré blanc arrondi, comme sur l'écran d'inscription.
class SokkarLogoTile extends StatelessWidget {
  const SokkarLogoTile({this.size = 112, super.key});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(size * 0.26),
      ),
      padding: EdgeInsets.all(size * 0.16),
      child: SokkarLogo(size: size * 0.68),
    );
  }
}

/// Le logo dans une pastille ronde bleu nuit, utilisée dans les en-têtes.
class SokkarLogoAvatar extends StatelessWidget {
  const SokkarLogoAvatar({this.radius = 22, super.key});

  final double radius;

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.navy,
      child: SokkarLogo(size: radius * 1.15),
    );
  }
}
