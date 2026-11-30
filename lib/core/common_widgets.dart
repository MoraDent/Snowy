import 'package:flutter/material.dart';

import '../features/patients/domain/entities/patient.dart';
import '../features/patients/domain/patient_input.dart';
import '../features/patients/presentation/patient_presentation.dart';
import 'theme.dart';

class SnowyDateField extends StatefulWidget {
  const SnowyDateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    required this.firstDate,
    required this.lastDate,
    this.enabled = true,
    this.clearable = true,
    this.english = false,
    this.validator,
  });
  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  final DateTime firstDate, lastDate;
  final bool enabled, clearable, english;
  final FormFieldValidator<DateTime>? validator;
  @override
  State<SnowyDateField> createState() => _SnowyDateFieldState();
}

class _SnowyDateFieldState extends State<SnowyDateField> {
  bool _picking = false;
  DateTime _day(DateTime value) => DateTime(value.year, value.month, value.day);

  Future<void> _pick() async {
    if (!widget.enabled || _picking) return;
    _picking = true;
    try {
      final first = _day(widget.firstDate), last = _day(widget.lastDate);
      var initial = _day(widget.value ?? DateTime.now());
      if (initial.isBefore(first)) initial = first;
      if (initial.isAfter(last)) initial = last;
      final result = await showDatePicker(
        useRootNavigator: false,
        context: context,
        initialDate: initial,
        firstDate: first,
        lastDate: last,
        initialEntryMode: DatePickerEntryMode.calendarOnly,
        locale: Locale(widget.english ? 'en' : 'ar'),
        textDirection: widget.english ? TextDirection.ltr : TextDirection.rtl,
        confirmText: widget.english ? 'Confirm' : 'تأكيد',
        cancelText: widget.english ? 'Cancel' : 'إلغاء',
      );
      if (mounted && widget.enabled && result != null)
        widget.onChanged(_day(result));
    } finally {
      _picking = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final date = widget.value;
    final text = date == null
        ? ''
        : MaterialLocalizations.of(context).formatMediumDate(_day(date));
    return SnowyTextField(
      key: ValueKey(text),
      initialValue: text,
      label: widget.label,
      readOnly: true,
      enabled: widget.enabled,
      onTap: _pick,
      prefixIcon: const Icon(Icons.calendar_month_outlined),
      suffixIcon: widget.clearable && date != null
          ? const Icon(Icons.clear)
          : null,
      suffixTooltip: widget.english ? 'Clear date' : 'مسح التاريخ',
      onSuffixPressed: () {
        if (widget.enabled) widget.onChanged(null);
      },
      validator: (_) {
        if (date != null &&
            (_day(date).isBefore(_day(widget.firstDate)) ||
                _day(date).isAfter(_day(widget.lastDate))))
          return widget.english
              ? 'Date outside the allowed range'
              : 'التاريخ خارج النطاق المسموح';
        return widget.validator?.call(date);
      },
    );
  }
}

/// Shared field rendering/validation only; persistence is supplied by the caller.
class PatientForm extends StatefulWidget {
  const PatientForm({
    super.key,
    this.initial,
    required this.saving,
    this.blocked = false,
    this.newRegistration = false,
    this.english = false,
    this.error,
    required this.onSubmit,
    required this.onCancel,
    required this.onDirtyChanged,
  });
  final Patient? initial;
  final bool saving;
  final bool blocked;
  final bool newRegistration;
  final bool english;
  final String? error;
  final ValueChanged<PatientInput> onSubmit;
  final VoidCallback onCancel;
  final ValueChanged<bool> onDirtyChanged;
  @override
  State<PatientForm> createState() => _PatientFormState();
}

class _PatientFormState extends State<PatientForm> {
  String _t(String arabic, String english) => widget.english ? english : arabic;
  String get _fileOnSave =>
      _t('بيتحدد تلقائيًا عند الحفظ', 'Assigned automatically on save');

