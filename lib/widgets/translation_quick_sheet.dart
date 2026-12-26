import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/language_option.dart';
import '../services/meeting_service.dart';
import '../services/settings_service.dart';
import '../theme/app_theme.dart';

class TranslationQuickSheet extends StatefulWidget {
  const TranslationQuickSheet({super.key});

  @override
  State<TranslationQuickSheet> createState() => _TranslationQuickSheetState();
}

class _TranslationQuickSheetState extends State<TranslationQuickSheet> {
  final _testController = TextEditingController();

  @override
  void dispose() {
    _testController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final meeting = context.watch<MeetingService>();
    final settings = context.watch<SettingsService>();

    return Container(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        border: Border(top: BorderSide(color: AppColors.cardBorder)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.cardBorder,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Row(
              children: [
                Icon(Icons.translate_rounded, color: AppColors.accent),
                SizedBox(width: 10),
                Text(
                  'Canlı Çeviri & Seslendirme',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 18),

            // Language pickers row
            Row(
              children: [
                Expanded(
                  child: _LanguageDropdown(
                    label: 'Konuştuğun Dil',
                    value: settings.spokenLang,
                    onChanged: (val) {
                      if (val != null) {
                        meeting.updateLanguagesInMeeting(spokenLang: val);
                      }
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 18, left: 6, right: 6),
                  child: IconButton(
                    tooltip: 'Dilleri Değiştir',
                    onPressed: () async {
                      final oldSpoken = settings.spokenLang;
                      final oldTarget = settings.targetLang;
                      await meeting.updateLanguagesInMeeting(
                        spokenLang: oldTarget,
                        targetLang: oldSpoken,
                      );
                    },
                    icon: const Icon(Icons.swap_horiz_rounded,
                        color: AppColors.accent),
                  ),
                ),
                Expanded(
                  child: _LanguageDropdown(
                    label: 'Altyazı & Seslendirme Dili',
                    value: settings.targetLang,
                    onChanged: (val) {
                      if (val != null) {
                        meeting.updateLanguagesInMeeting(targetLang: val);
                      }
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeThumbColor: AppColors.accent,
              title: const Text('Sesli Çeviri (Dublaj)',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              subtitle: const Text(
                'Kapalıyken normal orijinal sesle konuşulur',
                style: TextStyle(color: AppColors.textMuted, fontSize: 12),
              ),
              value: settings.dubbingEnabled,
              onChanged: (_) => meeting.toggleDubbing(),
            ),
            const SizedBox(height: 6),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<VoiceGender>(
                segments: const [
                  ButtonSegment<VoiceGender>(
                    value: VoiceGender.female,
                    label: Text('Kadın Sesi'),
                    icon: Icon(Icons.woman_rounded, size: 18),
                  ),
                  ButtonSegment<VoiceGender>(
                    value: VoiceGender.male,
                    label: Text('Erkek Sesi'),
                    icon: Icon(Icons.man_rounded, size: 18),
                  ),
                ],
                selected: {settings.voiceGender},
                onSelectionChanged: (set) {
                  settings.setVoiceGender(set.first);
                },
              ),
            ),
            const SizedBox(height: 6),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeThumbColor: AppColors.accent,
              title: const Text('Canlı Altyazılar',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              subtitle: const Text(
                'Konuşulanları hedef dilde ekranda göster',
                style: TextStyle(color: AppColors.textMuted, fontSize: 12),
              ),
              value: settings.subtitlesEnabled,
              onChanged: (v) => settings.setSubtitlesEnabled(v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeThumbColor: AppColors.accent,
              title: const Text('Mikrofon Dinleme (STT)',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(
                meeting.isListeningStt
                    ? 'Aktif olarak konuşmanızı dinliyor...'
                    : 'Konuşma tanıma beklemede',
                style: TextStyle(
                  color: meeting.isListeningStt
                      ? AppColors.success
                      : AppColors.textMuted,
                  fontSize: 12,
                ),
              ),
              value: meeting.liveTranslationActive,
              onChanged: (_) => meeting.toggleLiveTranslation(),
            ),

            const Divider(color: AppColors.cardBorder, height: 24),

            const Text(
              'Hızlı Çeviri & Seslendirme Testi',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _testController,
                    decoration: const InputDecoration(
                      hintText: 'Örn: Merhaba, toplantıya hoş geldiniz!',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () {
                    final txt = _testController.text.trim();
                    if (txt.isEmpty) return;
                    meeting.simulateTranslatedSpeech(text: txt);
                    _testController.clear();
                    Navigator.pop(context);
                  },
                  child: const Text('Çevir'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LanguageDropdown extends StatelessWidget {
  final String label;
  final String value;
  final ValueChanged<String?> onChanged;

  const _LanguageDropdown({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
        ),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          initialValue: value,
          isExpanded: true,
          dropdownColor: AppColors.surfaceLight,
          decoration: const InputDecoration(
            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          ),
          items: LanguageOption.supported
              .map(
                (lang) => DropdownMenuItem(
                  value: lang.code,
                  child: Text(
                    '${lang.flag} ${lang.name}',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13.5),
                  ),
                ),
              )
              .toList(),
          onChanged: onChanged,
        ),
      ],
    );
  }
}
