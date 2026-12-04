/// Keep the dial target intact; presentation separators are the only removals.
String? normalizePhoneNumber(String input) {
  final value = input.trim();
  if (!RegExp(r'^[+0-9\s().-]+$').hasMatch(value)) return null;
  final number = value.replaceAll(RegExp(r'[\s().-]'), '');
  return RegExp(r'^(?:[0-9]{3,15}|\+[1-9][0-9]{7,14})$').hasMatch(number)
      ? number
      : null;
}
