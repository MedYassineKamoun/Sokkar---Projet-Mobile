enum ChatRole { patient, agent }

/// Un message du chat (F3).
class ChatMessage {
  const ChatMessage({
    required this.role,
    required this.text,
    required this.sentAt,
    this.isSafetyAlert = false,
  });

  final ChatRole role;
  final String text;
  final DateTime sentAt;

  /// Vrai quand le message vient des règles codées et non de Gemini :
  /// l'alerte s'affiche sans passer par l'IA (section 8).
  final bool isSafetyAlert;
}
