import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum VoiceGender { female, male }

class SettingsService extends ChangeNotifier {
  static const _kDisplayName = 'display_name';
  static const _kSpokenLang = 'spoken_lang';
  static const _kTargetLang = 'target_lang';
  static const _kDubbingEnabled = 'dubbing_enabled';
  static const _kSubtitlesEnabled = 'subtitles_enabled';
  static const _kShowOriginal = 'show_original_subtitle';
  static const _kAutoTranslateChat = 'auto_translate_chat';
  static const _kTtsRate = 'tts_rate';
  static const _kVoiceGender = 'voice_gender';
  static const _kRecentCodes = 'recent_codes';

  SharedPreferences? _prefs;

  String _displayName = 'Kullanıcı';
  String _spokenLang = 'tr';
  String _targetLang = 'en';
  bool _dubbingEnabled = true;
  bool _subtitlesEnabled = true;
  bool _showOriginalSubtitle = true;
  bool _autoTranslateChat = true;
  double _ttsRate = 0.52;
  VoiceGender _voiceGender = VoiceGender.female;
  List<String> _recentCodes = [];

  String get displayName => _displayName;
  String get spokenLang => _spokenLang;
  String get targetLang => _targetLang;
  bool get dubbingEnabled => _dubbingEnabled;
  bool get subtitlesEnabled => _subtitlesEnabled;
  bool get showOriginalSubtitle => _showOriginalSubtitle;
  bool get autoTranslateChat => _autoTranslateChat;
  double get ttsRate => _ttsRate;
  VoiceGender get voiceGender => _voiceGender;
  List<String> get recentCodes => List.unmodifiable(_recentCodes);

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    _displayName = _prefs?.getString(_kDisplayName) ?? 'Kullanıcı';
    _spokenLang = _prefs?.getString(_kSpokenLang) ?? 'tr';
    _targetLang = _prefs?.getString(_kTargetLang) ?? 'en';
    _dubbingEnabled = _prefs?.getBool(_kDubbingEnabled) ?? true;
    _subtitlesEnabled = _prefs?.getBool(_kSubtitlesEnabled) ?? true;
    _showOriginalSubtitle = _prefs?.getBool(_kShowOriginal) ?? true;
    _autoTranslateChat = _prefs?.getBool(_kAutoTranslateChat) ?? true;
    _ttsRate = _prefs?.getDouble(_kTtsRate) ?? 0.52;
    final genderStr = _prefs?.getString(_kVoiceGender) ?? 'female';
    _voiceGender =
        genderStr == 'male' ? VoiceGender.male : VoiceGender.female;
    _recentCodes = _prefs?.getStringList(_kRecentCodes) ?? [];
    notifyListeners();
  }

  Future<void> setDisplayName(String value) async {
    final trimmed = value.trim().isEmpty ? 'Kullanıcı' : value.trim();
    _displayName = trimmed;
    await _prefs?.setString(_kDisplayName, trimmed);
    notifyListeners();
  }

  Future<void> setSpokenLang(String code) async {
    _spokenLang = code;
    await _prefs?.setString(_kSpokenLang, code);
    notifyListeners();
  }

  Future<void> setTargetLang(String code) async {
    _targetLang = code;
    await _prefs?.setString(_kTargetLang, code);
    notifyListeners();
  }

  Future<void> swapLanguages() async {
    final temp = _spokenLang;
    _spokenLang = _targetLang;
    _targetLang = temp;
    await _prefs?.setString(_kSpokenLang, _spokenLang);
    await _prefs?.setString(_kTargetLang, _targetLang);
    notifyListeners();
  }

  Future<void> setDubbingEnabled(bool value) async {
    _dubbingEnabled = value;
    await _prefs?.setBool(_kDubbingEnabled, value);
    notifyListeners();
  }

  Future<void> setSubtitlesEnabled(bool value) async {
    _subtitlesEnabled = value;
    await _prefs?.setBool(_kSubtitlesEnabled, value);
    notifyListeners();
  }

  Future<void> setShowOriginalSubtitle(bool value) async {
    _showOriginalSubtitle = value;
    await _prefs?.setBool(_kShowOriginal, value);
    notifyListeners();
  }

  Future<void> setAutoTranslateChat(bool value) async {
    _autoTranslateChat = value;
    await _prefs?.setBool(_kAutoTranslateChat, value);
    notifyListeners();
  }

  Future<void> setTtsRate(double value) async {
    _ttsRate = value.clamp(0.25, 1.0);
    await _prefs?.setDouble(_kTtsRate, _ttsRate);
    notifyListeners();
  }

  Future<void> setVoiceGender(VoiceGender gender) async {
    _voiceGender = gender;
    await _prefs?.setString(
      _kVoiceGender,
      gender == VoiceGender.male ? 'male' : 'female',
    );
    notifyListeners();
  }

  Future<void> addRecentCode(String code) async {
    final normalized = code.trim().toUpperCase();
    if (normalized.isEmpty) return;
    _recentCodes.remove(normalized);
    _recentCodes.insert(0, normalized);
    if (_recentCodes.length > 5) {
      _recentCodes = _recentCodes.sublist(0, 5);
    }
    await _prefs?.setStringList(_kRecentCodes, _recentCodes);
    notifyListeners();
  }

  String loadMeetingNotes(String code) {
    return _prefs?.getString('notes_$code') ?? '';
  }

  Future<void> saveMeetingNotes(String code, String text) async {
    await _prefs?.setString('notes_$code', text);
  }
}
