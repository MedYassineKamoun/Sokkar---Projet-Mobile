enum ChatRole {
  patient,
  agent;

  static ChatRole fromName(String? name) => ChatRole.values.firstWhere(
        (r) => r.name == name,
        orElse: () => ChatRole.agent,
      );
}

/// Un message du chat (F3).
class ChatMessage {
  const ChatMessage({
    required this.role,
    required this.text,
    required this.sentAt,
    this.isSafetyAlert = false,
    this.notice,
  });

  factory ChatMessage.fromJson(Map<String, Object?> json) => ChatMessage(
        role: ChatRole.fromName(json['role'] as String?),
        text: json['text'] as String? ?? '',
        sentAt: DateTime.parse(json['sentAt'] as String),
        isSafetyAlert: json['isSafetyAlert'] as bool? ?? false,
        notice: json['notice'] as String?,
      );

  final ChatRole role;
  final String text;
  final DateTime sentAt;

  /// Mention affichée en petit sous la réponse, par exemple quand le modèle
  /// n'a pas répondu et que le repli local a pris la main.
  final String? notice;

  /// Vrai quand le message vient des règles codées et non du modèle :
  /// l'alerte s'affiche sans passer par l'IA (section 8).
  final bool isSafetyAlert;

  Map<String, Object?> toJson() => <String, Object?>{
        'role': role.name,
        'text': text,
        'sentAt': sentAt.toIso8601String(),
        'isSafetyAlert': isSafetyAlert,
        'notice': notice,
      };
}