  bool get _locked => widget.saving || widget.blocked;
  final _key = GlobalKey<FormState>();
  late final TextEditingController _name, _phone, _birth, _address;
  PatientGender? _gender;
  late bool _archived;
  late String _original;
  String get _snapshot => [
    _name.text,
    _phone.text,
    _birth.text,
    _address.text,
    _gender,
    _archived,
  ].join('|');
  @override
  void initState() {
    super.initState();
    final p = widget.initial;
    _name = TextEditingController(text: p?.fullName ?? '');
    _phone = TextEditingController(text: p?.phone ?? '');
    _birth = TextEditingController(
      text: p?.dateOfBirth?.toIso8601String().substring(0, 10) ?? '',
    );
    _address = TextEditingController(text: p?.address ?? '');
    _gender = p?.gender;
    _archived = p?.isArchived ?? false;
    _original = _snapshot;
    for (final c in [_name, _phone, _birth, _address]) {
      c.addListener(_changed);
    }
  }

  void _changed() => widget.onDirtyChanged(_snapshot != _original);
  @override
  void dispose() {
    for (final c in [_name, _phone, _birth, _address]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Form(
    key: _key,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          widget.initial == null || widget.newRegistration
              ? _t('إضافة مريض', 'Add patient')
              : _t('تعديل بيانات المريض', 'Edit patient details'),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 12),
        Text(
          '${_t('رقم الملف', 'File number')}: ${widget.newRegistration ? _fileOnSave : widget.initial?.fileNumber ?? _fileOnSave}',
        ),
        const SizedBox(height: 12),
        SnowyTextField(
          controller: _name,
          label: _t('اسم المريض *', 'Patient name *'),
          validator: (value) => PatientInput.validateName(value) == null
              ? null
              : _t(
                  'اكتب اسمًا من حرفين إلى ١٢٠ حرفًا',
                  'Enter a name from 2 to 120 characters',
                ),
          enabled: !_locked,
        ),
        const SizedBox(height: 12),
        SnowyTextField(
          controller: _phone,
          label: _t('رقم التواصل (اختياري)', 'Contact number (optional)'),
          validator: (value) => PatientInput.validatePhone(value) == null
              ? null
              : _t('اكتب رقم تواصل صحيحًا', 'Enter a valid contact number'),
          keyboardType: TextInputType.phone,
          enabled: !_locked,
        ),
        const SizedBox(height: 12),
        SnowyDateField(
          value: DateTime.tryParse(_birth.text),
          onChanged: (date) => setState(() {
            _birth.text = date?.toIso8601String().substring(0, 10) ?? '';
          }),
          firstDate: DateTime(1900),
          lastDate: DateTime.now(),
          label: _t('تاريخ الميلاد (اختياري)', 'Date of birth (optional)'),
          english: widget.english,
          enabled: !_locked,
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<PatientGender>(
          initialValue: _gender,
          decoration: InputDecoration(
            labelText: _t('النوع (اختياري)', 'Gender (optional)'),
          ),
          items: [
            DropdownMenuItem(
              value: null,
              child: Text(_t('غير محدد', 'Not specified')),
            ),
            DropdownMenuItem(
              value: PatientGender.male,
              child: Text(_t('ذكر', 'Male')),
            ),
            DropdownMenuItem(
              value: PatientGender.female,
              child: Text(_t('أنثى', 'Female')),
            ),
          ],
          onChanged: _locked
              ? null
              : (value) {
                  setState(() => _gender = value);
                  _changed();
                },
        ),
        const SizedBox(height: 12),
        SnowyTextField(
          controller: _address,
          label: _t('العنوان (اختياري)', 'Address (optional)'),
          maxLines: 2,
          enabled: !_locked,
          validator: (value) => (value?.length ?? 0) > 500
              ? _t('الحد الأقصى ٥٠٠ حرف', 'Enter no more than 500 characters')
              : null,
        ),
        if (widget.initial != null && !widget.newRegistration)
          SwitchListTile(
            title: Text(_t('ملف مؤرشف', 'Archived record')),
            value: _archived,
            onChanged: _locked
                ? null
                : (value) {
                    setState(() => _archived = value);
                    _changed();
                  },
          ),
        if (widget.error != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              widget.error!,
              style: const TextStyle(color: Colors.red),
              semanticsLabel: widget.error,
            ),
          ),
        const SizedBox(height: 16),
        SnowyButton(
          text: widget.error == null
              ? _t('حفظ', 'Save')
              : _t('إعادة محاولة الحفظ', 'Retry saving'),
          isLoading: widget.saving,
          enabled: !_locked,
          onPressed: () {
            if (_key.currentState!.validate())
              widget.onSubmit(
                PatientInput(
                  fullName: _name.text,
                  phone: _phone.text,
                  address: _address.text,
                  dateOfBirth: _birth.text.trim().isEmpty
                      ? null
                      : DateTime.parse(_birth.text.trim()),
                  gender: _gender,
                  isArchived: _archived,
                ),
              );
          },
        ),
        SnowyButton(
          text: _t('إلغاء', 'Cancel'),
          enabled: !_locked,
          variant: SnowyButtonVariant.secondary,
          onPressed: widget.onCancel,
        ),
      ],
    ),
  );
}

