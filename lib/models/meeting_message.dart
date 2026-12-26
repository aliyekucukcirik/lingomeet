class SubtitleEntry {
  final String id;
  final String speakerId;
  final String speakerName;
  final String originalText;
  final String originalLang;
  final String translatedText;
  final String targetLang;
  final DateTime timestamp;
  final bool isFinal;

  const SubtitleEntry({
    required this.id,
    required this.speakerId,
    required this.speakerName,
    required this.originalText,
    required this.originalLang,
    required this.translatedText,
    required this.targetLang,
    required this.timestamp,
    this.isFinal = true,
  });
}

class ChatMessage {
  final String id;
  final String senderId;
  final String senderName;
  final String originalText;
  final String originalLang;
  final String? translatedText;
  final DateTime timestamp;
  final bool isLocal;

  const ChatMessage({
    required this.id,
    required this.senderId,
    required this.senderName,
    required this.originalText,
    required this.originalLang,
    this.translatedText,
    required this.timestamp,
    this.isLocal = false,
  });
}

class ReactionEvent {
  final String id;
  final String senderName;
  final String emoji;
  final DateTime createdAt;

  const ReactionEvent({
    required this.id,
    required this.senderName,
    required this.emoji,
    required this.createdAt,
  });
}
