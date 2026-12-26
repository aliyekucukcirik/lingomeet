import 'dart:convert';
import 'package:http/http.dart' as http;

class TranslationService {
  final Map<String, String> _cache = {};

  Future<String> translate({
    required String text,
    required String sourceLang,
    required String targetLang,
  }) async {
    final clean = text.trim();
    if (clean.isEmpty) return '';
    if (sourceLang == targetLang) return clean;

    final cacheKey = '$sourceLang->$targetLang::$clean';
    if (_cache.containsKey(cacheKey)) {
      return _cache[cacheKey]!;
    }

    // 1. Primary: Google Translate public gtx endpoint (fast, high quality)
    try {
      final uri = Uri.https('translate.googleapis.com', '/translate_a/single', {
        'client': 'gtx',
        'sl': sourceLang,
        'tl': targetLang,
        'dt': 't',
        'q': clean,
      });
      final response = await http.get(uri).timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is List && decoded.isNotEmpty && decoded[0] is List) {
          final buffer = StringBuffer();
          for (final segment in decoded[0]) {
            if (segment is List && segment.isNotEmpty && segment[0] != null) {
              buffer.write(segment[0].toString());
            }
          }
          final result = buffer.toString().trim();
          if (result.isNotEmpty) {
            _saveCache(cacheKey, result);
            return result;
          }
        }
      }
    } catch (_) {
      // Fall through to secondary provider
    }

    // 2. Fallback: MyMemory Translation API (CORS-friendly)
    try {
      final uri = Uri.https('api.mymemory.translated.net', '/get', {
        'q': clean,
        'langpair': '$sourceLang|$targetLang',
      });
      final response = await http.get(uri).timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        final translated =
            decoded?['responseData']?['translatedText']?.toString().trim();
        if (translated != null && translated.isNotEmpty) {
          _saveCache(cacheKey, translated);
          return translated;
        }
      }
    } catch (_) {
      // Return original if offline
    }

    return clean;
  }

  void _saveCache(String key, String value) {
    if (_cache.length > 250) {
      _cache.clear();
    }
    _cache[key] = value;
  }
}
