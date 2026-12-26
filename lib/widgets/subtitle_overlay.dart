import 'package:flutter/material.dart';
import '../models/language_option.dart';
import '../models/meeting_message.dart';
import '../theme/app_theme.dart';

class SubtitleOverlay extends StatelessWidget {
  final SubtitleEntry? subtitle;
  final bool showOriginal;
  final bool isSpeakingTts;
  final bool dubbingEnabled;

  const SubtitleOverlay({
    super.key,
    required this.subtitle,
    required this.showOriginal,
    required this.isSpeakingTts,
    required this.dubbingEnabled,
  });

  @override
  Widget build(BuildContext context) {
    if (subtitle == null) return const SizedBox.shrink();

    final src = LanguageOption.byCode(subtitle!.originalLang);
    final dst = LanguageOption.byCode(subtitle!.targetLang);
    final hasTranslation = subtitle!.originalLang != subtitle!.targetLang &&
        subtitle!.translatedText.trim().isNotEmpty &&
        subtitle!.translatedText.trim() != subtitle!.originalText.trim();

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      child: Container(
        key: ValueKey('${subtitle!.id}-${subtitle!.translatedText}'),
        constraints: const BoxConstraints(maxWidth: 680),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xEB0B1020),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: AppColors.accent.withValues(alpha: 0.45),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.5),
              blurRadius: 20,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  subtitle!.speakerName,
                  style: const TextStyle(
                    color: AppColors.accent,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${src.flag} ${src.name} → ${dst.flag} ${dst.name}',
                    style: const TextStyle(fontSize: 11, color: Colors.white),
                  ),
                ),
                if (dubbingEnabled && isSpeakingTts) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.success.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.volume_up,
                            size: 12, color: AppColors.success),
                        SizedBox(width: 4),
                        Text(
                          'Seslendiriliyor',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: AppColors.success,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 6),
            // Çevrilen dil (üstte, belirgin)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('${dst.flag} ', style: const TextStyle(fontSize: 15)),
                Flexible(
                  child: Text(
                    subtitle!.translatedText,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w600,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
            // Orijinal dil (altta, her iki dil de aynı anda görünür)
            if (showOriginal && hasTranslation) ...[
              const SizedBox(height: 5),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('${src.flag} ', style: const TextStyle(fontSize: 13)),
                  Flexible(
                    child: Text(
                      subtitle!.originalText,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                        height: 1.3,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
