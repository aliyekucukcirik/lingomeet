import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:provider/provider.dart';
import '../models/language_option.dart';
import '../services/meeting_service.dart';
import '../services/settings_service.dart';
import '../theme/app_theme.dart';
import 'meeting_screen.dart';

class LobbyScreen extends StatefulWidget {
  final String meetingCode;
  final bool isHost;

  const LobbyScreen({
    super.key,
    required this.meetingCode,
    required this.isHost,
  });

  @override
  State<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends State<LobbyScreen> {
  late TextEditingController _nameController;
  late String _spokenLang;
  late String _targetLang;
  bool _joining = false;

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsService>();
    _nameController = TextEditingController(text: settings.displayName);
    _spokenLang = settings.spokenLang;
    _targetLang = settings.targetLang;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<MeetingService>().initPreview();
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _enter() async {
    if (_joining) return;
    setState(() => _joining = true);

    final settings = context.read<SettingsService>();
    final meeting = context.read<MeetingService>();
    await settings.setDisplayName(_nameController.text);
    await settings.setSpokenLang(_spokenLang);
    await settings.setTargetLang(_targetLang);

    final ok = widget.isHost
        ? await meeting.createMeeting(customCode: widget.meetingCode)
        : await meeting.joinMeeting(widget.meetingCode);

    if (!mounted) return;
    setState(() => _joining = false);

    if (ok) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const MeetingScreen()),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.danger,
          content: Text(
            meeting.errorMessage ?? 'Toplantıya bağlanılamadı.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final meeting = context.watch<MeetingService>();
    final settings = context.watch<SettingsService>();

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && !meeting.isInMeeting) {
          meeting.stopPreview();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.isHost ? 'Toplantı Oluştur' : 'Toplantıya Katıl'),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 920),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final isWide = constraints.maxWidth > 700;
                  final preview = _buildPreviewCard(meeting);
                  final form = _buildFormCard(settings);

                  if (isWide) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 6, child: preview),
                        const SizedBox(width: 22),
                        Expanded(flex: 5, child: form),
                      ],
                    );
                  }
                  return Column(
                    children: [
                      preview,
                      const SizedBox(height: 18),
                      form,
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPreviewCard(MeetingService meeting) {
    final hasVideo =
        meeting.camEnabled && meeting.localRenderer.srcObject != null;

    return Column(
      children: [
        AspectRatio(
          aspectRatio: 16 / 10,
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppColors.cardBorder),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (hasVideo)
                  RTCVideoView(
                    meeting.localRenderer,
                    mirror: true,
                    objectFit:
                        RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                  )
                else
                  const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.videocam_off_rounded,
                            size: 48, color: AppColors.textMuted),
                        SizedBox(height: 10),
                        Text(
                          'Kamera Kapalı',
                          style: TextStyle(color: AppColors.textMuted),
                        ),
                      ],
                    ),
                  ),

                Positioned(
                  bottom: 14,
                  left: 0,
                  right: 0,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _CircleControl(
                        icon: meeting.micEnabled
                            ? Icons.mic_rounded
                            : Icons.mic_off_rounded,
                        active: meeting.micEnabled,
                        onTap: meeting.toggleMic,
                      ),
                      const SizedBox(width: 14),
                      _CircleControl(
                        icon: meeting.camEnabled
                            ? Icons.videocam_rounded
                            : Icons.videocam_off_rounded,
                        active: meeting.camEnabled,
                        onTap: meeting.toggleCamera,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (meeting.errorMessage != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              meeting.errorMessage!,
              style: const TextStyle(color: AppColors.warning, fontSize: 12.5),
            ),
          ),
      ],
    );
  }

  Widget _buildFormCard(SettingsService settings) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.surfaceLight,
              borderRadius: BorderRadius.circular(14),
              border:
                  Border.all(color: AppColors.primary.withValues(alpha: 0.4)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Benzersiz Toplantı Kodu',
                        style:
                            TextStyle(fontSize: 11, color: AppColors.textMuted),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.meetingCode,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.8,
                          color: AppColors.accent,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Kodu Kopyala',
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: widget.meetingCode));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Toplantı kodu kopyalandı!')),
                    );
                  },
                  icon: const Icon(Icons.copy_rounded, color: AppColors.accent),
                ),
                IconButton(
                  tooltip: 'Davet Linkini Kopyala',
                  onPressed: () {
                    final link =
                        MeetingService.buildInviteLink(widget.meetingCode);
                    Clipboard.setData(ClipboardData(text: link));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Doğrudan katılım linki kopyalandı!'),
                      ),
                    );
                  },
                  icon: const Icon(Icons.link_rounded, color: AppColors.accent),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          const Text('Adınız',
              style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
          const SizedBox(height: 6),
          TextField(
            controller: _nameController,
            decoration: const InputDecoration(
              hintText: 'Görüşmede görünecek adınız',
              prefixIcon: Icon(Icons.person_outline_rounded),
            ),
          ),
          const SizedBox(height: 14),

          // Language selectors
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Konuştuğun Dil',
                        style: TextStyle(
                            fontSize: 11.5, color: AppColors.textSecondary)),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      initialValue: _spokenLang,
                      isExpanded: true,
                      dropdownColor: AppColors.surfaceLight,
                      decoration: const InputDecoration(
                        contentPadding:
                            EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                      items: LanguageOption.supported
                          .map((l) => DropdownMenuItem(
                                value: l.code,
                                child: Text('${l.flag} ${l.name}',
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 13)),
                              ))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) {
                          setState(() => _spokenLang = v);
                          settings.setSpokenLang(v);
                        }
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Çeviri / Dublaj Dili',
                        style: TextStyle(
                            fontSize: 11.5, color: AppColors.textSecondary)),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      initialValue: _targetLang,
                      isExpanded: true,
                      dropdownColor: AppColors.surfaceLight,
                      decoration: const InputDecoration(
                        contentPadding:
                            EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                      items: LanguageOption.supported
                          .map((l) => DropdownMenuItem(
                                value: l.code,
                                child: Text('${l.flag} ${l.name}',
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 13)),
                              ))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) {
                          setState(() => _targetLang = v);
                          settings.setTargetLang(v);
                        }
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            activeThumbColor: AppColors.accent,
            title: const Text('Sesli Çeviri (Dublaj)',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
            subtitle: const Text(
              'Kapatırsanız normal orijinal sesle görüşürsünüz',
              style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
            ),
            value: settings.dubbingEnabled,
            onChanged: settings.setDubbingEnabled,
          ),

          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _joining ? null : _enter,
              icon: _joining
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.video_call_rounded),
              label: Text(
                widget.isHost ? 'Toplantıyı Başlat' : 'Toplantıya Katıl',
                style: const TextStyle(fontSize: 16),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CircleControl extends StatelessWidget {
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  const _CircleControl({
    required this.icon,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: active ? AppColors.surfaceLight : AppColors.danger,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Icon(icon, color: Colors.white, size: 22),
        ),
      ),
    );
  }
}
