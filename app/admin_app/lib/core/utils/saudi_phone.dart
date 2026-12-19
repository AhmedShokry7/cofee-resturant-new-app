/// Converts a Saudi mobile to the local format people enter in forms.
String saudiPhoneForInput(String? raw) {
  final text = (raw ?? '').trim();
  if (text.isEmpty) return '';
  final subscriber = _saudiSubscriber(text);
  return subscriber == null ? text : '0$subscriber';
}

/// Canonicalizes Saudi mobiles for customer matching and storage.
String saudiPhoneForStorage(String? raw) {
  final text = (raw ?? '').trim();
  if (text.isEmpty) return '';
  final subscriber = _saudiSubscriber(text);
  return subscriber == null ? text : '+966$subscriber';
}

String? _saudiSubscriber(String text) {
  final digits = text
      .replaceAllMapped(RegExp('[٠-٩۰-۹]'), (match) {
        final code = match.group(0)!.codeUnitAt(0);
        final base = code >= 0x06f0 && code <= 0x06f9 ? 0x06f0 : 0x0660;
        return String.fromCharCode(0x30 + code - base);
      })
      .replaceAll(RegExp(r'[^0-9]'), '');
  var national = digits;
  if (national.startsWith('00966')) {
    national = national.substring(5);
  } else if (national.startsWith('966')) {
    national = national.substring(3);
  }
  if (national.startsWith('0')) national = national.substring(1);
  return national.startsWith('5') && national.length == 9 ? national : null;
}
