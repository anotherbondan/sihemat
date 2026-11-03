/// Converts an explicit decimal input to the API string without rounding or
/// binary floating point. Thousands separators are deliberately not accepted.
String? canonicalMoneyInput(String input, {bool signed = false}) {
  final value = input.trim();
  final match = RegExp(
    signed
        ? r'^(-?)(0|[1-9][0-9]{0,17})(?:[.,]([0-9]{1,2}))?$'
        : r'^()(0|[1-9][0-9]{0,17})(?:[.,]([0-9]{1,2}))?$',
  ).firstMatch(value);
  if (match == null) return null;
  return '${match[1]}${match[2]}.${(match[3] ?? '').padRight(2, '0')}';
}

/// Presentation-only prefill; review canonicalizes it again without rounding.
String moneyForEditing(String value) => value.endsWith('.00')
    ? value.substring(0, value.length - 3)
    : value.replaceFirst('.', ',');
