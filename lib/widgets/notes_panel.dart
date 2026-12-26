import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../services/meeting_service.dart';
import '../services/settings_service.dart';
import '../theme/app_theme.dart';

class NotesPanel extends StatefulWidget {
  final VoidCallback onClose;

  const NotesPanel({super.key, required this.onClose});

  @override
  State<NotesPanel> createState() => _NotesPanelState();
}

class _NotesPanelState extends State<NotesPanel> {
  late TextEditingController _controller;
  String _meetingCode = 'default';

  @override
  void initState() {
    super.initState();
    final meeting = context.read<MeetingService>();
    final settings = context.read<SettingsService>();
    _meetingCode = meeting.meetingCode ?? 'default';
    _controller = TextEditingController(
      text: settings.loadMeetingNotes(_meetingCode),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save(String text) {
    context.read<SettingsService>().saveMeetingNotes(_meetingCode, text);
  }

  void _insertTimestamp() {
    final now = DateTime.now();
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    final prefix = _controller.text.isEmpty || _controller.text.endsWith('\n')
        ? ''
        : '\n';
    final next = '${_controller.text}$prefix[$hh:$mm] ';
    _controller.text = next;
    _controller.selection = TextSelection.collapsed(offset: next.length);
    _save(next);
  }

  void _appendLatestSubtitle(MeetingService meeting) {
    final sub = meeting.activeSubtitle ??
        (meeting.subtitles.isNotEmpty ? meeting.subtitles.last : null);
    if (sub == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Henüz eklenecek bir altyazı yok.')),
      );
      return;
    }
    final prefix = _controller.text.isEmpty || _controller.text.endsWith('\n')
        ? ''
        : '\n';
    final line = '${sub.speakerName}: ${sub.translatedText}\n';
    final next = '${_controller.text}$prefix$line';
    _controller.text = next;
    _controller.selection = TextSelection.collapsed(offset: next.length);
    _save(next);
  }

  @override
  Widget build(BuildContext context) {
    final meeting = context.watch<MeetingService>();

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
                const Icon(Icons.edit_note_rounded,
                    color: AppColors.accent, size: 22),
                const SizedBox(width: 8),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Toplantı Notları',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      Text(
                        'Otomatik kaydedilir',
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Notları Kopyala',
                  onPressed: () {
                    if (_controller.text.trim().isEmpty) return;
                    Clipboard.setData(ClipboardData(text: _controller.text));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Notlar kopyalandı!')),
                    );
                  },
                  icon: const Icon(Icons.copy_rounded, size: 18),
                ),
                IconButton(
                  onPressed: widget.onClose,
                  icon: const Icon(Icons.close, size: 20),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.cardBorder),

          // Quick action chips
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                ActionChip(
                  backgroundColor: AppColors.surfaceLight,
                  side: const BorderSide(color: AppColors.cardBorder),
                  avatar: const Icon(Icons.schedule_rounded,
                      size: 15, color: AppColors.accent),
                  label: const Text('Saat Ekle', style: TextStyle(fontSize: 12)),
                  onPressed: _insertTimestamp,
                ),
                ActionChip(
                  backgroundColor: AppColors.surfaceLight,
                  side: const BorderSide(color: AppColors.cardBorder),
                  avatar: const Icon(Icons.subtitles_rounded,
                      size: 15, color: AppColors.accent),
                  label: const Text('Son Altyazıyı Ekle',
                      style: TextStyle(fontSize: 12)),
                  onPressed: () => _appendLatestSubtitle(meeting),
                ),
              ],
            ),
          ),

          // Note Editor
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
                controller: _controller,
                maxLines: null,
                expands: true,
                textAlignVertical: TextAlignVertical.top,
                onChanged: _save,
                style: const TextStyle(fontSize: 14, height: 1.5),
                decoration: const InputDecoration(
                  hintText:
                      'Toplantı sırasında önemli notlarını buraya yaz...\n\nÖrn:\n- Proje teslim tarihi\n- Alınan kararlar',
                  alignLabelWithHint: true,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
