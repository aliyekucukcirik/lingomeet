import 'package:flutter_webrtc/flutter_webrtc.dart';

class Participant {
  final String id;
  final String name;
  final bool isHost;
  final bool isLocal;
  final bool micEnabled;
  final bool camEnabled;
  final bool handRaised;
  final bool isSpeaking;
  final String spokenLang;
  final RTCVideoRenderer? renderer;

  const Participant({
    required this.id,
    required this.name,
    this.isHost = false,
    this.isLocal = false,
    this.micEnabled = true,
    this.camEnabled = true,
    this.handRaised = false,
    this.isSpeaking = false,
    this.spokenLang = 'tr',
    this.renderer,
  });

  Participant copyWith({
    String? name,
    bool? isHost,
    bool? micEnabled,
    bool? camEnabled,
    bool? handRaised,
    bool? isSpeaking,
    String? spokenLang,
    RTCVideoRenderer? renderer,
  }) {
    return Participant(
      id: id,
      name: name ?? this.name,
      isHost: isHost ?? this.isHost,
      isLocal: isLocal,
      micEnabled: micEnabled ?? this.micEnabled,
      camEnabled: camEnabled ?? this.camEnabled,
      handRaised: handRaised ?? this.handRaised,
      isSpeaking: isSpeaking ?? this.isSpeaking,
      spokenLang: spokenLang ?? this.spokenLang,
      renderer: renderer ?? this.renderer,
    );
  }

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }
}
