import 'package:flutter/material.dart';
import 'domain/training_session.dart';

TrainingSession? trainingSessionOf(Object source) =>
    source is TrainingSessionSource ? source.trainingSession : null;

class TrainingSessionControls extends StatelessWidget {
  const TrainingSessionControls(this.source, {super.key});
  final Object source;
  @override
  Widget build(BuildContext context) {
    final session = trainingSessionOf(source);
    if (session == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'TRAINING ONLY — التحكم ده لمحاكاة الصلاحيات والسياق؛ مش تسجيل دخول إنتاجي.',
          ),
          Text(
            'السياق الحالي: ${session.organizationId} / ${session.branchId} — الجلسة ${session.valid ? 'متاحة' : 'غير صالحة'}',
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
                  child: const Text('سحب صلاحية القراءة الإدارية الآن'),
                ),
              OutlinedButton(
                onPressed: !session.valid
                    ? null
                    : session.contextValid
                    ? session.loseContext
                    : session.restoreOriginalContext,
                child: Text(
                  session.contextValid
                      ? 'محاكاة تغيير/فقد سياق الفرع'
                      : 'استعادة سياق فرع التدريب الأصلي',
                ),
              ),
              OutlinedButton(
                onPressed: session.valid
                    ? session.invalidateAuthorization
                    : null,
                child: const Text('إبطال جلسة التدريب'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
