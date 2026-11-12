import 'package:flutter/material.dart';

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
