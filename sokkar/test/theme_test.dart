import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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
}
