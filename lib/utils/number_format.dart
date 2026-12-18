/// Formats a whole number with thousands separators, for example 1234 -> 1,234.
/// Used for counts shown to the user. It does not depend on the device locale,
/// so it behaves the same with or without the intl package.
String formatCount(int value) {
  final bool negative = value < 0;
  final String digits = value.abs().toString();
  final StringBuffer buffer = StringBuffer();
  for (int i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) {
      buffer.write(',');
    }
    buffer.write(digits[i]);
  }
  return negative ? '-$buffer' : buffer.toString();
}
