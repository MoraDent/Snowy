import 'package:flutter/material.dart';

import 'core/common_widgets.dart';
import 'core/theme.dart';
import 'data/demo_data.dart';
import 'features/dashboard/dashboard_screen.dart';
import 'features/patients/patients_screen.dart';

class SnowyApp extends StatelessWidget {
  const SnowyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Snowy',
      debugShowCheckedModeBanner: false,
      theme: buildSnowyTheme(),
      home: const Directionality(
        textDirection: TextDirection.rtl,
        child: SnowyShell(),
      ),
    );
  }
}

class SnowyShell extends StatefulWidget {
  const SnowyShell({super.key});

  @override
  State<SnowyShell> createState() => _SnowyShellState();
}

class _SnowyShellState extends State<SnowyShell> {
  int _tab = 0;
  DemoPatient? _selectedPatient;

  void _openPatient(DemoPatient patient) {
    setState(() => _selectedPatient = patient);
  }

  void _selectTab(int index) {
    setState(() {
      _tab = index;
      _selectedPatient = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<void>(
      canPop: _selectedPatient == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _selectedPatient != null) {
          setState(() => _selectedPatient = null);
        }
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 850;
          final page = _selectedPatient != null
              ? PatientProfileScreen(
                  patient: _selectedPatient!,
                  onBack: () => setState(() => _selectedPatient = null),
                )
              : _tab == 0
              ? DashboardScreen(
                  onSeePatients: () => _selectTab(1),
                  onPatientTap: _openPatient,
                )
              : PatientsScreen(onPatientTap: _openPatient);

          if (wide) {
            return Scaffold(
              body: SafeArea(
                child: Row(
                  children: [
                    _SideNavigation(
                      selectedIndex: _tab,
                      onSelected: _selectTab,
                    ),
                    const VerticalDivider(width: 1, color: Color(0xFFE7EEEC)),
                    Expanded(child: page),
                  ],
                ),
              ),
            );
          }
          return Scaffold(
            body: SafeArea(child: page),
            bottomNavigationBar: NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: _selectTab,
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.grid_view_rounded),
                  label: 'الرئيسية',
                ),
                NavigationDestination(
                  icon: Icon(Icons.people_alt_outlined),
                  label: 'المرضى',
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SideNavigation extends StatelessWidget {
  const _SideNavigation({
    required this.selectedIndex,
    required this.onSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 230,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _Brand(),
            const SizedBox(height: 28),
            _NavItem(
              icon: Icons.grid_view_rounded,
              label: 'الرئيسية',
              selected: selectedIndex == 0,
              onTap: () => onSelected(0),
            ),
            _NavItem(
              icon: Icons.people_alt_outlined,
              label: 'المرضى',
              selected: selectedIndex == 1,
              onTap: () => onSelected(1),
            ),
            const Spacer(),
            const DemoBadge(compact: false),
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(
          icon,
          color: selected ? SnowyColors.teal : const Color(0xFF7B8C89),
        ),
        title: Text(
          label,
          style: TextStyle(
            color: selected ? SnowyColors.teal : SnowyColors.ink,
          ),
        ),
        selected: selected,
        selectedTileColor: const Color(0xFFE7F5F2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        onTap: onTap,
      ),
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: SnowyColors.teal,
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(Icons.spa_rounded, color: Colors.white),
        ),
        const SizedBox(width: 11),
        const Text(
          'Snowy',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: SnowyColors.ink,
          ),
        ),
      ],
    );
  }
}
