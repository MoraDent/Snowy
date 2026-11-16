/// Comparison only: never replaces the stored/displayed patient value.
String normalizeDigits(String value) => String.fromCharCodes(
  value.runes.map((c) {
    if (c >= 0x660 && c <= 0x669) return c - 0x660 + 48;
    if (c >= 0x6f0 && c <= 0x6f9) return c - 0x6f0 + 48;
    return c;
  }),
);

String normalizePhone(String value) =>
    normalizeDigits(value).replaceAll(RegExp(r'[\s()\-]'), '');
