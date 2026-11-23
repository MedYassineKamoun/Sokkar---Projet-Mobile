import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sokkar/core/theme/app_colors.dart';
import 'package:sokkar/core/theme/app_theme.dart';

/// Garde-fou typographique.
///
/// Le `TextStyle` d'un `ButtonStyle` est posé tel quel par le `Material` du
/// bouton : il remplace le style ambiant au lieu de s'y fondre. Un style sans
/// `fontFamily` retombe donc sur la police par défaut de la plateforme, et le
/// libellé du bouton se retrouve dans une autre police que le reste de
/// l'écran — ce qui est arrivé, et ne se voit qu'à l'œil.
void main() {
  Future<TextStyle> styleOf(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(body: Center(child: child)),
      ),
    );
    return DefaultTextStyle.of(tester.element(find.text('Témoin'))).style;
  }

  group('Tout le texte est en Poppins', () {
    testWidgets('un paragraphe', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(body: Center(child: Text('Témoin'))),
        ),
      );
      final style = tester.widget<Text>(find.text('Témoin')).style ??
          DefaultTextStyle.of(tester.element(find.text('Témoin'))).style;
      expect(style.fontFamily, AppTheme.fontFamily);
    });

    testWidgets('le libellé d\'un FilledButton', (tester) async {
      final style = await styleOf(
        tester,
        FilledButton(onPressed: () {}, child: const Text('Témoin')),
      );
      expect(style.fontFamily, AppTheme.fontFamily);
    });

    testWidgets('le libellé d\'un OutlinedButton', (tester) async {
      final style = await styleOf(
        tester,
        OutlinedButton(onPressed: () {}, child: const Text('Témoin')),
      );
      expect(style.fontFamily, AppTheme.fontFamily);
    });

    testWidgets('le libellé d\'un TextButton', (tester) async {
      final style = await styleOf(
        tester,
        TextButton(onPressed: () {}, child: const Text('Témoin')),
      );
      expect(style.fontFamily, AppTheme.fontFamily);
    });
  });

  test('buttonLabel porte toujours la famille', () {
    expect(AppTheme.buttonLabel().fontFamily, AppTheme.fontFamily);
    expect(AppTheme.buttonLabel(fontSize: 15).fontSize, 15);
    expect(AppTheme.buttonLabel(fontSize: 15).fontFamily, AppTheme.fontFamily);
  });

  test('les styles de boutons du thème citent la famille', () {
    final theme = AppTheme.light;
    const states = <WidgetState>{};
    expect(
      theme.filledButtonTheme.style?.textStyle?.resolve(states)?.fontFamily,
      AppTheme.fontFamily,
    );
    expect(
      theme.outlinedButtonTheme.style?.textStyle?.resolve(states)?.fontFamily,
      AppTheme.fontFamily,
    );
  });

  group('Les deux couleurs de bouton des maquettes', () {
    // Le vert est le défaut du thème ; le bleu nuit valide et fait avancer.
    // Ce qui peut casser en silence, c'est la fusion : un style de widget
    // qui ne poserait pas sa couleur laisserait repasser le vert du thème,
    // et « Continuer » redeviendrait vert sans que rien ne le signale.
    Future<Color?> fondDuBouton(WidgetTester tester, ButtonStyle? style) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Center(
              child: FilledButton(
                style: style,
                onPressed: () {},
                child: const Text('Témoin'),
              ),
            ),
          ),
        ),
      );
      final material = tester.widget<Material>(
        find
            .ancestor(of: find.text('Témoin'), matching: find.byType(Material))
            .first,
      );
      return material.color;
    }

    testWidgets('sans style, le bouton est vert', (tester) async {
      expect(await fondDuBouton(tester, null), AppColors.green);
    });

    testWidgets('avec confirmButton, il est bleu nuit', (tester) async {
      expect(
        await fondDuBouton(tester, AppTheme.confirmButton),
        AppColors.navy,
        reason: 'c\'est la couleur des maquettes 01 et 02a à 02e',
      );
    });

    testWidgets('confirmButton garde la police et la hauteur du thème',
        (tester) async {
      // Il ne pose que la couleur : tout le reste doit continuer de venir
      // du thème, sinon on réécrirait le dessin des boutons sans le vouloir.
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Center(
              child: FilledButton(
                style: AppTheme.confirmButton,
                onPressed: () {},
                child: const Text('Témoin'),
              ),
            ),
          ),
        ),
      );
      final style = DefaultTextStyle.of(
        tester.element(find.text('Témoin')),
      ).style;
      expect(style.fontFamily, AppTheme.fontFamily);
      expect(style.fontWeight, FontWeight.w700);
      expect(tester.getSize(find.byType(FilledButton)).height, 56);
    });
  });
}
