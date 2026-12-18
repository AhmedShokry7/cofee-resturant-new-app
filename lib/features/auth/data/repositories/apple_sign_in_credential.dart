/// Apple identity information returned by Apple's native authorization sheet.
///
/// Apple may return the name only on the first authorization. Email is kept as
/// provider evidence for tests and diagnostics; the Auth response remains the
/// canonical email value and may be Apple's private relay address.
class AppleSignInCredential {
  const AppleSignInCredential({
    required this.identityToken,
    this.email,
    this.givenName,
    this.familyName,
  });

  final String? identityToken;
  final String? email;
  final String? givenName;
  final String? familyName;

  String? get fullName {
    final name = [givenName, familyName]
        .whereType<String>()
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .join(' ');
    return name.isEmpty ? null : name;
  }
}
