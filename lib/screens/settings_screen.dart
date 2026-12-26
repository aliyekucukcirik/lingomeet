import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/language_option.dart';
import '../services/settings_service.dart';
import '../theme/app_theme.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late TextEditingController _nameController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: context.read<SettingsService>().displayName,
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsService>();

    return Scaffold(
      appBar: AppBar(title: const Text('Ayarlar')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              // Profile
              _SectionCard(
                title: 'Profil',
                icon: Icons.person_rounded,
                children: [
                  TextField(
                    controller: _nameController,
                    onChanged: settings.setDisplayName,
                    decoration: const InputDecoration(
                      labelText: 'Görünecek İsim',
                      prefixIcon: Icon(Icons.badge_outlined),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Language Settings
              _SectionCard(
                title: 'Dil & Çeviri Tercihleri',
                icon: Icons.translate_rounded,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: settings.spokenLang,
                    dropdownColor: AppColors.surfaceLight,
                    decoration: const InputDecoration(
                      labelText: 'Konuştuğun Dil',
                    ),
                    items: LanguageOption.supported
                        .map((l) => DropdownMenuItem(
                              value: l.code,
                              child: Text('${l.flag}  ${l.name} (${l.nativeName})'),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) settings.setSpokenLang(v);
                    },
                  ),
                  const SizedBox(height: 12),
                  Center(
                    child: TextButton.icon(
                      onPressed: settings.swapLanguages,
                      icon: const Icon(Icons.swap_vert_rounded,
                          color: AppColors.accent),
                      label: const Text('Dilleri Yer Değiştir'),
                    ),
                  ),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    initialValue: settings.targetLang,
                    dropdownColor: AppColors.surfaceLight,
                    decoration: const InputDecoration(
                      labelText: 'Altyazı ve Seslendirme (Hedef) Dili',
                    ),
                    items: LanguageOption.supported
                        .map((l) => DropdownMenuItem(
                              value: l.code,
                              child: Text('${l.flag}  ${l.name} (${l.nativeName})'),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) settings.setTargetLang(v);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Dubbing & Subtitles
              _SectionCard(
                title: 'Seslendirme (Dublaj) & Altyazı',
                icon: Icons.record_voice_over_rounded,
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: AppColors.accent,
                    title: const Text('Sesli Çeviri (Dublaj)'),
                    subtitle: const Text(
                      'Açıkken karşı tarafın konuşması seçtiğin dilde seslendirilir. Kapalıyken normal orijinal sesle görüşülür.',
                      style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                    ),
                    value: settings.dubbingEnabled,
                    onChanged: settings.setDubbingEnabled,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Çeviri Seslendirmen Sesi',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<VoiceGender>(
                      segments: const [
                        ButtonSegment<VoiceGender>(
                          value: VoiceGender.female,
                          label: Text('Kadın Sesi'),
                          icon: Icon(Icons.woman_rounded),
                        ),
                        ButtonSegment<VoiceGender>(
                          value: VoiceGender.male,
                          label: Text('Erkek Sesi'),
                          icon: Icon(Icons.man_rounded),
                        ),
                      ],
                      selected: {settings.voiceGender},
                      onSelectionChanged: (set) {
                        settings.setVoiceGender(set.first);
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: AppColors.accent,
                    title: const Text('Canlı Altyazılar'),
                    subtitle: const Text(
                      'Konuşmaları gerçek zamanlı altyazı olarak göster',
                      style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                    ),
                    value: settings.subtitlesEnabled,
                    onChanged: settings.setSubtitlesEnabled,
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: AppColors.accent,
                    title: const Text('Orijinal Metni de Göster'),
                    subtitle: const Text(
                      'Çevirinin altında konuşmacının orijinal cümlesini göster',
                      style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                    ),
                    value: settings.showOriginalSubtitle,
                    onChanged: settings.setShowOriginalSubtitle,
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: AppColors.accent,
                    title: const Text('Sohbet Mesajlarını Otomatik Çevir'),
                    value: settings.autoTranslateChat,
                    onChanged: settings.setAutoTranslateChat,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Text('Seslendirme Hızı',
                          style: TextStyle(fontSize: 13.5)),
                      const Spacer(),
                      Text(
                        '${(settings.ttsRate * 2).toStringAsFixed(1)}x',
                        style: const TextStyle(
                            color: AppColors.accent,
                            fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  Slider(
                    value: settings.ttsRate,
                    min: 0.3,
                    max: 0.8,
                    activeColor: AppColors.accent,
                    onChanged: settings.setTtsRate,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<Widget> children;

  const _SectionCard({
    required this.title,
    required this.icon,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: AppColors.accent, size: 20),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }
}
