import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/common_widgets.dart';
import '../../core/theme.dart';
import '../appointments/appointment_repository.dart';
import '../appointments/appointment_screen.dart';
import 'cubit/training_cubit.dart';
import 'domain/training_repository.dart';

class DailyTrainingSearch extends StatelessWidget {
  const DailyTrainingSearch({
    required this.repository,
    required this.english,
    this.appointments,
    super.key,
  });

  final TrainingRepository repository;
  final bool english;
  final AppointmentRepository? appointments;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => CandidateSearchCubit(repository)..search(''),
    child: _DailySearchContent(english: english, appointments: appointments),
  );
}

class _DailySearchContent extends StatefulWidget {
  const _DailySearchContent({required this.english, this.appointments});

  final bool english;
  final AppointmentRepository? appointments;

  @override
  State<_DailySearchContent> createState() => _DailySearchContentState();
}

class _DailySearchContentState extends State<_DailySearchContent> {
  final _query = TextEditingController();

  String _t(String ar, String en) => widget.english ? en : ar;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final search = context.read<CandidateSearchCubit>();
    return Scaffold(
      appBar: AppBar(title: Text(_t('بحث محلي محدود', 'Limited local search'))),
      body: BlocBuilder<CandidateSearchCubit, CandidateState>(
        builder: (context, state) => Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: ListView(
              padding: const EdgeInsets.all(SnowyUi.spaceLarge),
              children: [
                Text(
                  _t(
                    'بيانات تدريب صناعية على الجهاز المحلي.',
                    'Synthetic training data on this device.',
                  ),
                ),
                const SizedBox(height: SnowyUi.spaceMedium),
                SnowyTextField(
                  controller: _query,
                  label: _t('بحث عن تطابق محتمل', 'Find potential matches'),
                  hint: _t(
                    'الاسم أو رقم الملف أو التليفون',
                    'Name, file reference or phone',
                  ),
                  prefixIcon: const Icon(Icons.search),
                  onChanged: search.search,
                ),
                const SizedBox(height: SnowyUi.spaceMedium),
                if (state.status == CandidateStatus.loading)
                  DataStateView(
                    message: _t('جاري البحث', 'Searching'),
                    loading: true,
                  ),
                if (state.status == CandidateStatus.restricted ||
                    state.status == CandidateStatus.error)
                  Column(
                    children: [
                      Text(
                        _t(
                          'نتائج البحث غير متاحة في السياق الحالي.',
                          'Search results are unavailable in the current context.',
                        ),
                      ),
                      TextButton(
                        onPressed: () => search.search(_query.text),
                        child: Text(_t('إعادة المحاولة', 'Retry')),
                      ),
                    ],
                  ),
                if (state.status == CandidateStatus.ready &&
                    state.results.isEmpty)
                  Text(
                    _t(
                      'لا توجد نتائج على الجهاز الحالي.',
                      'No results on this device.',
                    ),
                  ),
                if (state.selected != null)
                  Row(
                    children: [
                      BackButton(onPressed: () => search.search(_query.text)),
                      Expanded(
                        child: Text(
                          _t('بطاقة المريض المحدودة', 'Limited patient card'),
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                    ],
                  ),
                for (final candidate
                    in state.selected == null
                        ? state.results
                        : [state.selected!])
                  Card(
                    child: ListTile(
                      onTap: state.selected == null
                          ? () => search.choose(candidate)
                          : null,
                      title: Text(candidate.name),
                      subtitle: Text(
                        [
                          candidate.reference,
                          if (candidate.birthYear != null)
                            _t('سنة الميلاد', 'Birth year') +
                                ' ${candidate.birthYear}',
                          if (candidate.phoneLastFour != null)
                            _t('آخر أربعة أرقام', 'Last four digits') +
                                ' ${candidate.phoneLastFour}',
                        ].join(' · '),
                      ),
                      trailing: widget.appointments?.canBook == true
                          ? IconButton(
                              tooltip: _t(
                                'طلب حجز - فحص أهلية مستقل',
                                'Request booking – separate eligibility check',
                              ),
                              icon: const Icon(Icons.event_available_outlined),
                              onPressed: () {
                                final appointments = widget.appointments;
                                if (appointments?.canBook != true) return;
                                Navigator.of(context).push<void>(
                                  MaterialPageRoute(
                                    builder: (_) => AppointmentScreen(
                                      repository: appointments!,
                                      reference: candidate.reference,
                                      dailyTraining: true,
                                    ),
                                  ),
                                );
                              },
                            )
                          : null,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
