import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/language_option.dart';
import '../services/meeting_service.dart';
import '../theme/app_theme.dart';

class TranscriptPanel extends StatelessWidget {
  final VoidCallback onClose;

  const TranscriptPanel({super.key, required this.onClose});

  String _formatTime(DateTime dt) {
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    final ss = dt.second.toString().padLeft(2, '0');
    return '$hh:$mm:$ss';
  }

  void _copyAll(BuildContext context, MeetingService meeting) {
    if (meeting.subtitles.isEmpty) return;
    final buffer = StringBuffer();
    for (final s in meeting.subtitles) {
      final src = LanguageOption.byCode(s.originalLang);
      final dst = LanguageOption.byCode(s.targetLang);
      buffer.writeln('[${_formatTime(s.timestamp)}] ${s.speakerName}');
      buffer.writeln('  ${dst.name}: ${s.translatedText}');
      if (s.originalText.trim() != s.translatedText.trim()) {
        buffer.writeln('  ${src.name}: ${s.originalText}');
      }
      buffer.writeln();
    }
    Clipboard.setData(ClipboardData(text: buffer.toString().trim()));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Tüm konuşma dökümü kopyalandı!')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final meeting = context.watch<MeetingService>();
    final items = meeting.subtitles;

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(left: BorderSide(color: AppColors.cardBorder)),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 10, 12),
            child: Row(
              children: [
                const Icon(Icons.subtitles_outlined,
                    color: AppColors.accent, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Konuşma Dökümü (${items.length})',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      const Text(
                        'Her iki dilde tüm konuşmalar',
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Tümünü Kopyala',
                  onPressed: () => _copyAll(context, meeting),
                  icon: const Icon(Icons.copy_all_rounded, size: 19),
                ),
                IconButton(
                  onPressed: onClose,
                  icon: const Icon(Icons.close, size: 20),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.cardBorder),
          Expanded(
            child: items.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'Konuşmaya başladığınızda tüm cümleler hem orijinal dilinde hem de çevrilmiş haliyle burada kaydedilir.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 13,
                          height: 1.5,
                        ),
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(14),
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final entry = items[items.length - 1 - index];
                      final src = LanguageOption.byCode(entry.originalLang);
                      final dst = LanguageOption.byCode(entry.targetLang);
                      final hasDiff = entry.originalText.trim() !=
                          entry.translatedText.trim();

                      return Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceLight.withValues(alpha: 0.75),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.cardBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    entry.speakerName,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.accent,
                                    ),
                                  ),
                                ),
                                Text(
                                  _formatTime(entry.timestamp),
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                InkWell(
                                  borderRadius: BorderRadius.circular(8),
                                  onTap: () =>
                                      meeting.replaySubtitleAudio(entry),
                                  child: const Padding(
                                    padding: EdgeInsets.all(4),
                                    child: Icon(
                                      Icons.volume_up_rounded,
                                      size: 16,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${dst.flag} ',
                                    style: const TextStyle(fontSize: 13.5)),
                                Expanded(
                                  child: Text(
                                    entry.translatedText,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textPrimary,
                                      height: 1.35,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (hasDiff) ...[
                              const SizedBox(height: 5),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('${src.flag} ',
                                      style: const TextStyle(fontSize: 12.5)),
                                  Expanded(
                                    child: Text(
                                      entry.originalText,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        color: AppColors.textSecondary,
                                        height: 1.3,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
