import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../models/language_option.dart';
import 'settings_service.dart';

class _TtsQueueItem {
  final String text;
  final String langCode;
  final double rate;
  final VoiceGender gender;

  _TtsQueueItem({
    required this.text,
    required this.langCode,
    required this.rate,
    required this.gender,
  });
}

class SpeechDubbingService {
  final SpeechToText _stt = SpeechToText();
  final FlutterTts _tts = FlutterTts();

  bool _sttAvailable = false;
  bool _isListening = false;
  bool _shouldKeepListening = false;
  bool _isSpeakingTts = false;
  String _currentLocaleId = 'tr-TR';
  String _lastPartialWords = '';
  bool _gotFinalInSession = false;
  Timer? _restartTimer;
  Timer? _ttsWatchdog;
  List<Map<String, String>> _availableVoices = [];
  final List<_TtsQueueItem> _ttsQueue = [];

  void Function(String text, bool isFinal)? _onResult;
  VoidCallback? _onStatusChanged;

  bool get sttAvailable => _sttAvailable;
  bool get isListening => _isListening;
  bool get isSpeakingTts => _isSpeakingTts;

  Future<bool> initialize() async {
    if (!_sttAvailable) {
      try {
        _sttAvailable = await _stt.initialize(
          onStatus: (status) {
            if (status == 'listening') {
              _isListening = true;
              _gotFinalInSession = false;
              _onStatusChanged?.call();
            } else if (status == 'done' || status == 'notListening') {
              _isListening = false;
              // Web Speech API bazen finalResult=true vermeden durur; son cümleyi hemen ilet
              if (!_gotFinalInSession && _lastPartialWords.trim().isNotEmpty) {
                final pending = _lastPartialWords.trim();
                _lastPartialWords = '';
                _onResult?.call(pending, true);
              }
              _onStatusChanged?.call();
              if (_shouldKeepListening && !_isSpeakingTts) {
                _scheduleRestart();
              }
            }
          },
          onError: (error) {
            _isListening = false;
            _onStatusChanged?.call();
            if (_shouldKeepListening && !_isSpeakingTts) {
              _scheduleRestart(delayMs: 350);
            }
          },
        );
      } catch (e) {
        debugPrint('STT init error: $e');
        _sttAvailable = false;
      }
    }

    try {
      await _tts.setVolume(1.0);
      if (!kIsWeb) {
        await _tts.awaitSpeakCompletion(true);
      }
      await _loadVoices();
      _tts.setStartHandler(() {
        _isSpeakingTts = true;
        _onStatusChanged?.call();
      });
      _tts.setCompletionHandler(_onTtsFinished);
      _tts.setCancelHandler(_onTtsFinished);
      _tts.setErrorHandler((_) => _onTtsFinished());
    } catch (e) {
      debugPrint('TTS init error: $e');
    }

    return _sttAvailable;
  }

  /// Tarayıcı (özellikle iOS Safari ve Chrome) kullanıcı tıklaması olmadan
  /// TTS seslendirmesini engelleyebilir. Toplantıya girerken sessiz bir ön-hazırlık yapar.
  Future<void> unlockWebAudio() async {
    if (!kIsWeb) return;
    try {
      await _tts.setVolume(0.0);
      await _tts.speak(' ');
      await _tts.stop();
      await _tts.setVolume(1.0);
    } catch (_) {}
  }

  void _onTtsFinished() {
    _ttsWatchdog?.cancel();
    _isSpeakingTts = false;
    _onStatusChanged?.call();

    if (_ttsQueue.isNotEmpty) {
      final next = _ttsQueue.removeAt(0);
      _speakNow(next);
      return;
    }

    if (_shouldKeepListening && !_isListening) {
      _scheduleRestart(delayMs: 180);
    }
  }

  Future<void> _loadVoices() async {
    try {
      final raw = await _tts.getVoices;
      if (raw is List) {
        _availableVoices = raw
            .whereType<Map>()
            .map((m) => m.map((k, v) => MapEntry(k.toString(), v.toString())))
            .toList();
      }
    } catch (e) {
      debugPrint('Load voices error: $e');
    }
  }

  Future<void> _applyVoiceForGender(
    String langCode,
    VoiceGender gender,
  ) async {
    if (_availableVoices.isEmpty) {
      await _loadVoices();
    }

    final locale = LanguageOption.byCode(langCode).localeId;
    final prefix = langCode.toLowerCase();

    final matching = _availableVoices.where((v) {
      final loc = (v['locale'] ?? '').toLowerCase().replaceAll('_', '-');
      return loc == locale.toLowerCase() || loc.startsWith('$prefix-');
    }).toList();

    const femaleHints = [
      'female',
      'woman',
      'emel',
      'yelda',
      'seda',
      'filiz',
      'samantha',
      'zira',
      'aria',
      'jenny',
      'susan',
      'karen',
      'victoria',
      'katja',
      'anna',
      'amelie',
      'denise',
      'elena',
      'monica',
      'elsa',
      'kyoko',
      'milena',
      'zariyah',
    ];
    const maleHints = [
      'male',
      'man',
      'ahmet',
      'tolga',
      'cem',
      'david',
      'mark',
      'guy',
      'daniel',
      'alex',
      'george',
      'conrad',
      'stefan',
      'henri',
      'thomas',
      'alvaro',
      'jorge',
      'diego',
      'keita',
      'dmitry',
      'hamed',
    ];

    final hints = gender == VoiceGender.female ? femaleHints : maleHints;
    Map<String, String>? chosen;

    for (final voice in matching) {
      final name = (voice['name'] ?? '').toLowerCase();
      final g = (voice['gender'] ?? '').toLowerCase();
      if (gender == VoiceGender.female && g == 'female') {
        chosen = voice;
        break;
      }
      if (gender == VoiceGender.male && g == 'male') {
        chosen = voice;
        break;
      }
      if (hints.any((h) => name.contains(h))) {
        chosen = voice;
        break;
      }
    }

    await _tts.setLanguage(locale);
    if (chosen != null && chosen['name'] != null && chosen['locale'] != null) {
      try {
        await _tts.setVoice({
          'name': chosen['name']!,
          'locale': chosen['locale']!,
        });
      } catch (_) {}
    }

    await _tts.setPitch(gender == VoiceGender.female ? 1.12 : 0.84);
  }

