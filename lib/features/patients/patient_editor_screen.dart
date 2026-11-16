import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/common_widgets.dart';
import 'domain/entities/patient.dart';
import 'domain/patient_repository.dart';
import 'cubit/patient_editor_cubit.dart';
import 'cubit/patient_editor_state.dart';

Future<Patient?> showPatientEditor(BuildContext context, {Patient? patient}) {
  final repository = context.read<PatientRepository>();
  final wide = MediaQuery.sizeOf(context).width >= 700;
  final editor = BlocProvider(
    create: (_) => PatientEditorCubit(repository),
    child: _PatientEditor(initial: patient, wide: wide),
  );
  if (wide)
    return showDialog<Patient>(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
          Directionality(textDirection: TextDirection.rtl, child: editor),
    );
  return Navigator.of(context).push<Patient>(
    MaterialPageRoute(
      builder: (_) =>
          Directionality(textDirection: TextDirection.rtl, child: editor),
    ),
  );
}

class _PatientEditor extends StatefulWidget {
  const _PatientEditor({this.initial, required this.wide});
  final Patient? initial;
  final bool wide;
  @override
  State<_PatientEditor> createState() => _PatientEditorState();
}

class _PatientEditorState extends State<_PatientEditor> {
  bool _dirty = false;
  bool _allowPop = false;
  bool _asking = false;
  Future<void> _close() async {
    if (_asking ||
        context.read<PatientEditorCubit>().state.status == SaveStatus.saving)
      return;
    _asking = true;
    final discard =
        !_dirty ||
        await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('تغييرات غير محفوظة'),
                content: const Text('تخرج من غير حفظ التغييرات؟'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('كمّل التعديل'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('تجاهل التغييرات'),
                  ),
                ],
              ),
            ) ==
            true;
    _asking = false;
    if (!mounted || !discard) return;
    setState(() => _allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.pop(context);
    });
  }

  @override
  Widget build(BuildContext context) =>
      BlocConsumer<PatientEditorCubit, PatientEditorState>(
        listener: (context, state) {
          if (state.status == SaveStatus.success) {
            setState(() => _allowPop = true);
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) Navigator.pop(context, state.patient);
            });
          }
        },
        builder: (context, state) {
          final content = SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: PatientForm(
              initial: widget.initial,
              saving: state.status == SaveStatus.saving,
              error: state.error,
              onDirtyChanged: (value) => _dirty = value,
              onCancel: _close,
              onSubmit: (input) => context.read<PatientEditorCubit>().save(
                input,
                id: widget.initial?.id,
              ),
            ),
          );
          return PopScope<Patient>(
            canPop: _allowPop,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) _close();
            },
            child: widget.wide
                ? Dialog(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: 560,
                        maxHeight: 760,
                      ),
                      child: content,
                    ),
                  )
                : Scaffold(
                    appBar: AppBar(
                      title: const Text('بيانات المريض'),
                      leading: IconButton(
                        onPressed: state.status == SaveStatus.saving
                            ? null
                            : _close,
                        icon: const Icon(Icons.arrow_back),
                      ),
                    ),
                    body: content,
                  ),
          );
        },
      );
}
