import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_shadows.dart';

/// Sélecteur à segments, dessiné d'après la maquette 02e.
///
/// `SegmentedButton` ne sait pas rendre ce dessin : il trace des séparateurs
/// entre les segments et coche le choix retenu, là où la maquette fait
/// simplement glisser une pastille pleine dans un conteneur blanc.
///
/// Le choix est facultatif : `value` peut être nul, et retoucher le segment
/// retenu l'annule.
class SegmentedPicker<T> extends StatelessWidget {
  const SegmentedPicker({
    required this.values,
    required this.labelOf,
    required this.value,
    required this.onChanged,
    super.key,
  });

  final List<T> values;
  final String Function(T) labelOf;
  final T? value;
  final ValueChanged<T?> onChanged;

  /// Relevés au pixel dans la maquette, qui est en 2×.
  static const height = 46.0;
  static const inset = 3.0;
  static const outerRadius = 15.0;
  static const pillRadius = 12.0;
  static const slide = Duration(milliseconds: 180);

  /// Repère de la pastille, pour les tests.
  @visibleForTesting
  static const pillKey = ValueKey<String>('pastille');

  @override
  Widget build(BuildContext context) {
    assert(values.isNotEmpty, 'Un sélecteur sans segment n’a pas de sens.');
    final index = value == null ? null : values.indexOf(value as T);

    return Container(
      height: height,
      padding: const EdgeInsets.all(inset),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(outerRadius),
        border: Border.all(color: AppColors.borderSurface),
        boxShadow: AppShadows.card,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final slot = constraints.maxWidth / values.length;
          return Stack(
            children: <Widget>[
              // La pastille glisse d'un segment à l'autre. Quand plus rien
              // n'est choisi elle s'efface sur place, au lieu de filer vers
              // la gauche en traversant les autres libellés.
              AnimatedPositioned(
                duration: slide,
                curve: Curves.easeOutCubic,
                left: (index ?? 0) * slot,
                top: 0,
                bottom: 0,
                width: slot,
                child: AnimatedOpacity(
                  duration: slide,
                  opacity: index == null ? 0 : 1,
                  child: Container(
                    key: pillKey,
                    decoration: BoxDecoration(
                      color: AppColors.green,
                      borderRadius: BorderRadius.circular(pillRadius),
                    ),
                  ),
                ),
              ),
              Row(
                children: <Widget>[
                  for (final item in values)
                    Expanded(
                      child: _Segment(
                        label: labelOf(item),
                        selected: item == value,
                        onTap: () => onChanged(item == value ? null : item),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      inMutuallyExclusiveGroup: true,
      selected: selected,
      button: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(SegmentedPicker.pillRadius),
          // Un libellé plus long que son tiers de largeur passait à la
          // ligne et débordait de la pastille sur un écran étroit. Il
          // rétrécit plutôt que de se couper : les trois segments ont la
          // même largeur, et c'est au texte de s'y faire.
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: AnimatedDefaultTextStyle(
                  duration: SegmentedPicker.slide,
                  // Le style d'un segment ne se fond pas dans celui de l'écran :
                  // la famille doit être citée, comme pour les boutons.
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 15,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    color: selected ? Colors.white : AppColors.navy,
                  ),
                  child: Text(label, maxLines: 1, softWrap: false),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