  Future<void> startListening({
    required String langCode,
    required void Function(String text, bool isFinal) onResult,
    VoidCallback? onStatusChanged,
  }) async {
    _onResult = onResult;
    _onStatusChanged = onStatusChanged;
    _currentLocaleId = LanguageOption.byCode(langCode).localeId;
    _shouldKeepListening = true;

    if (!_sttAvailable) {
      await initialize();
    }
    if (!_sttAvailable) return;

    await _listenOnce();
  }

  Future<void> _listenOnce() async {
    if (!_shouldKeepListening ||
        !_sttAvailable ||
        _stt.isListening ||
        _isSpeakingTts) {
      return;
    }
    try {
      _lastPartialWords = '';
      _gotFinalInSession = false;
      await _stt.listen(
        listenOptions: SpeechListenOptions(
          localeId: _currentLocaleId,
          listenFor: const Duration(seconds: 30),
          pauseFor: const Duration(milliseconds: 1100),
          partialResults: true,
          cancelOnError: false,
          listenMode: ListenMode.dictation,
        ),
        onResult: (result) {
          final words = result.recognizedWords.trim();
          if (words.isEmpty) return;
          if (result.finalResult) {
            _gotFinalInSession = true;
            _lastPartialWords = '';
            _onResult?.call(words, true);
          } else {
            _lastPartialWords = words;
            _onResult?.call(words, false);
          }
        },
      );
      _isListening = true;
      _onStatusChanged?.call();
    } catch (e) {
      debugPrint('STT listen error: $e');
      _isListening = false;
      _onStatusChanged?.call();
    }
  }

  void _scheduleRestart({int delayMs = 200}) {
    _restartTimer?.cancel();
    _restartTimer = Timer(Duration(milliseconds: delayMs), () {
      if (_shouldKeepListening && !_isSpeakingTts) {
        _listenOnce();
      }
    });
  }

  Future<void> updateLanguage(String langCode) async {
    final newLocale = LanguageOption.byCode(langCode).localeId;
    if (newLocale == _currentLocaleId) return;
    _currentLocaleId = newLocale;
    if (_shouldKeepListening) {
      await _stt.stop();
      _scheduleRestart(delayMs: 200);
    }
  }

  Future<void> stopListening() async {
    _shouldKeepListening = false;
    _restartTimer?.cancel();
    _isListening = false;
    _lastPartialWords = '';
    try {
      await _stt.stop();
    } catch (_) {}
    _onStatusChanged?.call();
  }

  Future<void> speak({
    required String text,
    required String langCode,
    double rate = 0.52,
    VoiceGender gender = VoiceGender.female,
  }) async {
    final clean = text.trim();
    if (clean.isEmpty) return;

    final item = _TtsQueueItem(
      text: clean,
      langCode: langCode,
      rate: rate,
      gender: gender,
    );

    if (_isSpeakingTts) {
      // Kuyruğu şişirmemek için en fazla 3 bekleyen cümle tut
      if (_ttsQueue.length >= 3) {
        _ttsQueue.removeAt(0);
      }
      _ttsQueue.add(item);
      return;
    }

    await _speakNow(item);
  }

  Future<void> _speakNow(_TtsQueueItem item) async {
    try {
      _isSpeakingTts = true;
      _onStatusChanged?.call();

      // Dublaj konuşurken mikrofonun dublajı yakalamasını önle
      if (_stt.isListening) {
        await _stt.stop();
        _isListening = false;
      }

      await _applyVoiceForGender(item.langCode, item.gender);
      await _tts.setVolume(1.0);
      await _tts
          .setSpeechRate(kIsWeb ? (item.rate * 1.9).clamp(0.7, 1.5) : item.rate);

      // Web tarayıcısı bazen completion callback'i tetiklemezse kilitlenmeyi önle
      _ttsWatchdog?.cancel();
      final estimatedMs = (item.text.length * 95).clamp(2500, 12000);
      _ttsWatchdog = Timer(Duration(milliseconds: estimatedMs), () {
        if (_isSpeakingTts) {
          _onTtsFinished();
        }
      });

      await _tts.speak(item.text);
    } catch (e) {
      debugPrint('TTS speak error: $e');
      _onTtsFinished();
    }
  }

  Future<void> stopSpeaking() async {
    _ttsQueue.clear();
    _ttsWatchdog?.cancel();
    try {
      await _tts.stop();
    } catch (_) {}
    _isSpeakingTts = false;
    _onStatusChanged?.call();
    if (_shouldKeepListening && !_isListening) {
      _scheduleRestart(delayMs: 200);
    }
  }

  Future<void> dispose() async {
    await stopListening();
    await stopSpeaking();
  }
}
