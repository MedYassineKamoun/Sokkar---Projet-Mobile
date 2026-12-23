// Essai manuel contre la vraie API. Hors de test/ : il exige une clé et un
// réseau, ce qu'une suite de tests ne doit jamais demander. Lancement :
//   flutter test tool/essai_agent_test.dart --dart-define-from-file=dart_define.json
import 'package:flutter_test/flutter_test.dart';
import 'package:sokkar/models/patient_profile.dart';
import 'package:sokkar/services/agent_service.dart';
import 'package:sokkar/services/gemini_agent.dart';
import 'package:sokkar/services/glucose_units.dart';

void main() {
  const profile = PatientProfile(
    diabetesType: DiabetesType.type2,
    age: 54,
    weightKg: 82,
    heightCm: 171,
    treatment: Treatment.tablets,
    excludedFoods: <String>['Arachides', 'Crustacés'],
    preferredUnit: GlucoseUnit.gPerL,
  );
  const context = AgentContext(profile: profile);

  test('le vrai modèle répond', () async {
    final agent = GeminiAgent();
    // ignore: avoid_print
    print('\n>>> modèle : ${agent.model}');
    for (final q in <String>[
      'Que puis-je manger ce soir ?',
      'Puis-je faire du sport maintenant ?',
    ]) {
      final debut = DateTime.now();
      try {
        final r = await agent.ask(q, context);
        final s = DateTime.now().difference(debut).inMilliseconds / 1000;
        final t = r.text.replaceAll('\n', ' ');
        // ignore: avoid_print
        print('>>> OK ${s.toStringAsFixed(1)}s « $q »\n>>>    '
            '${t.substring(0, t.length < 160 ? t.length : 160)}');
      } catch (e) {
        final s = DateTime.now().difference(debut).inMilliseconds / 1000;
        // ignore: avoid_print
        print('>>> ÉCHEC ${s.toStringAsFixed(1)}s « $q » : $e');
      }
    }
  }, timeout: const Timeout(Duration(minutes: 4)));
}
