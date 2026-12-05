// Barcode helpers. Pure Dart.

/// Keeps digits only: "8 901234 567890" → "8901234567890".
String normalizeBarcode(String input) =>
    input.replaceAll(RegExp(r'[^0-9]'), '');

/// Validates EAN-8, UPC-A (12), EAN-13 and GTIN-14 check digits.
bool isValidGtin(String code) {
  if (!RegExp(r'^\d+$').hasMatch(code)) return false;
  if (![8, 12, 13, 14].contains(code.length)) return false;

  var sum = 0;
  // Weights alternate 3,1,3,1… starting from the digit left of the check digit.
  for (var i = code.length - 2, w = 3; i >= 0; i--, w = 4 - w) {
    sum += int.parse(code[i]) * w;
  }
  final check = (10 - sum % 10) % 10;
  return check == int.parse(code[code.length - 1]);
}
