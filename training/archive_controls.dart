import 'package:flutter/material.dart';
import 'package:snowy_clinic/features/training/domain/training_session.dart';
import 'training_backup.dart';

class ArchiveControls extends StatefulWidget {
  const ArchiveControls(this.archives, this.session, this.english, {super.key});
  final TrainingArchives archives;
  final TrainingSession session;
  final bool english;
  @override
  State<ArchiveControls> createState() => _ArchiveControlsState();
}

class _ArchiveControlsState extends State<ArchiveControls> {
  final snapshot = TextEditingController();
  ArchiveAction? request;
  bool busy = false;
  String message = '';
  String t(String ar, String en) => widget.english ? en : ar;
  @override
  void dispose() {
    snapshot.dispose();
    super.dispose();
  }

  Future<void> run(ArchiveAction op) async {
    if (busy || op != request) return;
    setState(() {
      busy = true;
      request = null;
      message = '';
    });
    try {
      final g = widget.archives.confirm(
        widget.session,
        op,
        snapshot: op == ArchiveAction.restore ? snapshot.text.trim() : null,
      );
      final result = await widget.archives.run(g);
      if (mounted)
        setState(() {
          if (op == ArchiveAction.backup) snapshot.text = result;
          message = op == ArchiveAction.backup
              ? t('اتحفظت نسخة التدريب', 'Training backup saved')
              : '${t("الاستعادة المعزولة اتراجعت في", "Verified isolated restore in")} $result';
        });
    } catch (_) {
      if (mounted)
        setState(
          () => message = t(
            'تعذّر التحقق من النسخة أو التفويض',
            'Backup integrity or authorization check failed',
          ),
        );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ExpansionTile(
    title: Text(t('النسخ والاستعادة للتدريب', 'Training backup and restore')),
    children: [
      TextField(
        controller: snapshot,
        enabled: !busy && request == null,
        decoration: InputDecoration(labelText: t('معرّف النسخة', 'Backup ID')),
      ),
      if (request == null)
        Wrap(
          children: [
            for (final op in ArchiveAction.values)
              TextButton(
                onPressed: busy ? null : () => setState(() => request = op),
                child: Text(
                  op == ArchiveAction.backup
                      ? t('نسخ بيانات التدريب', 'Back up training data')
                      : t('استعادة للتحقق', 'Restore for verification'),
                ),
              ),
          ],
        ),
      if (request case final op?) ...[
        Text(
          op == ArchiveAction.backup
              ? t(
                  'تأكيد نسخ كل قواعد التدريب على الجهاز؟',
                  'Confirm backup of all training stores on this installation?',
                )
              : t(
                  'تأكيد إنشاء نسخة احتياطية حالية ثم استعادة النسخة المطلوبة في مجلد تحقق جديد؟',
                  'Confirm a pre-restore backup and restore the selected snapshot into a new verification directory?',
                ),
        ),
        Wrap(
          children: [
            FilledButton(
              onPressed: () => run(op),
              child: Text(t('تأكيد العملية', 'Confirm operation')),
            ),
            TextButton(
              onPressed: () => setState(() => request = null),
              child: Text(t('رجوع', 'Back')),
            ),
          ],
        ),
      ],
      if (busy) const LinearProgressIndicator(),
      if (message.isNotEmpty) SelectableText(message),
    ],
  );
}
