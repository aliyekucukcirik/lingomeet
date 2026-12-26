import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/language_option.dart';
import '../models/participant.dart';
import '../services/meeting_service.dart';
import '../services/settings_service.dart';
import '../theme/app_theme.dart';
import '../widgets/chat_panel.dart';
import '../widgets/notes_panel.dart';
import '../widgets/participant_tile.dart';
import '../widgets/participants_panel.dart';
import '../widgets/subtitle_overlay.dart';
import '../widgets/transcript_panel.dart';
import '../widgets/translation_quick_sheet.dart';

enum _SidePanel { none, chat, participants, notes, transcript }

class MeetingScreen extends StatefulWidget {
  const MeetingScreen({super.key});

  @override
  State<MeetingScreen> createState() => _MeetingScreenState();
}

class _MeetingScreenState extends State<MeetingScreen> {
  _SidePanel _sidePanel = _SidePanel.none;
  bool _handledHostEnd = false;

  String _formatDuration(Duration d) {
    final mm = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final ss = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (d.inHours > 0) {
      return '${d.inHours.toString().padLeft(2, '0')}:$mm:$ss';
    }
    return '$mm:$ss';
  }

  void _togglePanel(_SidePanel panel) {
    setState(() {
      _sidePanel = _sidePanel == panel ? _SidePanel.none : panel;
    });
  }

