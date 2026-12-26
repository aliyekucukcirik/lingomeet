class LanguageOption {
  final String code; // ISO 639-1 e.g. 'tr', 'en'
  final String localeId; // STT / TTS locale e.g. 'tr-TR', 'en-US'
  final String name; // Native + Turkish display name
  final String nativeName;
  final String flag;

  const LanguageOption({
    required this.code,
    required this.localeId,
    required this.name,
    required this.nativeName,
    required this.flag,
  });

  static const List<LanguageOption> supported = [
    LanguageOption(
      code: 'tr',
      localeId: 'tr-TR',
      name: 'Türkçe',
      nativeName: 'Türkçe',
      flag: '🇹🇷',
    ),
    LanguageOption(
      code: 'en',
      localeId: 'en-US',
      name: 'İngilizce',
      nativeName: 'English',
      flag: '🇺🇸',
    ),
    LanguageOption(
      code: 'de',
      localeId: 'de-DE',
      name: 'Almanca',
      nativeName: 'Deutsch',
      flag: '🇩🇪',
    ),
    LanguageOption(
      code: 'fr',
      localeId: 'fr-FR',
      name: 'Fransızca',
      nativeName: 'Français',
      flag: '🇫🇷',
    ),
    LanguageOption(
      code: 'es',
      localeId: 'es-ES',
      name: 'İspanyolca',
      nativeName: 'Español',
      flag: '🇪🇸',
    ),
    LanguageOption(
      code: 'ar',
      localeId: 'ar-SA',
      name: 'Arapça',
      nativeName: 'العربية',
      flag: '🇸🇦',
    ),
    LanguageOption(
      code: 'ru',
      localeId: 'ru-RU',
      name: 'Rusça',
      nativeName: 'Русский',
      flag: '🇷🇺',
    ),
    LanguageOption(
      code: 'ja',
      localeId: 'ja-JP',
      name: 'Japonca',
      nativeName: '日本語',
      flag: '🇯🇵',
    ),
    LanguageOption(
      code: 'it',
      localeId: 'it-IT',
      name: 'İtalyanca',
      nativeName: 'Italiano',
      flag: '🇮🇹',
    ),
  ];

  static LanguageOption byCode(String code) {
    return supported.firstWhere(
      (l) => l.code == code,
      orElse: () => supported.first,
    );
  }
}
