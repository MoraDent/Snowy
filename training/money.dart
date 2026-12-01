import 'package:snowy_clinic/core/number_normalization.dart';

int? minorUnits(String text) {
  final parts = normalizeDigits(text.trim()).replaceAll('٫', '.').split('.');
  if (parts.length > 2 ||
      !RegExp(r'^\d{1,10}$').hasMatch(parts.first) ||
      (parts.length == 2 && !RegExp(r'^\d{1,2}$').hasMatch(parts.last)))
    return null;
  return int.parse(parts.first) * 100 +
      (parts.length == 2 ? int.parse(parts.last.padRight(2, '0')) : 0);
}

String amountText(int amount) =>
    '${amount < 0 ? '-' : ''}${amount.abs() ~/ 100}.${(amount.abs() % 100).toString().padLeft(2, '0')}';
