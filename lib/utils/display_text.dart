/// Shared guard for display text that comes from shared data.
///
/// A value is missing when it is null, empty or the text "null" that some
/// backends send. Use it so the word "null" never reaches the screen.
extension DisplayTextX on String? {
  bool get isUsable {
    final String? value = this;
    if (value == null) return false;
    final String trimmed = value.trim();
    return trimmed.isNotEmpty && trimmed.toLowerCase() != 'null';
  }

  String orPlaceholder([String placeholder = '-']) {
    return isUsable ? this!.trim() : placeholder;
  }
}
