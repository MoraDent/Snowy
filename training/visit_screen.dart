import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:snowy_clinic/features/scheduling/scheduling_repository.dart';
import 'package:snowy_clinic/features/training/domain/training_session.dart';
import 'clinical_store.dart';
import 'tooth_chart.dart';
import 'tooth_entry.dart';
import 'treatment_panel.dart';

typedef VisitState = ({
  VisitRow? row,
  List<VisitRow> history,
  bool busy,
  bool denied,
  String? error,
});

class TrainingVisitCubit extends Cubit<VisitState> {
  TrainingVisitCubit(this.store, this.session, this.item)
    : epoch = session.revision,
      super((row: null, history: [], busy: false, denied: false, error: null)) {
    session.addListener(_lock);
    timer = Timer(ClinicalTrainingStore.lifetime, _lock);
  }
  final ClinicalTrainingStore store;
  final TrainingSession session;
  final AgendaItem item;
  final int epoch;
  late final Timer timer;
  void _lock() {
    if (!isClosed)
      emit((row: null, history: [], busy: false, denied: true, error: null));
  }

  Future<void> act(
    VisitAction action, [
    Map<NoteField, String> notes = const {},
    ToothEntry? finding,
    TreatmentCommand? treatment,
  ]) async {
    if (state.denied || state.busy || isClosed) return;
    if (session.revision != epoch) {
      _lock();
      return;
    }
    var row = state.row;
    var history = state.history;
    emit((row: row, history: history, busy: true, denied: false, error: null));
    try {
      final grant = store.grant(
        session,
        item.branchId,
        item.reference,
        item.id,
        action,
      );
      switch (action) {
        case VisitAction.createPlan:
        case VisitAction.addItem:
        case VisitAction.progressItem:
          row = await store.applyTreatment(grant, treatment!);
        case VisitAction.open:
          row = await store.openVisit(grant);
        case VisitAction.history:
          history = await store.history(grant);
        case VisitAction.save:
        case VisitAction.complete:
          row = await store.writeVisit(
            grant,
            row!['revision'] as int,
            notes,
            complete: action == VisitAction.complete,
            finding: finding,
          );
      }
      if (!isClosed && !state.denied)
        emit((
          row: row,
          history: history,
          busy: false,
          denied: false,
          error: null,
        ));
    } on FormatException {
      if (!isClosed && !state.denied)
        emit((
          row: row,
          history: history,
          busy: false,
          denied: false,
          error: 'validation',
        ));
    } catch (_) {
      _lock();
    }
  }

  @override
  Future<void> close() {
    timer.cancel();
    session.removeListener(_lock);
    return super.close();
  }
}

class TrainingVisitScreen extends StatelessWidget {
  const TrainingVisitScreen(
    this.store,
    this.session,
    this.item,
    this.english, {
    super.key,
  });
  final ClinicalTrainingStore store;
  final TrainingSession session;
  final AgendaItem item;
  final bool english;
  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) =>
        TrainingVisitCubit(store, session, item)..act(VisitAction.open),
    child: BlocBuilder<TrainingVisitCubit, VisitState>(
      builder: (context, state) => Scaffold(
        appBar: AppBar(
          title: Text(english ? 'Training encounter' : 'زيارة تدريبية'),
        ),
        body: state.denied
            ? Center(
                child: Text(
                  english
                      ? 'Training access closed. Reopen the appointment.'
                      : 'انتهى الوصول التدريبي. أعد فتح الموعد.',
                ),
              )
            : state.row == null
            ? const Center(child: CircularProgressIndicator())
            : _VisitForm(state, english, item.reference),
      ),
    ),
  );
}

class _VisitForm extends StatefulWidget {
  const _VisitForm(this.state, this.english, this.reference);
  final VisitState state;
  final bool english;
  final String reference;
  @override
  State<_VisitForm> createState() => _VisitFormState();
}

class _VisitFormState extends State<_VisitForm> {
  late final Map<NoteField, TextEditingController> inputs;
  bool dirty = false;
  bool discard = false;
  String t(String ar, String en) => widget.english ? en : ar;
  @override
  void initState() {
    super.initState();
    final data =
        jsonDecode(widget.state.row!['content'] as String)
            as Map<String, dynamic>;
    inputs = {
      for (final f in NoteField.values)
        f: TextEditingController(text: data[f.name] as String? ?? ''),
    };
  }

  @override
  void dispose() {
    for (final c in inputs.values) {
      c.dispose();
    }
    super.dispose();
  }

