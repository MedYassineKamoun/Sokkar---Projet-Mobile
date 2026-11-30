import 'package:flutter_test/flutter_test.dart';
import 'package:sokkar/services/reminders.dart';

/// Garde-fous des rappels (F10).
///
/// Un rappel part à l'aveugle : il est écrit des heures avant d'être lu, sans
/// connaître la glycémie du moment. Il ne peut donc rien conseiller — tout
/// conseil suppose un contexte que la notification n'a pas. Ce test verrouille
/// cette règle, qui est la même que pour l'agent (F7) et qu'un ajout de
/// bonne foi casserait facilement.
void main() {
  group('Ce qu’un rappel a le droit de dire', () {
    /// Les mots qui trahiraient un conseil médical dans une notification.
    const interdits = <String>[
      'unité',
      'unités',
      'insuline',
      'dose',
      'injectez',
      'resucrez',
      'prenez du sucre',
      'glucagon',
      'urgence',
      'appelez',
    ];

    test('aucun rappel ne conseille', () {
      for (final r in Reminders.rappels) {
        final texte = '${r.titre} ${r.texte}'.toLowerCase();
        for (final mot in interdits) {
          expect(
            texte.contains(mot),
            isFalse,
            reason: 'Le rappel ${r.id} contient « $mot ». Une notification '
                'ne connaît pas la glycémie du moment : elle invite à '
                'noter, elle ne conseille pas.',
          );
        }
      }
    });

    test('chaque rappel invite à noter', () {
      for (final r in Reminders.rappels) {
        expect(r.titre, isNotEmpty);
        expect(r.texte, isNotEmpty);
        // Un rappel sans verbe d'action est une notification vide.
        expect(
          RegExp(r'not(ez|er)|décrivez|pensez', caseSensitive: false)
              .hasMatch(r.texte),
          isTrue,
          reason: 'Le rappel ${r.id} ne dit pas quoi faire.',
        );
      }
    });
  });

  group('La programmation', () {
    test('les identifiants sont uniques', () {
      // Deux rappels partageant un identifiant : le second remplace le
      // premier en silence, et le patient n'en reçoit plus que deux sur trois.
      final ids = Reminders.rappels.map((r) => r.id).toList();
      expect(ids.toSet(), hasLength(ids.length));
    });

    test('les heures sont valides et dans l’ordre de la journée', () {
      var precedent = -1;
      for (final r in Reminders.rappels) {
        expect(r.heure, inInclusiveRange(0, 23));
        expect(r.minute, inInclusiveRange(0, 59));
        final minutes = r.heure * 60 + r.minute;
        expect(minutes, greaterThan(precedent),
            reason: 'Les rappels se suivent du matin au soir.');
        precedent = minutes;
      }
    });

    test('il y a un rappel pour chacun des trois journaux', () {
      // Glycémie (F8), repas (F4) et activité (F9) : l'interrupteur du
      // profil annonce les trois.
      expect(Reminders.rappels, hasLength(3));
      final tout = Reminders.rappels
          .map((r) => '${r.titre} ${r.texte}'.toLowerCase())
          .join(' ');
      expect(tout, contains('glycémie'));
      expect(tout, contains('déjeuner'));
      expect(tout, contains('activité'));
    });
  });
}
