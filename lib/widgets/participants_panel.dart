import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/language_option.dart';
import '../services/meeting_service.dart';
import '../theme/app_theme.dart';

class ParticipantsPanel extends StatelessWidget {
  final VoidCallback onClose;

  const ParticipantsPanel({super.key, required this.onClose});

  @override
  Widget build(BuildContext context) {
    final meeting = context.watch<MeetingService>();
    final participants = meeting.participants;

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
                const Icon(Icons.people_outline,
                    color: AppColors.accent, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Katılımcılar (${participants.length}/${MeetingService.maxParticipants})',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: onClose,
                  icon: const Icon(Icons.close, size: 20),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.cardBorder),

          // Invite Code Box
          if (meeting.meetingCode != null)
            Padding(
              padding: const EdgeInsets.all(14),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surfaceLight,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.cardBorder),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Toplantı Kodu',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.textMuted,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            meeting.meetingCode!,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.5,
                              color: AppColors.accent,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Kodu Kopyala',
                      onPressed: () {
                        Clipboard.setData(
                          ClipboardData(text: meeting.meetingCode!),
                        );
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Toplantı kodu kopyalandı!'),
                            duration: Duration(seconds: 2),
                          ),
                        );
                      },
                      icon: const Icon(Icons.copy_rounded, size: 18),
                    ),
                    IconButton(
                      tooltip: 'Davet Linkini Kopyala',
                      onPressed: () {
                        final link = MeetingService.buildInviteLink(
                            meeting.meetingCode!);
                        Clipboard.setData(ClipboardData(text: link));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content:
                                Text('Doğrudan katılım linki kopyalandı!'),
                            duration: Duration(seconds: 2),
                          ),
                        );
                      },
                      icon: const Icon(Icons.link_rounded,
                          size: 18, color: AppColors.accent),
                    ),
                  ],
                ),
              ),
            ),

          // Participant List
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              itemCount: participants.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final p = participants[index];
                final lang = LanguageOption.byCode(p.spokenLang);
                return Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceLight.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: AppColors.primary,
                        child: Text(
                          p.initials,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    p.isLocal ? '${p.name} (Sen)' : p.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                ),
                                if (p.isHost) ...[
                                  const SizedBox(width: 6),
                                  const Icon(Icons.workspace_premium,
                                      size: 14, color: Colors.amber),
                                ],
                              ],
                            ),
                            Text(
                              '${lang.flag} ${lang.name}',
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (p.handRaised)
                        const Padding(
                          padding: EdgeInsets.only(right: 6),
                          child: Text('✋', style: TextStyle(fontSize: 15)),
                        ),
                      Icon(
                        p.micEnabled ? Icons.mic : Icons.mic_off,
                        size: 17,
                        color: p.micEnabled
                            ? AppColors.success
                            : AppColors.danger,
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        p.camEnabled ? Icons.videocam : Icons.videocam_off,
                        size: 17,
                        color: p.camEnabled
                            ? AppColors.textSecondary
                            : AppColors.danger,
                      ),
                    ],
                  ),
                );
              },
            ),
          ),

          // Demo Mode helper button to preview 5-person grid
          if (meeting.isDemoMode &&
              participants.length < MeetingService.maxParticipants)
            Padding(
              padding: const EdgeInsets.all(14),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: meeting.addDemoParticipant,
                  icon: const Icon(Icons.person_add_alt_1, size: 18),
                  label: const Text('Demo Katılımcı Ekle (Test)'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.accent,
                    side: const BorderSide(color: AppColors.accent),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
