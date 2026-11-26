import 'package:flutter/material.dart';
import 'domain/training_session.dart';

TrainingSession? trainingSessionOf(Object source) =>
    source is TrainingSessionSource ? source.trainingSession : null;

class TrainingSessionControls extends StatelessWidget {
  const TrainingSessionControls(this.source, {this.english = false, super.key});
  final Object source;
  final bool english;
  @override
  Widget build(BuildContext context) {
    final session = trainingSessionOf(source);
    if (session == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            english
                ? 'Training controls simulate permissions and branch context.'
                : 'التحكم ده لمحاكاة صلاحيات وسياق التدريب؛ مش تسجيل دخول إنتاجي.',
          ),
          Text(
            english
                ? 'Session: ${session.valid ? 'active' : 'invalid'} · Context: ${session.contextValid ? 'available' : 'unavailable'}'
                : 'السياق الحالي: ${session.organizationId} / ${session.branchId} — الجلسة ${session.valid ? 'متاحة' : 'غير صالحة'}',
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (session.actorId == 'admin-reader')
                OutlinedButton(
                  onPressed: session.administrativeRead
                      ? session.revokeAdministrativeRead
                      : null,
                  child: Text(
                    english
                        ? 'Revoke administrative read'
                        : 'سحب صلاحية القراءة الإدارية الآن',
                  ),
                ),
              OutlinedButton(
                onPressed: !session.valid
                    ? null
                    : session.contextValid
                    ? session.loseContext
                    : session.restoreOriginalContext,
                child: Text(
                  english
                      ? (session.contextValid
                            ? 'Simulate branch context loss'
                            : 'Restore training branch context')
                      : session.contextValid
                      ? 'محاكاة تغيير/فقد سياق الفرع'
                      : 'استعادة سياق فرع التدريب الأصلي',
                ),
              ),
              OutlinedButton(
                onPressed: session.valid
                    ? session.invalidateAuthorization
                    : null,
                child: Text(
                  english
                      ? 'Invalidate training session'
                      : 'إبطال جلسة التدريب',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