  void _openTranslationSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const TranslationQuickSheet(),
    );
  }

  void _showReactionsPicker(MeetingService meeting) {
    const emojis = ['👍', '❤️', '😂', '👏', '🎉', '🔥'];
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: emojis
              .map(
                (e) => InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () {
                    meeting.sendReaction(e);
                    Navigator.pop(context);
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Text(e, style: const TextStyle(fontSize: 30)),
                  ),
                ),
              )
              .toList(),
        ),
      ),
    );
  }

  Future<void> _confirmLeaveOrEnd(MeetingService meeting) async {
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: AppColors.cardBorder),
        ),
        title: Text(
          meeting.isHost ? 'Toplantıyı Sonlandır' : 'Toplantıdan Ayrıl',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        content: Text(
          meeting.isHost
              ? 'Toplantı sahibisiniz. Toplantıyı herkes için sonlandırabilir veya sadece kendiniz ayrılabilirsiniz.'
              : 'Toplantıdan ayrılmak istediğinize emin misiniz?',
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('İptal'),
          ),
          if (meeting.isHost)
            ElevatedButton(
              style:
                  ElevatedButton.styleFrom(backgroundColor: AppColors.danger),
              onPressed: () => Navigator.pop(ctx, 'end_all'),
              child: const Text('Herkes İçin Sonlandır'),
            ),
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx, 'leave'),
            child: const Text('Ayrıl'),
          ),
        ],
      ),
    );

    if (result == 'end_all') {
      await meeting.endMeetingForAll();
      if (mounted) Navigator.pop(context);
    } else if (result == 'leave') {
      await meeting.leaveMeeting();
      if (mounted) Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final meeting = context.watch<MeetingService>();
    final settings = context.watch<SettingsService>();

    if (meeting.meetingEndedByHost && !_handledHostEnd) {
      _handledHostEnd = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            backgroundColor: AppColors.surface,
            title: const Text('Toplantı Sonlandırıldı'),
            content: const Text(
                'Toplantı sahibi görüşmeyi herkes için sonlandırdı.'),
            actions: [
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.pop(context);
                },
                child: const Text('Ana Sayfaya Dön'),
              ),
            ],
          ),
        );
      });
    }

    final spoken = LanguageOption.byCode(settings.spokenLang);
    final target = LanguageOption.byCode(settings.targetLang);
    final isWide = MediaQuery.of(context).size.width > 820;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeaveOrEnd(meeting);
      },
      child: Scaffold(
        backgroundColor: AppColors.bgDark,
        body: SafeArea(
          child: Row(
            children: [
              // Main Meeting Stage
              Expanded(
                child: Stack(
                  children: [
                    Column(
                      children: [
                        _buildTopBar(meeting, spoken, target),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                            child: _buildParticipantGrid(
                              meeting.participants,
                              meeting.screenSharing,
                              meeting.useFrontCamera,
                            ),
                          ),
                        ),
                        _buildBottomControls(meeting, settings),
                      ],
                    ),

                    // Floating Emoji Reactions
                    if (meeting.reactions.isNotEmpty)
                      Positioned(
                        right: 20,
                        bottom: 110,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: meeting.reactions
                              .map(
                                (r) => Container(
                                  margin: const EdgeInsets.only(bottom: 6),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.65),
                                    borderRadius: BorderRadius.circular(24),
                                    border: Border.all(
                                        color: AppColors.cardBorder),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(r.emoji,
                                          style: const TextStyle(fontSize: 20)),
                                      const SizedBox(width: 6),
                                      Text(
                                        r.senderName,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: Colors.white,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                      ),

                    // Live Translated Subtitle Overlay
                    if (settings.subtitlesEnabled &&
                        meeting.activeSubtitle != null)
                      Positioned(
                        left: 16,
                        right: 16,
                        bottom: 92,
                        child: Center(
                          child: SubtitleOverlay(
                            subtitle: meeting.activeSubtitle,
                            showOriginal: settings.showOriginalSubtitle,
                            isSpeakingTts: meeting.isSpeakingTts,
                            dubbingEnabled: settings.dubbingEnabled,
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // Side Panel on Desktop/Tablet
              if (isWide && _sidePanel != _SidePanel.none)
                SizedBox(
                  width: 330,
                  child: _sidePanel == _SidePanel.chat
                      ? ChatPanel(
                          onClose: () =>
                              setState(() => _sidePanel = _SidePanel.none),
                        )
                      : _sidePanel == _SidePanel.notes
                          ? NotesPanel(
                              onClose: () =>
                                  setState(() => _sidePanel = _SidePanel.none),
                            )
                          : _sidePanel == _SidePanel.transcript
                              ? TranscriptPanel(
                                  onClose: () => setState(
                                      () => _sidePanel = _SidePanel.none),
                                )
                              : ParticipantsPanel(
                                  onClose: () => setState(
                                      () => _sidePanel = _SidePanel.none),
                                ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar(
    MeetingService meeting,
    LanguageOption spoken,
    LanguageOption target,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
      child: Row(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () {
              if (meeting.meetingCode == null) return;
              Clipboard.setData(ClipboardData(text: meeting.meetingCode!));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Toplantı kodu kopyalandı!'),
                  duration: Duration(seconds: 2),
                ),
              );
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: AppColors.success,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    meeting.meetingCode ?? '---',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(Icons.copy_rounded,
                      size: 14, color: AppColors.textMuted),
                  const SizedBox(width: 10),
                  Text(
                    _formatDuration(meeting.elapsed),
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(width: 6),

          // Davet linkini tek tıkla kopyala
          Tooltip(
            message: 'Davet Linkini Kopyala',
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () {
                if (meeting.meetingCode == null) return;
                final link =
                    MeetingService.buildInviteLink(meeting.meetingCode!);
                Clipboard.setData(ClipboardData(text: link));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Doğrudan katılım linki kopyalandı!'),
                    duration: Duration(seconds: 2),
                  ),
                );
              },
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.cardBorder),
                ),
                child: const Icon(Icons.link_rounded,
                    size: 17, color: AppColors.accent),
              ),
            ),
          ),

          const Spacer(),

          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: _openTranslationSheet,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.5),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${spoken.flag} → ${target.flag}',
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    meeting.isListeningStt
                        ? Icons.graphic_eq_rounded
                        : Icons.translate_rounded,
                    size: 16,
                    color: meeting.isListeningStt
                        ? AppColors.accent
                        : AppColors.textSecondary,
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(width: 8),

          IconButton(
            tooltip: 'Kamerayı Çevir',
            onPressed: meeting.switchCamera,
            icon: const Icon(Icons.cameraswitch_rounded, size: 20),
          ),
        ],
      ),
    );
  }

  Widget _buildParticipantGrid(
    List<Participant> list,
    bool localScreenSharing,
    bool useFrontCamera,
  ) {
    if (list.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final count = list.length;
        final isWide = constraints.maxWidth > 680;

        if (count == 1) {
          return ParticipantTile(
            participant: list.first,
            isScreenSharing: localScreenSharing,
            mirrorLocal: useFrontCamera,
          );
        }

        if (count == 2) {
          return isWide
              ? Row(
                  children: [
                    Expanded(
                      child: ParticipantTile(
                        participant: list[0],
                        isScreenSharing:
                            list[0].isLocal && localScreenSharing,
                        mirrorLocal: useFrontCamera,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ParticipantTile(
                        participant: list[1],
                        isScreenSharing:
                            list[1].isLocal && localScreenSharing,
                        mirrorLocal: useFrontCamera,
                      ),
                    ),
                  ],
                )
              : Column(
                  children: [
                    Expanded(
                      child: ParticipantTile(
                        participant: list[0],
                        isScreenSharing:
                            list[0].isLocal && localScreenSharing,
                        mirrorLocal: useFrontCamera,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: ParticipantTile(
                        participant: list[1],
                        isScreenSharing:
                            list[1].isLocal && localScreenSharing,
                        mirrorLocal: useFrontCamera,
                      ),
                    ),
                  ],
                );
        }

        final crossAxisCount = isWide ? (count <= 4 ? 2 : 3) : 2;
        return GridView.builder(
          itemCount: count,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: isWide ? 1.45 : 0.85,
          ),
          itemBuilder: (_, index) {
            final p = list[index];
            return ParticipantTile(
              participant: p,
              isScreenSharing: p.isLocal && localScreenSharing,
              mirrorLocal: useFrontCamera,
            );
          },
        );
      },
    );
  }

  Widget _buildBottomControls(
    MeetingService meeting,
    SettingsService settings,
  ) {
    final isWide = MediaQuery.of(context).size.width > 820;

    void openOrToggle(_SidePanel panel) {
      if (isWide) {
        _togglePanel(panel);
      } else {
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (_) => SizedBox(
            height: MediaQuery.of(context).size.height * 0.72,
            child: ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(24)),
              child: panel == _SidePanel.chat
                  ? ChatPanel(onClose: () => Navigator.pop(context))
                  : panel == _SidePanel.notes
                      ? NotesPanel(onClose: () => Navigator.pop(context))
                      : panel == _SidePanel.transcript
                          ? TranscriptPanel(
                              onClose: () => Navigator.pop(context))
                          : ParticipantsPanel(
                              onClose: () => Navigator.pop(context)),
            ),
          ),
        );
      }
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.cardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _DockButton(
              icon: meeting.micEnabled
                  ? Icons.mic_rounded
                  : Icons.mic_off_rounded,
              label: meeting.micEnabled ? 'Mikrofon' : 'Sessiz',
              active: meeting.micEnabled,
              dangerWhenInactive: true,
              onTap: meeting.toggleMic,
            ),
            _DockButton(
              icon: meeting.camEnabled
                  ? Icons.videocam_rounded
                  : Icons.videocam_off_rounded,
              label: meeting.camEnabled ? 'Kamera' : 'Kapalı',
              active: meeting.camEnabled,
              dangerWhenInactive: true,
              onTap: meeting.toggleCamera,
            ),
            _DockButton(
              icon: settings.dubbingEnabled
                  ? Icons.record_voice_over_rounded
                  : Icons.voice_over_off_rounded,
              label: settings.dubbingEnabled ? 'Dublaj Açık' : 'Dublaj Yok',
              active: settings.dubbingEnabled,
              highlightColor: AppColors.accent,
              onTap: meeting.toggleDubbing,
            ),
            _DockButton(
              icon: Icons.translate_rounded,
              label: 'Çeviri',
              active: meeting.liveTranslationActive,
              highlightColor: AppColors.primaryLight,
              onTap: _openTranslationSheet,
            ),
            _DockButton(
              icon: meeting.screenSharing
                  ? Icons.stop_screen_share_rounded
                  : Icons.screen_share_rounded,
              label: meeting.screenSharing ? 'Durdur' : 'Ekran',
              active: meeting.screenSharing,
              highlightColor: AppColors.success,
              onTap: meeting.toggleScreenShare,
            ),
            _DockButton(
              icon: Icons.back_hand_rounded,
              label: 'El Kaldır',
              active: meeting.handRaised,
              highlightColor: AppColors.warning,
              onTap: meeting.toggleHandRaise,
            ),
            _DockButton(
              icon: Icons.emoji_emotions_outlined,
              label: 'Tepki',
              active: false,
              onTap: () => _showReactionsPicker(meeting),
            ),
            _DockButton(
              icon: Icons.chat_bubble_outline_rounded,
              label: 'Sohbet',
              badge: meeting.messages.isNotEmpty
                  ? '${meeting.messages.length}'
                  : null,
              active: _sidePanel == _SidePanel.chat,
              highlightColor: AppColors.accent,
              onTap: () => openOrToggle(_SidePanel.chat),
            ),
            _DockButton(
              icon: Icons.subtitles_outlined,
              label: 'Döküm',
              badge: meeting.subtitles.isNotEmpty
                  ? '${meeting.subtitles.length}'
                  : null,
              active: _sidePanel == _SidePanel.transcript,
              highlightColor: AppColors.accent,
              onTap: () => openOrToggle(_SidePanel.transcript),
            ),
            _DockButton(
              icon: Icons.edit_note_rounded,
              label: 'Notlar',
              active: _sidePanel == _SidePanel.notes,
              highlightColor: AppColors.accent,
              onTap: () => openOrToggle(_SidePanel.notes),
            ),
            _DockButton(
              icon: Icons.people_outline_rounded,
              label: 'Kişiler',
              badge: '${meeting.participants.length}',
              active: _sidePanel == _SidePanel.participants,
              highlightColor: AppColors.accent,
              onTap: () => openOrToggle(_SidePanel.participants),
            ),
            const SizedBox(width: 6),
            Material(
              color: AppColors.danger,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => _confirmLeaveOrEnd(meeting),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.call_end_rounded,
                          color: Colors.white, size: 22),
                      if (meeting.isHost) ...[
                        const SizedBox(width: 6),
                        const Text(
                          'Bitir',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DockButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final bool dangerWhenInactive;
  final Color? highlightColor;
  final String? badge;
  final VoidCallback onTap;

  const _DockButton({
    required this.icon,
    required this.label,
    required this.active,
    this.dangerWhenInactive = false,
    this.highlightColor,
    this.badge,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = !active && dangerWhenInactive
        ? AppColors.danger.withValues(alpha: 0.22)
        : (active && highlightColor != null
            ? highlightColor!.withValues(alpha: 0.2)
            : AppColors.surfaceLight);

    final fgColor = !active && dangerWhenInactive
        ? AppColors.danger
        : (active && highlightColor != null ? highlightColor! : Colors.white);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, color: fgColor, size: 20),
                  const SizedBox(height: 3),
                  Text(
                    label,
                    style: TextStyle(
                      color: fgColor,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              if (badge != null)
                Positioned(
                  right: -6,
                  top: -6,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      badge!,
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