class DataStateView extends StatelessWidget {
  const DataStateView({
    super.key,
    required this.message,
    this.onRetry,
    this.loading = false,
  });
  final String message;
  final VoidCallback? onRetry;
  final bool loading;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(24),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (loading) const CircularProgressIndicator(),
        Text(message, textAlign: TextAlign.center),
        if (onRetry != null)
          SnowyButton(text: 'إعادة المحاولة', onPressed: onRetry),
      ],
    ),
  );
}

enum SnowyButtonVariant { primary, secondary, outlined }

class SnowyButton extends StatelessWidget {
  const SnowyButton({
    required this.text,
    required this.onPressed,
    this.variant = SnowyButtonVariant.primary,
    this.width,
    this.height,
    this.borderRadius,
    this.icon,
    this.isLoading = false,
    this.enabled = true,
    super.key,
  });

  final String text;
  final VoidCallback? onPressed;
  final SnowyButtonVariant variant;
  final double? width;
  final double? height;
  final double? borderRadius;
  final Widget? icon;
  final bool isLoading;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final callback = enabled && !isLoading ? onPressed : null;
    final style = borderRadius == null
        ? null
        : ButtonStyle(
            shape: WidgetStatePropertyAll(
              RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(borderRadius!),
              ),
            ),
          );
    final leading = isLoading
        ? const SizedBox.square(
            dimension: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : icon;
    final label = Text(text);
    final Widget button;
    switch (variant) {
      case SnowyButtonVariant.primary:
        button = leading == null
            ? FilledButton(onPressed: callback, style: style, child: label)
            : FilledButton.icon(
                onPressed: callback,
                style: style,
                icon: leading,
                label: label,
              );
      case SnowyButtonVariant.secondary:
        button = leading == null
            ? TextButton(onPressed: callback, style: style, child: label)
            : TextButton.icon(
                onPressed: callback,
                style: style,
                icon: leading,
                label: label,
              );
      case SnowyButtonVariant.outlined:
        button = leading == null
            ? OutlinedButton(onPressed: callback, style: style, child: label)
            : OutlinedButton.icon(
                onPressed: callback,
                style: style,
                icon: leading,
                label: label,
              );
    }
    return SizedBox(width: width, height: height, child: button);
  }
}

class SnowyTextField extends StatelessWidget {
  const SnowyTextField({
    this.controller,
    this.initialValue,
    this.validator,
    this.label,
    this.hint,
    this.prefixIcon,
    this.suffixIcon,
    this.onSuffixPressed,
    this.suffixTooltip,
    this.keyboardType,
    this.obscureText = false,
    this.readOnly = false,
    this.onTap,
    this.maxLines = 1,
    this.enabled = true,
    this.textInputAction,
    this.onChanged,
    this.onFieldSubmitted,
    this.decoration = const InputDecoration(),
    super.key,
  }) : assert(!obscureText || maxLines == 1);

