import 'package:flutter/material.dart';

class SnowyTextField extends StatelessWidget {
  const SnowyTextField({
    this.controller,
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
        labelText: label,
        hintText: hint,
        prefixIcon: prefixIcon,
        suffixIcon: suffixIcon == null || onSuffixPressed == null
            ? suffixIcon
            : IconButton(
                onPressed: enabled ? onSuffixPressed : null,
                tooltip: suffixTooltip,
                icon: suffixIcon!,
              ),
      ),
    );
  }
}
