import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sokkar/core/theme/app_colors.dart';
import 'package:sokkar/core/theme/app_theme.dart';
import 'package:sokkar/widgets/segmented_picker.dart';

void main() {
  const options = <String>['Faible', 'Modérée', 'Élevée'];

  Future<List<String?>> pump(
    WidgetTester tester, {
    String? initial,
  }) async {
    final journal = <String?>[];
    var value = initial;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            // Le sélecteur se partage la largeur qu'on lui donne : dans
            // l'application c'est celle de l'écran moins les marges.
            body: Center(
              child: SizedBox(
                width: 335,
                child: SegmentedPicker<String>(
                  values: options,
                  labelOf: (o) => o,
                  value: value,
                  onChanged: (o) {
                    journal.add(o);
                    setState(() => value = o);
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return journal;
  }

  // Le style effectif au niveau du libellé, et non le widget qui le pose :
  // `Material` en empile un autre par-dessus.
  TextStyle styleOf(WidgetTester tester, String label) =>
      DefaultTextStyle.of(tester.element(find.text(label))).style;

  testWidgets('les trois segments sont affichés', (tester) async {
    await pump(tester);
    for (final o in options) {
      expect(find.text(o), findsOneWidget);
    }
  });

  testWidgets('toucher un segment le choisit', (tester) async {
    final journal = await pump(tester);
    await tester.tap(find.text('Modérée'));
    await tester.pumpAndSettle();
    expect(journal, <String?>['Modérée']);
    expect(styleOf(tester, 'Modérée').color, Colors.white);
    expect(styleOf(tester, 'Faible').color, AppColors.navy);
  });

  testWidgets('retoucher le segment retenu l’annule', (tester) async {
    // Le niveau d'activité est facultatif : on doit pouvoir revenir en
    // arrière sans recommencer le questionnaire.
    final journal = await pump(tester, initial: 'Modérée');
    await tester.tap(find.text('Modérée'));
    await tester.pumpAndSettle();
    expect(journal, <String?>[null]);
    expect(styleOf(tester, 'Modérée').color, AppColors.navy);
  });

  testWidgets('toucher un autre segment déplace le choix', (tester) async {
    final journal = await pump(tester, initial: 'Faible');
    await tester.tap(find.text('Élevée'));
    await tester.pumpAndSettle();
    expect(journal, <String?>['Élevée']);
    expect(styleOf(tester, 'Élevée').color, Colors.white);
  });

  testWidgets('la pastille couvre un tiers de la largeur', (tester) async {
    await pump(tester, initial: 'Faible');
    await tester.pumpAndSettle();
    final picker = tester.getSize(find.byType(SegmentedPicker<String>));
    final pill = tester.getSize(find.byKey(SegmentedPicker.pillKey));
    final inner = picker.width - SegmentedPicker.inset * 2;
    // À un pixel près : la mise en page arrondit la largeur du segment.
    expect(pill.width, closeTo(inner / options.length, 1));
    expect(picker.height, SegmentedPicker.height);
  });

  testWidgets('les libellés restent en Poppins', (tester) async {
    await pump(tester, initial: 'Faible');
    expect(styleOf(tester, 'Faible').fontFamily, AppTheme.fontFamily);
    expect(styleOf(tester, 'Élevée').fontFamily, AppTheme.fontFamily);
  });

  testWidgets('un libellé trop long rétrécit au lieu de déborder',
      (tester) async {
    // Sur un écran de 320 points, « Sans préciser » passait à la ligne et
    // sortait de la pastille : le troisième segment du sexe était illisible.
    const etroit = 320.0 - 40; // la largeur de l'écran moins les marges
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: etroit,
              child: SegmentedPicker<String>(
                values: const <String>['Femme', 'Homme', 'Sans préciser'],
                labelOf: (o) => o,
                value: 'Homme',
                onChanged: (_) {},
              ),
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);

    final libelle = tester.widget<Text>(find.text('Sans préciser'));
    expect(libelle.maxLines, 1, reason: 'jamais sur deux lignes');

    // Ce qui compte est la place occupée à l'écran, pas la taille que le
    // texte voudrait : `FittedBox` le réduit par une transformation, et
    // `getSize` sur le `Text` rendrait sa taille d'avant réduction.
    final boite = find.ancestor(
      of: find.text('Sans préciser'),
      matching: find.byType(FittedBox),
    );
    final rendu = tester.getSize(boite);
    expect(rendu.width, lessThanOrEqualTo(etroit / 3));
    expect(rendu.height, lessThan(SegmentedPicker.height));
  });

}
