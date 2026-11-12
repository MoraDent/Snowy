import 'package:flutter/material.dart';

import '../../core/common_widgets.dart';
import '../../core/theme.dart';
import '../../core/widgets/snowy_button.dart';
import '../../core/widgets/snowy_text_field.dart';
import '../../data/demo_data.dart';

String _patientCountLabel(int count) {
  const arabicDigits = '٠١٢٣٤٥٦٧٨٩';
  final countText = count
      .toString()
      .split('')
      .map((digit) => arabicDigits[int.parse(digit)])
      .join();
  final label = switch (count) {
    1 => 'ملف تجريبي',
    2 => 'ملفان تجريبيان',
    _ => 'ملفات تجريبية',
  };
  return '$countText $label';
}

class PatientsScreen extends StatefulWidget {
  const PatientsScreen({required this.onPatientTap, super.key});

  final ValueChanged<DemoPatient> onPatientTap;

  @override
  State<PatientsScreen> createState() => _PatientsScreenState();
}

class _PatientsScreenState extends State<PatientsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() => _query = '');
  }

  @override
  Widget build(BuildContext context) {
    final results = demoPatients.where((patient) {
      final query = _query.trim().toLowerCase();
      return patient.name.toLowerCase().contains(query) ||
          patient.fileNumber.toLowerCase().contains(query);
    }).toList();

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1040),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 22, 24, 28),
          children: [
            const PageHeader(
              title: 'المرضى',
              subtitle: 'كل الملفات التجريبية في مكان واحد.',
            ),
            const SizedBox(height: 18),
            const DemoBadge(compact: true),
            const SizedBox(height: 18),
            SnowyTextField(
              controller: _searchController,
              textInputAction: TextInputAction.search,
              onFieldSubmitted: (_) => FocusScope.of(context).unfocus(),
              onChanged: (value) => setState(() => _query = value),
              decoration: InputDecoration(
                labelText: 'بحث عن مريض',
                hintText: 'اكتب الاسم أو رقم الملف',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'مسح البحث',
                        onPressed: _clearSearch,
                        icon: const Icon(Icons.close_rounded),
                      ),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(15),
                  borderSide: const BorderSide(color: Color(0xFFE7EEEC)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(15),
                  borderSide: const BorderSide(color: Color(0xFFE7EEEC)),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              _patientCountLabel(results.length),
              style: const TextStyle(color: Color(0xFF71817F)),
            ),
            const SizedBox(height: 8),
            ...results.map(
              (patient) => PatientRow(
                patient: patient,
                onTap: () => widget.onPatientTap(patient),
                outlined: true,
              ),
            ),
            if (results.isEmpty) const _EmptySearchState(),
          ],
        ),
      ),
    );
  }
}

class _EmptySearchState extends StatelessWidget {
  const _EmptySearchState();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        child: Column(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: const BoxDecoration(
                color: Color(0xFFE7F5F2),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.person_search_outlined,
                color: SnowyColors.teal,
                size: 25,
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'ملقيناش نتائج',
              style: TextStyle(
                color: SnowyColors.ink,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 5),
            const Text(
              'جرّب اسم تاني أو رقم ملف مختلف.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFF71817F)),
            ),
          ],
        ),
      ),
    );
  }
}

class PatientProfileScreen extends StatelessWidget {
  const PatientProfileScreen({
    required this.patient,
    required this.onBack,
    super.key,
  });

  final DemoPatient patient;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1120),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 18, 24, 28),
          children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: SnowyButton(
                variant: SnowyButtonVariant.secondary,
                onPressed: onBack,
                icon: const Icon(Icons.arrow_forward_rounded),
                text: 'رجوع للمرضى',
              ),
            ),
            const SizedBox(height: 5),
            const DemoBadge(compact: true),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 29,
                      backgroundColor: patient.color,
                      child: Text(
                        patient.initials,
                        style: const TextStyle(
                          fontSize: 17,
                          color: SnowyColors.ink,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            patient.name,
                            style: const TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w800,
                              color: SnowyColors.ink,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            'رقم الملف ${patient.fileNumber}',
                            style: const TextStyle(color: Color(0xFF748380)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (context, box) {
                final narrow = box.maxWidth < 670;
                final contact = _ProfileInfoCard(patient: patient);
                final treatment = const _TreatmentCard();
                return narrow
                    ? Column(
                        children: [
                          contact,
                          const SizedBox(height: 14),
                          treatment,
                        ],
                      )
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: contact),
                          const SizedBox(width: 14),
                          Expanded(child: treatment),
                        ],
                      );
              },
            ),
            const SizedBox(height: 14),
            const _VisitsCard(),
          ],
        ),
      ),
    );
  }
}

class _ProfileInfoCard extends StatelessWidget {
  const _ProfileInfoCard({required this.patient});

  final DemoPatient patient;

  @override
  Widget build(BuildContext context) {
    return ContentPanel(
      title: 'بيانات الملف',
      child: Column(
        children: [
          _InfoLine(
            icon: Icons.phone_outlined,
            label: 'رقم تواصل تدريبي',
            value: patient.phone,
          ),
          const Divider(height: 1),
          const _InfoLine(
            icon: Icons.location_on_outlined,
            label: 'الفرع',
            value: 'فرع تجريبي',
          ),
          const Divider(height: 1),
          _InfoLine(
            icon: Icons.event_outlined,
            label: 'آخر زيارة',
            value: patient.lastVisit,
          ),
        ],
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 13),
      child: Row(
        children: [
          Icon(icon, size: 19, color: SnowyColors.teal),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(color: Color(0xFF71817F)),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: SnowyColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _TreatmentCard extends StatelessWidget {
  const _TreatmentCard();

  @override
  Widget build(BuildContext context) {
    return const ContentPanel(
      title: 'خطة العلاج',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'متابعة دورية',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: SnowyColors.ink,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'ملخص تدريبي — لا يمثل خطة طبية حقيقية.',
            style: TextStyle(color: Color(0xFF788784), fontSize: 12),
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.all(Radius.circular(8)),
            child: const LinearProgressIndicator(
              value: .6,
              minHeight: 8,
              backgroundColor: Color(0xFFE8EFED),
              color: SnowyColors.teal,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            '٣ من ٥ زيارات تجريبية',
            style: TextStyle(fontSize: 12, color: Color(0xFF71817F)),
          ),
        ],
      ),
    );
  }
}

class _VisitsCard extends StatelessWidget {
  const _VisitsCard();

  @override
  Widget build(BuildContext context) {
    return const ContentPanel(
      title: 'تاريخ الزيارات التجريبي',
      child: Column(
        children: [
          _VisitRow(
            date: '٨ نوفمبر ٢٠٢٦',
            title: 'متابعة دورية',
            branch: 'فرع تجريبي',
          ),
          Divider(height: 1),
          _VisitRow(
            date: '٢١ أكتوبر ٢٠٢٦',
            title: 'فحص أولي',
            branch: 'فرع تجريبي',
          ),
        ],
      ),
    );
  }
}

class _VisitRow extends StatelessWidget {
  const _VisitRow({
    required this.date,
    required this.title,
    required this.branch,
  });

  final String date;
  final String title;
  final String branch;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 13),
      child: Row(
        children: [
          const Icon(Icons.history_rounded, color: SnowyColors.teal),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: SnowyColors.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  branch,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF788784),
                  ),
                ),
              ],
            ),
          ),
          Text(
            date,
            style: const TextStyle(fontSize: 12, color: Color(0xFF71817F)),
          ),
        ],
      ),
    );
  }
}