  final TextEditingController? controller;
  final String? initialValue;
  final FormFieldValidator<String>? validator;
  final String? label;
  final String? hint;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final VoidCallback? onSuffixPressed;
  final String? suffixTooltip;
  final TextInputType? keyboardType;
  final bool obscureText;
  final bool readOnly;
  final VoidCallback? onTap;
  final int? maxLines;
  final bool enabled;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onFieldSubmitted;
  final InputDecoration decoration;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      initialValue: initialValue,
      validator: validator,
      keyboardType: keyboardType,
      obscureText: obscureText,
      readOnly: readOnly,
      onTap: onTap,
      maxLines: maxLines,
      enabled: enabled,
      textInputAction: textInputAction,
      onChanged: onChanged,
      onFieldSubmitted: onFieldSubmitted,
      decoration: decoration.copyWith(
        labelText: label ?? decoration.labelText,
        hintText: hint ?? decoration.hintText,
        prefixIcon: prefixIcon ?? decoration.prefixIcon,
        suffixIcon: suffixIcon == null || onSuffixPressed == null
            ? (suffixIcon ?? decoration.suffixIcon)
            : IconButton(
                onPressed: enabled ? onSuffixPressed : null,
                tooltip: suffixTooltip,
                icon: suffixIcon!,
              ),
      ),
    );
  }
}

class DemoBadge extends StatelessWidget {
  const DemoBadge({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 12, vertical: 9),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF5DF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFF5E4B9)),
      ),
      child: Row(
        mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
        children: [
          const Icon(
            Icons.science_outlined,
            size: 17,
            color: Color(0xFF966B13),
          ),
          const SizedBox(width: 7),
          if (compact)
            const Text(
              'بيانات تجريبية',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Color(0xFF795A1A),
              ),
            )
          else
            const Expanded(
              child: Text(
                'نسخة تجريبية — بيانات تدريبية فقط',
                softWrap: true,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF795A1A),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class PageHeader extends StatelessWidget {
  const PageHeader({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 25,
            fontWeight: FontWeight.w800,
            color: SnowyColors.ink,
          ),
        ),
        const SizedBox(height: 4),
        Text(subtitle, style: const TextStyle(color: Color(0xFF71817F))),
      ],
    );
    final branchTag = Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE7EEEC)),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.location_on_outlined, size: 17, color: SnowyColors.teal),
          SizedBox(width: 5),
          Text('فرع تجريبي'),
        ],
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 430) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              heading,
              const SizedBox(height: 12),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: branchTag,
              ),
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: heading),
            branchTag,
          ],
        );
      },
    );
  }
}

class ContentPanel extends StatelessWidget {
  const ContentPanel({required this.title, required this.child, this.trailing});

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: SnowyColors.ink,
                    ),
                  ),
                ),
                if (trailing != null) trailing!,
              ],
            ),
            const SizedBox(height: 8),
            child,
          ],
        ),
      ),
    );
  }
}

class PatientRow extends StatelessWidget {
  const PatientRow({
    required this.patient,
    required this.onTap,
    this.outlined = false,
  });

  final Patient patient;
  final VoidCallback onTap;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final row = ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      leading: CircleAvatar(
        backgroundColor: patient.color,
        child: Text(
          patient.initials,
          style: const TextStyle(
            color: SnowyColors.ink,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      title: Text(
        patient.fullName,
        style: const TextStyle(
          fontWeight: FontWeight.w700,
          color: SnowyColors.ink,
        ),
      ),
      subtitle: Text(
        '${patient.fileNumber}  •  ${patient.phone ?? "بدون رقم تواصل"}',
        style: const TextStyle(fontSize: 12, color: Color(0xFF788784)),
      ),
      trailing: const Icon(
        Icons.chevron_left_rounded,
        color: Color(0xFF9AA8A5),
      ),
      onTap: onTap,
    );
    if (!outlined) return row;
    return Card(margin: const EdgeInsets.only(bottom: 9), child: row);
  }
}
