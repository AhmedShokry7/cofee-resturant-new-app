enum IdentityReauthenticationChannel { email, verifiedPhone }

class AuthIdentityMethod {
  const AuthIdentityMethod({
    required this.identityId,
    required this.userId,
    required this.provider,
  });

  final String identityId;
  final String userId;
  final String provider;
}

/// Customer identity operations supported by Supabase Auth manual linking.
///
/// Implementations must never merge accounts based on provider email or a
/// customer contact phone. Reauthentication is a fresh proof on an existing,
/// verified Auth method. `contact_phone` is intentionally absent here.
abstract interface class IdentityLinkingRepository {
  Future<List<AuthIdentityMethod>> linkedIdentityMethods();

  Future<IdentityReauthenticationChannel> requestIdentityReauthentication();

  Future<void> verifyIdentityReauthentication({required String code});

  Future<void> linkIdentity({
    required String provider,
    required bool consentGiven,
  });

  Future<void> unlinkIdentity({required String identityId});
}
