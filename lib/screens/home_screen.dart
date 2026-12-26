import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/language_option.dart';
import '../services/meeting_service.dart';
import '../services/settings_service.dart';
import '../theme/app_theme.dart';
import 'lobby_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _codeController = TextEditingController();
  bool _handledInitialLink = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_handledInitialLink || !mounted) return;
      final code = Uri.base.queryParameters['code']?.trim().toUpperCase();
      if (code != null && code.isNotEmpty) {
        _handledInitialLink = true;
        _codeController.text = code;
        _openJoinLobby(code);
      }
    });
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  void _openCreateLobby() {
    final code = MeetingService.generateMeetingCode();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LobbyScreen(meetingCode: code, isHost: true),
      ),
    );
  }

  void _openJoinLobby([String? presetCode]) {
    final code = (presetCode ?? _codeController.text).trim().toUpperCase();
    if (code.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lütfen bir toplantı kodu girin.')),
      );
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LobbyScreen(meetingCode: code, isHost: false),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsService>();
    final spoken = LanguageOption.byCode(settings.spokenLang);
    final target = LanguageOption.byCode(settings.targetLang);

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(-0.7, -0.8),
            radius: 1.4,
            colors: [
              Color(0xFF1A2246),
              AppColors.bgDark,
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: SingleChildScrollView(
                padding:
                    const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Top Bar
                    Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            gradient: AppColors.primaryGradient,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.primary.withValues(alpha: 0.4),
                                blurRadius: 16,
                              ),
                            ],
                          ),
                          child: const Icon(Icons.videocam_rounded,
                              color: Colors.white, size: 24),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'LingoMeet',
                                style: TextStyle(
                                  fontSize: 21,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.5,
                                ),
                              ),
                              Text(
                                'Canlı Çeviri & Seslendirmeli Toplantı',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton.filledTonal(
                          tooltip: 'Ayarlar',
                          style: IconButton.styleFrom(
                            backgroundColor: AppColors.surfaceLight,
                          ),
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const SettingsScreen(),
                              ),
                            );
                          },
                          icon: const Icon(Icons.settings_rounded,
                              color: AppColors.textPrimary),
                        ),
                      ],
                    ),

                    const SizedBox(height: 36),

                    // Hero Heading
                    ShaderMask(
                      shaderCallback: (bounds) =>
                          AppColors.primaryGradient.createShader(bounds),
                      child: const Text(
                        'Dil Sınırı Olmadan\nGörüntülü Görüşün.',
                        style: TextStyle(
                          fontSize: 34,
                          fontWeight: FontWeight.w800,
                          height: 1.15,
                          color: Colors.white,
                          letterSpacing: -0.8,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      '5 kişiye kadar HD görüntülü toplantı yapın. Konuşmalarınız karşı tarafa anlık altyazı ve isteğe bağlı sesli dublaj olarak iletilsin.',
                      style: TextStyle(
                        fontSize: 15,
                        color: AppColors.textSecondary,
                        height: 1.5,
                      ),
                    ),

                    const SizedBox(height: 24),

                    // Quick Language & Dubbing Card
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: AppColors.surfaceGradient,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.cardBorder),
                      ),
                      child: Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.translate_rounded,
                                  color: AppColors.accent, size: 22),
                              const SizedBox(width: 10),
                              Text(
                                '${spoken.flag} ${spoken.name}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700, fontSize: 14),
                              ),
                              IconButton(
                                tooltip: 'Dilleri Değiştir',
                                onPressed: settings.swapLanguages,
                                icon: const Icon(Icons.swap_horiz_rounded,
                                    color: AppColors.accent, size: 20),
                              ),
                              Text(
                                '${target.flag} ${target.name}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700, fontSize: 14),
                              ),
                            ],
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              FilterChip(
                                selected: settings.dubbingEnabled,
                                onSelected: settings.setDubbingEnabled,
                                selectedColor:
                                    AppColors.primary.withValues(alpha: 0.3),
                                checkmarkColor: AppColors.accent,
                                avatar: Icon(
                                  settings.dubbingEnabled
                                      ? Icons.record_voice_over_rounded
                                      : Icons.voice_over_off_rounded,
                                  size: 16,
                                  color: settings.dubbingEnabled
                                      ? AppColors.accent
                                      : AppColors.textMuted,
                                ),
                                label: Text(
                                  settings.dubbingEnabled
                                      ? 'Seslendirme Açık'
                                      : 'Seslendirme Kapalı',
                                  style: const TextStyle(fontSize: 12.5),
                                ),
                              ),
                              const SizedBox(width: 8),
                              TextButton(
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => const SettingsScreen(),
                                    ),
                                  );
                                },
                                child: const Text('Dilleri Değiştir'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 24),

                    // Action Cards: Create vs Join
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final isWide = constraints.maxWidth > 650;
                        final createCard = _CreateMeetingCard(
                          onPressed: _openCreateLobby,
                        );
                        final joinCard = _JoinMeetingCard(
                          controller: _codeController,
                          onJoin: () => _openJoinLobby(),
                        );

                        if (isWide) {
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: createCard),
                              const SizedBox(width: 18),
                              Expanded(child: joinCard),
                            ],
                          );
                        }
                        return Column(
                          children: [
                            createCard,
                            const SizedBox(height: 16),
                            joinCard,
                          ],
                        );
                      },
                    ),

                    // Recent Meeting Codes
                    if (settings.recentCodes.isNotEmpty) ...[
                      const SizedBox(height: 24),
                      const Text(
                        'Son Toplantılar',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: settings.recentCodes
                            .map(
                              (code) => ActionChip(
                                backgroundColor: AppColors.surfaceLight,
                                side: const BorderSide(
                                    color: AppColors.cardBorder),
                                avatar: const Icon(Icons.history_rounded,
                                    size: 16, color: AppColors.accent),
                                label: Text(
                                  code,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 1,
                                  ),
                                ),
                                onPressed: () {
                                  _codeController.text = code;
                                  _openJoinLobby(code);
                                },
                              ),
                            )
                            .toList(),
                      ),
                    ],

                    const SizedBox(height: 28),

                    // Feature Pills
                    const Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        _FeaturePill(
                            icon: Icons.groups_rounded,
                            label: '5 Kişilik Görüntülü Oda'),
                        _FeaturePill(
                            icon: Icons.subtitles_rounded,
                            label: 'Anlık Çeviri & Altyazı'),
                        _FeaturePill(
                            icon: Icons.spatial_audio_off_rounded,
                            label: 'Kadın/Erkek Seslendirme'),
                        _FeaturePill(
                            icon: Icons.edit_note_rounded,
                            label: 'Toplantı Notları'),
                        _FeaturePill(
                            icon: Icons.screen_share_rounded,
                            label: 'Ekran Paylaşımı & Sohbet'),
                        _FeaturePill(
                            icon: Icons.public_rounded,
                            label: '9 Dil Desteği'),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CreateMeetingCard extends StatelessWidget {
  final VoidCallback onPressed;

  const _CreateMeetingCard({required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF282E6B), Color(0xFF141B38)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.5)),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.18),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.video_call_rounded,
                color: AppColors.accent, size: 28),
          ),
          const SizedBox(height: 16),
          const Text(
            'Yeni Toplantı Oluştur',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          const Text(
            'Sistem benzersiz bir toplantı kodu üretir. Kodu 4 arkadaşınızla paylaşıp anında görüşmeye başlayın.',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13.5,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: onPressed,
              icon: const Icon(Icons.add_circle_outline_rounded),
              label: const Text('Toplantı Oluştur'),
            ),
          ),
        ],
      ),
    );
  }
}

class _JoinMeetingCard extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback onJoin;

  const _JoinMeetingCard({
    required this.controller,
    required this.onJoin,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.accent.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.login_rounded,
                color: AppColors.accent, size: 28),
          ),
          const SizedBox(height: 16),
          const Text(
            'Toplantıya Katıl',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          const Text(
            'Toplantı sahibinden aldığınız benzersiz kodu girerek görüşmeye bağlanın.',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13.5,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: controller,
            textCapitalization: TextCapitalization.characters,
            onSubmitted: (_) => onJoin(),
            decoration: const InputDecoration(
              hintText: 'Örn: ABC-123-XYZ',
              prefixIcon: Icon(Icons.key_rounded, color: AppColors.textMuted),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: onJoin,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.accent,
                side: const BorderSide(color: AppColors.accent),
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.arrow_forward_rounded),
              label: const Text(
                'Koda Katıl',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FeaturePill extends StatelessWidget {
  final IconData icon;
  final String label;

  const _FeaturePill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: AppColors.accent),
          const SizedBox(width: 7),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12.5,
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