  ToothEntry? finding;
  Future<void> submit(VisitAction action) async {
    final cubit = context.read<TrainingVisitCubit>();
    await cubit.act(action, {
      for (final e in inputs.entries) e.key: e.value.text,
    }, finding);
    if (mounted && !cubit.state.denied && cubit.state.error == null)
      setState(() {
        dirty = false;
        finding = null;
      });
  }

  @override
  Widget build(BuildContext context) {
    final row = widget.state.row!;
    final closed = row['completed'] != null;
    final busy = widget.state.busy;
    return PopScope(
      canPop: !busy && (!dirty || discard),
      onPopInvokedWithResult: (popped, _) async {
        if (popped || busy || !dirty) return;
        final approved = await showDialog<bool>(
          context: context,
          useRootNavigator: false,
          builder: (ctx) => AlertDialog(
            title: Text(
              t('تجاهل التعديلات غير المحفوظة؟', 'Discard unsaved changes?'),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(t('رجوع', 'Back')),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(t('تجاهل', 'Discard')),
              ),
            ],
          ),
        );
        if (mounted && approved == true) {
          setState(() => discard = true);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) Navigator.maybePop(context);
          });
        }
      },
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                '${widget.reference} · ${closed ? t("زيارة مكتملة", "Completed encounter") : t("زيارة مفتوحة", "Open encounter")}',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              for (final f in NoteField.values)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: TextField(
                    key: ValueKey(f.name),
                    controller: inputs[f],
                    readOnly: closed || busy,
                    maxLines: null,
                    maxLength: 8000,
                    decoration: InputDecoration(
                      counterText: '',
                      labelText: widget.english ? f.english : f.arabic,
                    ),
                    onChanged: (_) {
                      if (!dirty) setState(() => dirty = true);
                    },
                  ),
                ),
              ToothChart(
                key: ValueKey(row['revision']),
                english: widget.english,
                readOnly: closed || busy,
                entries: recordedTeeth(row['content'] as String),
                onChanged: (value) {
                  setState(() {
                    finding = value;
                    dirty = true;
                  });
                },
              ),
              TreatmentPanel(
                rows: row['plans'] as List<VisitRow>,
                english: widget.english,
                enabled: !dirty && !closed && !busy,
                send: (command) => context.read<TrainingVisitCubit>().act(
                  command.action,
                  {},
                  null,
                  command,
                ),
              ),
              if (widget.state.error != null)
                Text(
                  t(
                    'أدخل الشكوى والفحص والتشخيص قبل الإنهاء.',
                    'Enter the complaint, examination and diagnosis before completion.',
                  ),
                ),
              if (!closed && !dirty && (row['revision'] as int) > 0)
                Text(t('تم حفظ المسودة', 'Draft saved')),
              Wrap(
                spacing: 8,
                children: [
                  if (!closed)
                    FilledButton(
                      key: const Key('visit-save'),
                      onPressed: busy ? null : () => submit(VisitAction.save),
                      child: Text(t('حفظ المسودة', 'Save draft')),
                    ),
                  if (!closed)
                    OutlinedButton(
                      key: const Key('visit-complete'),
                      onPressed: busy
                          ? null
                          : () => submit(VisitAction.complete),
                      child: Text(
                        t(
                          'إنهاء الزيارة التدريبية',
                          'Complete training encounter',
                        ),
                      ),
                    ),
                  TextButton(
                    key: const Key('visit-history'),
                    onPressed: busy
                        ? null
                        : () => context.read<TrainingVisitCubit>().act(
                            VisitAction.history,
                          ),
                    child: Text(
                      t('سجل الزيارات المكتملة', 'Completed visit history'),
                    ),
                  ),
                ],
              ),
              for (final encounter in widget.state.history)
                ExpansionTile(
                  title: Text(
                    (encounter['completed'] as String).substring(0, 10),
                  ),
                  children: [
                    for (final finding in recordedTeeth(
                      encounter['content'] as String,
                    ))
                      ListTile(
                        title: Text(
                          'FDI ${finding.tooth} · ${finding.surface} · ${widget.english ? finding.kind.english : finding.kind.arabic}',
                        ),
                        subtitle: Text(finding.description),
                      ),
                    for (final field in NoteField.values)
                      ListTile(
                        title: Text(
                          widget.english ? field.english : field.arabic,
                        ),
                        subtitle: Text(
                          (jsonDecode(encounter['content'] as String)
                                      as Map)[field.name]
                                  as String? ??
                              '',
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
