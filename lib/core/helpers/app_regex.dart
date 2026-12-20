/// Shared input validation regular expressions.
abstract final class AppRegex {
  /// Valid decimal monetary input with up to 3 fractional digits.
  static final RegExp moneyInput = RegExp(r'^\d+([.,]\d{0,3})?$');

  /// Valid 6-digit hex color string with optional `#`.
  static final RegExp hexColor = RegExp(r'^#?[0-9a-fA-F]{6}$');

  static bool isValidMoneyInput(String value) =>
      moneyInput.hasMatch(value.trim());

  static bool isValidHexColor(String value) => hexColor.hasMatch(value.trim());
}
