import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_shadows.dart';

/// Les briques communes aux trois onglets du journal (maquettes 06a à 06c).
///
/// Elles sont rassemblées ici parce que la maquette les réemploie telles
/// quelles d'un onglet à l'autre : même carte blanche, même pastille
/// d'icône, même puce. Les redessiner dans chaque onglet, c'est les laisser
/// diverger.

/// Titre de section : « Aujourd'hui », « Repas enregistrés ».
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 4, 2, 10),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: AppColors.navy,
        ),
      ),
    );
  }
}

/// La carte blanche arrondie du journal.
class JournalCard extends StatelessWidget {
  const JournalCard({required this.child, this.padding, super.key});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: padding ?? const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppShadows.card,
      ),
      child: child,
    );
  }
}

/// Pastille carrée arrondie qui porte l'icône d'une entrée.
class IconChip extends StatelessWidget {
  const IconChip({
    required this.icon,
    required this.background,
    required this.foreground,
    this.size = 46,
    super.key,
  });

  final IconData icon;
  final Color background;
  final Color foreground;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: Icon(icon, color: foreground, size: size * 0.46),
    );
  }
}

/// Petite puce de texte : intensité d'une activité, glucides d'un repas.
class Pill extends StatelessWidget {
  const Pill({
    required this.text,
    required this.background,
    required this.foreground,
    this.bold = true,
    this.fontSize = 13,
    super.key,
  });

  final String text;
  final Color background;
  final Color foreground;
  final bool bold;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
          color: foreground,
        ),
      ),
    );
  }
}

/// Encart d'information ou d'avertissement, en pied d'onglet.
class NoticeCard extends StatelessWidget {
  const NoticeCard({
    required this.icon,
    required this.text,
    required this.background,
    required this.foreground,
    super.key,
  });

  final IconData icon;
  final String text;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, color: foreground, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 15, height: 1.3, color: foreground),
            ),
          ),
        ],
      ),
    );
  }
}

/// Une ligne du fil de la journée : pastille, titre, sous-titre, valeur.
class TimelineRow extends StatelessWidget {
  const TimelineRow({
    required this.icon,
    required this.background,
    required this.foreground,
    required this.title,
    required this.subtitle,
    required this.trailing,
    this.trailingColor = AppColors.navy,
    super.key,
  });

  final IconData icon;
  final Color background;
  final Color foreground;
  final String title;
  final String subtitle;
  final String trailing;
  final Color trailingColor;

  @override
  Widget build(BuildContext context) {
    return JournalCard(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: <Widget>[
          IconChip(
            icon: icon,
            background: background,
            foreground: foreground,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.25,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            trailing,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: trailingColor,
            ),
          ),
        ],
      ),
    );
  }
}
