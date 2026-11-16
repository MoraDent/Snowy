import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/common_widgets.dart';
import '../training/training_session_controls.dart';
import 'domain/administrative_profile_repository.dart';
import 'cubit/administrative_profile_cubit.dart';

class AdministrativeProfileScreen extends StatelessWidget {
  const AdministrativeProfileScreen({
    required this.repository,
    required this.reference,
    super.key,
  });
  final AdministrativeProfileRepository repository;
  final String reference;
  @override
  Widget build(BuildContext context) => BlocProvider(
    key: ValueKey((repository, reference)),
    create: (_) => AdministrativeProfileCubit(repository)..load(reference),
    child: Scaffold(
      appBar: AppBar(title: const Text('الملف الإداري المحدود')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const Text(
                  'تدريب فقط — صلاحية قراءة إدارية مستقلة',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const Text('تغطية الجهاز المحلي فقط — LOCAL COVERAGE ONLY'),
                const Text(
                  'اختيار نتيجة ليس تأكيد هوية أو إذن فتح ملف. المراجعة لا تمنح صلاحية قراءة أو وصولًا طبيًا/ماليًا. لا توجد مصادقة إنتاجية أو هوية مقبولة مركزيًا.',
                ),
                TrainingSessionControls(repository),
                const SizedBox(height: 20),
                BlocBuilder<
                  AdministrativeProfileCubit,
                  AdministrativeProfileState
                >(
                  builder: (context, state) {
                    switch (state.phase) {
                      case AdministrativeProfilePhase.loading:
                        return const DataStateView(
                          message: 'جاري التحقق من صلاحية القراءة وسياق الهوية',
                          loading: true,
                        );
                      case AdministrativeProfilePhase.permissionDenied:
                        return const DataStateView(
                          message:
                              'الوصول الإداري غير مسموح لهذه الشخصية التدريبية. لم يتم عرض بيانات المريض.',
                        );
                      case AdministrativeProfilePhase.notFound:
                        return const DataStateView(
                          message:
                              'الملف غير موجود ضمن نطاق البيانات الصناعية المسموح. الوجود في الفروع الأخرى غير معروف.',
                        );
                      case AdministrativeProfilePhase.identityUnresolved:
                        return const DataStateView(
                          message:
                              'الهوية غير مؤكدة — سياق هوية التدريب غير مستوفى. اختيار نتيجة أو مراجعة طلب لا يكفيان لعرض الملف.',
                        );
                      case AdministrativeProfilePhase.contextUnavailable:
                        return DataStateView(
                          onRetry: () => context
                              .read<AdministrativeProfileCubit>()
                              .load(reference),
                          message:
                              'سياق التدريب غير متاح أو تغيّر. ارجع لاختيار سياق مسموح؛ لم يتم عرض بيانات المريض.',
                        );
                      case AdministrativeProfilePhase.error:
                        return DataStateView(
                          message:
                              'تعذّر إكمال القراءة الإدارية. لم يتم الاحتفاظ ببيانات سابقة.',
                          onRetry: () => context
                              .read<AdministrativeProfileCubit>()
                              .load(reference),
                        );
                      case AdministrativeProfilePhase.ready:
                        final profile = state.profile!;
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  profile.name,
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                                const SizedBox(height: 12),
                                Text('رقم المرجع المحلي: ${profile.reference}'),
                                Text(
                                  'سنة الميلاد: ${profile.birthYear ?? 'غير متاحة'}',
                                ),
                                Text(
                                  'آخر ٤ أرقام تليفون: ${profile.phoneLastFour ?? 'غير متاحة'}',
                                ),
                                const SizedBox(height: 16),
                                const Text(
                                  'سياق هوية صناعي مستوفى من تسجيل محلي محفوظ — ليس تحقق هوية حقيقيًا أو قبولًا مركزيًا.',
                                ),
                                const Text(
                                  'القراءة الإدارية فقط متاحة. المعلومات الطبية والمالية والزيارات وخطط العلاج غير متاحة عبر هذا المسار.',
                                ),
                              ],
                            ),
                          ),
                        );
                    }
                  },
                ),

                const SizedBox(height: 20),
                const Text(
                  'غير متاح: تعديل أو ربط أو دمج هوية، ربط سجل طوارئ، تصدير أو طباعة أو وصول طبي/مالي.',
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  child: const Text('رجوع للبحث'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
