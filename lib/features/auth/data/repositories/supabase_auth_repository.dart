import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import 'package:new_coffee/core/services/shared_pref.dart';

import 'package:new_coffee/core/config/app_config.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/core/services/pending_card_token_store.dart';
import 'package:new_coffee/features/auth/data/model/auth_exception.dart';
import 'package:new_coffee/features/auth/data/model/auth_diagnostics.dart';
import 'package:new_coffee/features/auth/data/model/auth_form_rules.dart';
import 'package:new_coffee/features/auth/data/model/auth_user.dart';
import 'package:new_coffee/features/auth/data/repositories/auth_repository.dart';
import 'package:new_coffee/features/auth/data/repositories/signup_email_otp_repository.dart';
import 'package:new_coffee/features/auth/data/repositories/signup_phone_repository.dart';
import 'package:new_coffee/features/auth/data/repositories/apple_sign_in_credential.dart';
import 'package:new_coffee/features/auth/data/repositories/identity_linking_repository.dart';
import 'package:new_coffee/features/notifications/data/services/push_service.dart';
import 'package:new_coffee/shared/utils/cache_manager.dart';
import 'package:new_coffee/shared/utils/persistent_catalogue_cache.dart';
import 'package:google_sign_in/google_sign_in.dart';
// The Supabase SDK ships its own AuthUser and AuthException. This layer deals
// in the app's domain types, so the SDK's copies are hidden to keep every
// reference unambiguous.
import 'package:supabase_flutter/supabase_flutter.dart'
    hide AuthUser, AuthException;

typedef AppleCredentialReader = Future<AppleSignInCredential> Function(
  String hashedNonce,
);
typedef IdentityOAuthStarter = Future<bool> Function(
  SupabaseClient client,
  OAuthProvider provider,
  String redirectTo,
);
typedef IdentityLinkCallbackWaiter = Future<void> Function(
  SupabaseClient client,
  String userId,
  Duration timeout,
);

/// The real authentication layer.
///
/// Implements the [AuthRepository] contract against Supabase, so no screen and
/// no cubit changes when it is swapped in for another binding.
///
/// Every method verifies the caller's intent against the server. No method
/// invents a user, and no method accepts an identity the server did not issue.
class SupabaseAuthRepository
    implements
        AuthRepository,
        SignupEmailOtpRepository,
        SignupPhoneRepository,
        PhoneIdentityRepository,
        ProgressiveProfileRepository,
        IdentityLinkingRepository,
        AccountDeletionSessionCleaner {
  /// [recoverySessionWait] is how long the reset screen waits for the emailed
  /// link; it is a parameter only so a test can prove the wait runs out
  /// without spending twenty seconds doing it.
  SupabaseAuthRepository({
    Duration? recoverySessionWait,
    this._appleCredentialReader,
    this._forceNativeAppleSignIn,
    this._appleOAuthCallbackWait = const Duration(minutes: 2),
    this._identityOAuthStarter,
    this._identityLinkCallbackWaiter,
    this._phoneOtpEnabledOverride,
  }) : _recoverySessionWait =
           recoverySessionWait ?? const Duration(seconds: 20);

  final Duration _recoverySessionWait;
  final AppleCredentialReader? _appleCredentialReader;
  final bool? _forceNativeAppleSignIn;
  final Duration _appleOAuthCallbackWait;
  final IdentityOAuthStarter? _identityOAuthStarter;
  final IdentityLinkCallbackWaiter? _identityLinkCallbackWaiter;
  final bool? _phoneOtpEnabledOverride;
  String? _identityProofUserId;
  DateTime? _identityProofExpiresAt;
  String? _identityProofRefreshToken;
  _PendingIdentityReauthentication? _pendingIdentityReauthentication;

  AuthException _emailValidationException(String message) => AuthException(
    message == S.authEmailMustBeDeliverable
        ? 'email_must_be_deliverable'
        : 'invalid email',
  );

  /// Completes when Supabase reports a PASSWORD_RECOVERY event, which happens
  /// when the user returns from the emailed reset link.
  Completer<Session>? _recoveryCompleter;

  StreamSubscription<AuthState>? _recoverySubscription;

  AuthRepository get _guard {
    if (!SupabaseService.isReady) {
      throw AuthException(
        'Supabase is not configured. ${AppConfig.missingConfigurationMessage}',
      );
    }
    return this;
  }

  SupabaseClient get _client {
    if (!SupabaseService.isReady) {
      throw AuthException(
        'Supabase is not configured. ${AppConfig.missingConfigurationMessage}',
      );
    }
    return SupabaseService.client;
  }

  /// Translates a Supabase auth error into a stable, lowercased token the
  /// cubit can map onto a customer-facing message. Prefers the SDK's code
  /// (stable) and falls back to the message text.
  static String _mapAuthError(Object error) {
    if (error is TimeoutException) return 'service_unavailable';
    String code = '';
    String message = error.toString();
    try {
      final dynamic e = error;
      final c = e.code;
      if (c is String) code = c;
      final m = e.message;
      if (m is String && m.isNotEmpty) message = m;
    } catch (_) {}
    final lowerCode = code.toLowerCase();
    final lowerMessage = message.toLowerCase();
    if (lowerCode.isNotEmpty) {
      if (lowerCode == 'invalid_credentials' || lowerCode == 'invalid_grant') {
        return 'invalid login credentials';
      }
      return lowerCode;
    }
    if (lowerMessage.contains('invalid login credentials') ||
        lowerMessage.contains('invalid password') ||
        lowerMessage.contains('invalid email or password')) {
      return 'invalid login credentials';
    }
    if (lowerMessage.contains('user not found')) return 'user not found';
    if (lowerMessage.contains('email not confirmed')) {
      return 'email not confirmed';
    }
    if (lowerCode.contains('phone_exists') ||
        lowerMessage.contains('phone already') ||
        lowerMessage.contains('phone number already') ||
        lowerMessage.contains('phone is already') ||
        lowerMessage.contains('uq_profiles_verified_phone') ||
        (lowerMessage.contains('duplicate key') &&
            lowerMessage.contains('phone'))) {
      return 'phone_exists';
    }
    if (lowerMessage.contains('already') &&
        (lowerMessage.contains('registered') ||
            lowerMessage.contains('exists'))) {
      return 'user already exists';
    }
    if (lowerMessage.contains('weak password')) return 'weak password';
    if (lowerMessage.contains('invalid email')) return 'invalid email';
    if (lowerMessage.contains('too many') ||
        lowerMessage.contains('rate limit')) {
      return 'over_request_rate_limit';
    }
    return lowerMessage.isNotEmpty ? lowerMessage : 'auth failed';
  }

  AuthUser _toDomain(User user) {
    final metadata = user.userMetadata;
    final name =
        _nonEmpty(metadata?['full_name']) ??
        _nonEmpty(metadata?['name']) ??
        _nonEmpty(metadata?['given_name']);
    return AuthUser(
      id: user.id,
      name: name,
      email: user.email,
      // A phone becomes part of the account only after Supabase confirms it.
      // Signup metadata is customer supplied text and must never masquerade as
      // a verified phone identity.
      phone: user.phoneConfirmedAt != null ? user.phone : null,
      contactPhone: AuthFormRules.e164Of(
        metadata?['contact_phone']?.toString() ??
            metadata?['phone']?.toString(),
      ),
      avatarUrl:
          _nonEmpty(metadata?['avatar_url']) ?? _nonEmpty(metadata?['picture']),
      emailVerified: user.emailConfirmedAt != null,
      phoneVerified: user.phoneConfirmedAt != null,
    );
  }

  static String? _nonEmpty(Object? value) {
    if (value is! String) return null;
    final result = value.trim();
    return result.isEmpty ? null : result;
  }

  /// Resolves every sign-in to its canonical customer profile. Provider data
  /// only fills empty fields; it never replaces customer-entered values with
  /// null, empty text, or stale provider metadata.
  Future<AuthUser> _resolveCustomerProfile(User user) async {
    final row = await _requireCustomerAccount(user.id);
    final authUser = _toDomain(user);
    final savedName = _nonEmpty(row['full_name']);
    final savedPhone = AuthFormRules.e164Of(row['contact_phone']?.toString());
    final savedAvatar = _nonEmpty(row['avatar_url']);
    final providerName = _nonEmpty(authUser.name);
    final providerPhone = authUser.contactPhone;
    final patch = <String, dynamic>{};
    if (savedName == null && providerName != null) {
      patch['full_name'] = providerName;
    }
    if (savedPhone == null && providerPhone != null) {
      patch['contact_phone'] = providerPhone;
    }
    if (patch.isNotEmpty) {
      patch['updated_at'] = DateTime.now().toIso8601String();
      await _client.from('profiles').update(patch).eq('id', user.id);
    }
    final result = AuthUser(
      id: user.id,
      name: savedName ?? providerName,
      email: user.email,
      phone: authUser.phone,
      contactPhone: savedPhone ?? providerPhone,
      phoneVerified: authUser.phoneVerified,
      avatarUrl: savedAvatar,
      emailVerified: authUser.emailVerified,
    );
    await _cacheProfile(result);
    return result;
  }

  Future<AuthUser> _resolveAppleCustomerProfile(
    User user, {
    String? firstAuthorizationName,
  }) async {
    final row = await _requireCustomerAccount(user.id);
    final authUser = _toDomain(user);
    final savedName = _nonEmpty(row['full_name']);
    final providerName =
        _nonEmpty(authUser.name) ?? _nonEmpty(firstAuthorizationName);
    final savedPhone = AuthFormRules.e164Of(row['contact_phone']?.toString());
    final providerPhone = authUser.contactPhone;
    final savedAvatar = _nonEmpty(row['avatar_url']);
    final providerAvatar = authUser.avatarUrl;
    final patch = <String, dynamic>{};
    if (savedName == null && providerName != null) {
      patch['full_name'] = providerName;
    }
    if (savedPhone == null && providerPhone != null) {
      patch['contact_phone'] = providerPhone;
    }
    if (savedAvatar == null && providerAvatar != null) {
      patch['avatar_url'] = providerAvatar;
    }
    if (patch.isNotEmpty) {
      patch['updated_at'] = DateTime.now().toIso8601String();
      await _client.from('profiles').update(patch).eq('id', user.id);
    }
    final result = AuthUser(
      id: user.id,
      name: savedName ?? providerName,
      // Use Supabase Auth's identity email. Apple relay addresses are valid and
      // are deliberately not replaced with a nullable first-authorization field.
      email: user.email,
      phone: authUser.phone,
      contactPhone: savedPhone ?? providerPhone,
      phoneVerified: authUser.phoneVerified,
      avatarUrl: savedAvatar ?? providerAvatar,
      emailVerified: authUser.emailVerified,
    );
    await _cacheProfile(result);
    return result;
  }

  @override
  Future<AuthUser> saveProgressiveProfile({
    String? fullName,
    String? contactPhone,
  }) async {
    _guard;
    final user = _client.auth.currentUser;
    if (user == null) throw const AuthException('Not signed in.');
    await _requireCustomerAccount(user.id);
    final name = _nonEmpty(fullName);
    final phone = contactPhone == null || contactPhone.trim().isEmpty
        ? null
        : AuthFormRules.e164Of(contactPhone);
    if (contactPhone != null &&
        contactPhone.trim().isNotEmpty &&
        phone == null) {
      throw const AuthException('invalid phone number');
    }
    if (name == null && phone == null) {
      return _resolveCustomerProfile(user);
    }
    final current = await _client
        .from('profiles')
        .select('full_name,contact_phone,avatar_url')
        .eq('id', user.id)
        .maybeSingle();
    if (current == null) {
      throw const AuthException('Customer profile unavailable.');
    }
    final mergedName = _nonEmpty(current['full_name']) ?? name;
    final mergedPhone =
        AuthFormRules.e164Of(current['contact_phone']?.toString()) ?? phone;
    await _client
        .from('profiles')
        .update(<String, dynamic>{
          if (_nonEmpty(current['full_name']) == null && name != null)
            'full_name': name,
          if (AuthFormRules.e164Of(current['contact_phone']?.toString()) ==
                  null &&
              phone != null)
            'contact_phone': phone,
          'updated_at': DateTime.now().toIso8601String(),
        })
        .eq('id', user.id);
    final result = AuthUser(
      id: user.id,
      name: mergedName,
      email: user.email,
      phone: user.phoneConfirmedAt != null ? user.phone : null,
      contactPhone: mergedPhone,
      phoneVerified: user.phoneConfirmedAt != null,
      avatarUrl: _nonEmpty(current['avatar_url']),
      emailVerified: user.emailConfirmedAt != null,
    );
    await _cacheProfile(result);
    return result;
  }

  @override
  Future<AuthUser> signIn({
    required String email,
    required String password,
  }) async {
    _guard;
    try {
      final response = await _client.auth.signInWithPassword(
        email: email.trim().toLowerCase(),
        password: password,
      );
      final user = response.user;
      if (user == null) {
        throw const AuthException('Sign in failed: no user returned.');
      }
      return await _resolveCustomerProfile(user);
    } catch (error) {
      if (error is AuthException) rethrow;
      throw AuthException(_mapAuthError(error));
    }
  }

  /// Closes the session and refuses it when the signed-in uid has no row in
  /// identity.profiles.
  ///
  /// 188_separate_customer_and_staff_accounts.sql makes that table the customer
  /// population and identity.staff_members the admin one, so a staff login has
  /// no customer row to order under. Without this check the customer app would
  /// sign the manager in and then fail on the first screen that needs a
  /// customer, which reads like broken data rather than like the wrong app.
  Future<Map<String, dynamic>> _requireCustomerAccount(String uid) async {
    final List<dynamic> rows;
    try {
      // One owner-scoped response both classifies the account and supplies
      // its profile. Bound this read and retry one transient API outage; a
      // second serial profile read used to fail an already classified login.
      rows = await _client
          .from('profiles')
          .select('id,full_name,contact_phone,avatar_url')
          .eq('id', uid)
          .limit(1)
          .retry(count: 1, requestTimeout: const Duration(seconds: 6));
    } catch (_) {
      // Sign-in has already persisted a provider session. Close that session
      // only if it is still the one classified by this request.
      await _signOutIfCurrentUser(uid);
      rethrow;
    }
    if (_client.auth.currentUser?.id != uid) {
      throw const AuthException('session changed');
    }
    if (rows.isNotEmpty) return Map<String, dynamic>.from(rows.first as Map);
    await _signOutIfCurrentUser(uid);
    throw const AuthException('staff account');
  }

  Future<void> _signOutIfCurrentUser(String uid) async {
    if (_client.auth.currentUser?.id != uid) return;
    try {
      await _client.auth.signOut();
    } catch (_) {
      // signOut clears the local session before its best-effort server call.
    }
  }

  @override
  Future<AuthUser> signUp({
    required String name,
    required String email,
    required String password,
    String? phone,
  }) async {
    return _signUp(name: name, email: email, password: password, phone: phone);
  }

  @override
  Future<AuthUser> signUpWithPhone({
    required String name,
    required String email,
    required String password,
    required String phone,
  }) async {
    final normalizedPhone = AuthFormRules.e164Of(phone);
    if (normalizedPhone == null) {
      throw const AuthException('invalid phone number');
    }
    return _signUp(
      name: name,
      email: email,
      password: password,
      phone: normalizedPhone,
    );
  }

  Future<AuthUser> _signUp({
    required String name,
    required String email,
    required String password,
    String? phone,
  }) async {
    _guard;
    _signUpNeedsConfirmation = false;
    final emailError = AuthFormRules.emailForDelivery(email);
    if (emailError != null) {
      throw _emailValidationException(emailError);
    }
    final metadata = <String, dynamic>{
      'full_name': name.trim(),
      'locale': AppLocale.instance.language.code,
    };
    if (phone != null) {
      final normalizedPhone = AuthFormRules.e164Of(phone);
      if (normalizedPhone == null) {
        throw const AuthException('invalid phone number');
      }
      metadata['contact_phone'] = normalizedPhone;
    }
    try {
      final response = await _client.auth.signUp(
        email: email.trim().toLowerCase(),
        password: password,
        // identity.handle_new_user() reads this to create identity.profiles.
        data: metadata,
        // With email confirmation on, Supabase returns the user but no session.
        emailRedirectTo: AppConfig.passwordRecoveryRedirect.isEmpty
            ? null
            : AppConfig.passwordRecoveryRedirect,
      );
      final user = response.user;
      if (user == null) {
        throw const AuthException('Sign up failed: no user returned.');
      }
      // Supabase returns the user with an empty identities list when the
      // address is already registered (email confirmation on), instead of
      // throwing. Surface that as a clear "already registered" error.
      if (user.identities == null || user.identities!.isEmpty) {
        throw const AuthException('user already exists');
      }
      // The answer is the *response*, and nothing else. `_client.auth.currentUser`
      // stays null in exactly this case — gotrue only stores a session when the
      // server handed one over — so reading the client here reported a brand new
      // unconfirmed address as a signed-in customer, sent them to the store with
      // no session, and left the "check your inbox" screen unreachable.
      _signUpNeedsConfirmation = response.session == null;
      final domain = _toDomain(user);
      // An address that has not been confirmed is not a session, and its name
      // and email have no business sitting on this device yet.
      if (!_signUpNeedsConfirmation) {
        await _requireCustomerAccount(user.id);
        await _cacheProfile(domain);
      }
      return domain;
    } catch (error) {
      if (error is AuthException) rethrow;
      throw AuthException(_mapAuthError(error));
    }
  }

  /// Whether the signed-up address still needs confirming.
  /// The UI uses this to route to "check your inbox" instead of the home page.
  ///
  /// Set by the [signUp] call itself, because the signed-in user the app would
  /// otherwise ask does not exist yet while the address is unconfirmed.
  @override
  bool get lastSignUpNeedsEmailConfirmation => _signUpNeedsConfirmation;

  bool _signUpNeedsConfirmation = false;

  // -------------------------------------------------------------------------
  // Password reset
  //
  // The old flow navigated straight from "forgot password" to "set password"
  // with no token, which would have let anyone reset anyone's password.
  // Now the email carries a link, the link establishes a recovery session, and
  // only that session may set a password.
  // -------------------------------------------------------------------------

  @override
  Future<void> sendPasswordResetEmail({required String email}) async {
    _guard;
    final emailError = AuthFormRules.emailForDelivery(email);
    if (emailError != null) {
      throw _emailValidationException(emailError);
    }
    await _client.auth.resetPasswordForEmail(
      email.trim().toLowerCase(),
      redirectTo: AppConfig.passwordRecoveryRedirect.isEmpty
          ? null
          : AppConfig.passwordRecoveryRedirect,
    );
    // Supabase deliberately does not report whether the address exists.
  }

  @override
  Future<void> resetPassword({required String newPassword}) async {
    _guard;

    // Throws unless the emailed link was opened; the update below is allowed
    // only for that session.
    await _requireRecoverySession();
    await _client.auth.updateUser(UserAttributes(password: newPassword));
  }

  /// Returns the recovery session, waiting briefly for the redirect that may
  /// still be in flight. Throws a clear, actionable error when there is none.
  Future<Session> _requireRecoverySession() async {
    // A session that is merely live is not a recovery session.
    //
    // The customer who is signed in already changes their password from the
    // settings screen, after proving the current one. This screen exists for
    // the customer who cannot, and the emailed link is its only credential, so
    // accepting any session here would let an unlocked phone rewrite the
    // password of whoever it happens to be signed in as.
    if (SupabaseService.passwordRecoverySeen) {
      final current = _client.auth.currentSession;
      if (current != null) return current;
    }

    // If the app was just opened from the emailed link, the event may not have
    // been delivered yet.
    final pending = _recoveryCompleter ??= Completer<Session>();
    _recoverySubscription ??= _client.auth.onAuthStateChange.listen((event) {
      if (event.event != AuthChangeEvent.passwordRecovery) return;
      if (event.session != null && !pending.isCompleted) {
        pending.complete(event.session);
      }
    });

    try {
      return await pending.future.timeout(
        _recoverySessionWait,
        // A token, not the sentence: the cubit owns the wording, and an
        // English sentence here would reach an Arabic screen as a generic
        // "something went wrong".
        onTimeout: () => throw const AuthException('recovery_link_required'),
      );
    } finally {
      await _recoverySubscription?.cancel();
      _recoverySubscription = null;
      _recoveryCompleter = null;
    }
  }

  @override
  Future<void> signOut() => _signOut(scope: SignOutScope.local);

  @override
  Future<void> signOutAfterAccountDeletion() =>
      _signOut(scope: SignOutScope.local);

  Future<void> _signOut({required SignOutScope scope}) async {
    // Returning quietly used to let the settings screen navigate to the auth page
    // as if the session had ended, while the client still held a live one and
    // the customer was never actually signed out. Failing loudly keeps them
    // signed in knowingly instead.
    if (!SupabaseService.isReady) {
      throw AuthException(
        'Signing out needs a configured Supabase backend.\n'
        '${AppConfig.missingConfigurationMessage}',
      );
    }
    // The token of this device is removed while the session still exists:
    // the server can only give the token back to the customer it belongs to.
    // Without this the notifications of the customer who signs out would keep
    // arriving on a phone the next person uses.
    await PushService.unregister();
    final signingOutUserId = _client.auth.currentUser?.id;
    if (signingOutUserId != null) {
      try {
        await PendingCardTokenStore().delete(signingOutUserId);
      } catch (error) {
        // A secure-storage failure must not strand the user in an active
        // session; keep the failure diagnostic free of the token and user ID.
        AuthDiagnostics.recordFailure(
          operation: 'pending_card_token_cleanup',
          error: error,
        );
      }
    }
    await _client.auth.signOut(scope: scope);
    // A Google account that was used in this process stays remembered by
    // Credential Manager after the Supabase session is gone, so the next person
    // to hold the phone is offered the previous customer's account. On Android
    // `signOut()` is exactly `CredentialManager.clearCredentialState()`: it
    // forgets the app's association, and does not revoke the customer's grant.
    // Only a process that actually initialised the plugin may call it, and a
    // failure here must not pretend the logout did not happen.
    if (_googleInitialized) {
      try {
        await GoogleSignIn.instance.signOut();
      } catch (error) {
        // The Supabase session really ended, so the logout must not be
        // reported as a failure - but the next person on this phone may still
        // be offered this account, and that has to be readable.
        AuthDiagnostics.recordFailure(
          operation: 'google_credential_cleanup',
          error: error,
        );
      }
    }
    // The profile cache is this customer's name, email and phone in plain text
    // on the device. The session is gone now, so leaving it behind would show
    // the next person's identity file on a phone the previous customer handed
    // over.
    await _clearCachedProfile();
    // Purchase-derived recommendations are user-scoped and disposable. Drop
    // them at the same boundary as the session and cached profile.
    if (signingOutUserId != null) {
      CacheManager().removeWhereStartingWith(
        'home_purchase_signals_${signingOutUserId}_',
      );
    }
    // Stored catalogue snapshots are not per-account, but they are cleared at
    // the same boundary so nothing from the previous session is shown first.
    await PersistentCatalogueCache.shared.clear();
  }

  @override
  Future<AuthUser> updateProfile({
    required String fullName,
    String? phone,
  }) async {
    _guard;
    final user = _client.auth.currentUser;
    if (user == null) throw const AuthException('Not signed in.');
    await _requireCustomerAccount(user.id);
    if (phone != null &&
        (user.phoneConfirmedAt == null || phone.trim() != user.phone)) {
      throw const AuthException('phone verification required');
    }
    if (_client.auth.currentUser?.id != user.id) {
      throw const AuthException('session changed');
    }
    await _client.auth.updateUser(
      UserAttributes(data: <String, dynamic>{'full_name': fullName.trim()}),
    );
    await _client.auth.refreshSession();
    final updatedProfile = await _client
        .from('profiles')
        .update(<String, dynamic>{
          'full_name': fullName.trim(),
          if (phone != null) 'phone': phone.trim(),
          'updated_at': DateTime.now().toIso8601String(),
        })
        .eq('id', user.id)
        .select('id')
        .maybeSingle();
    if (updatedProfile == null) {
      throw const AuthException('Profile update failed.');
    }
    final refreshed = _client.auth.currentUser;
    if (refreshed == null || refreshed.id != user.id) {
      throw const AuthException('session changed');
    }
    return _resolveCustomerProfile(refreshed);
  }

  @override
  Future<void> changePassword({
    required String oldPassword,
    required String newPassword,
  }) async {
    _guard;
    final user = _client.auth.currentUser;
    if (user == null || user.email == null) {
      throw const AuthException('Not signed in.');
    }
    // Verify the current password before allowing a change.
    //
    // Passed through exactly as typed, the way sign-in and sign-up do it: a
    // password whose first or last character is a space is a valid one, and
    // trimming here would report the customer's own password as wrong.
    await _client.auth.signInWithPassword(
      email: user.email!,
      password: oldPassword,
    );
    await _client.auth.updateUser(UserAttributes(password: newPassword));
    await _client.auth.refreshSession();
  }

  /// Previously hardcoded to null, so the app never knew who was signed in.
  @override
  Future<AuthUser?> currentUser() async {
    if (!SupabaseService.isReady) return null;
    final user = _client.auth.currentUser;
    if (user == null) {
      await _clearCachedProfile();
      return null;
    }
    // v1 could be populated by an older offline fallback before the app had
    // checked whether the session belonged to a customer or a staff member.
    // Never use that unclassified identity as a customer session.
    await SharedPref.setValue(key: _legacyProfileCacheKey, value: '');
    final cached = await _cachedProfile();
    if (cached != null && cached.id == user.id) {
      // Refresh in background without blocking the UI.
      unawaited(_refreshProfileCache(user));
      return AuthUser(
        id: cached.id,
        name: cached.name,
        email: user.email,
        phone: user.phoneConfirmedAt != null ? user.phone : null,
        contactPhone: cached.contactPhone,
        phoneVerified: user.phoneConfirmedAt != null,
        avatarUrl: cached.avatarUrl,
        emailVerified: user.emailConfirmedAt != null,
      );
    }
    if (cached != null) await _clearCachedProfile();
    final domain = _toDomain(user);
    final Map<String, dynamic>? row;
    try {
      row = await _client
          .from('profiles')
          .select('full_name,contact_phone')
          .eq('id', user.id)
          .maybeSingle();
    } catch (_) {
      // Preserve the provider session on transient network failure, but only
      // expose a customer identity from a cache previously written after
      // successful customer classification. Unknown is not customer access.
      return null;
    }

    if (row == null) {
      // Do not sign out a newer session that replaced this one while the
      // profile request was in flight.
      if (_client.auth.currentUser?.id == user.id) {
        try {
          await _client.auth.signOut();
        } catch (_) {
          // Supabase clears its local session before the server logout call.
        }
      }
      await _clearCachedProfileFor(user.id);
      return null;
    }
    if (_client.auth.currentUser?.id != user.id) return null;

    final result = AuthUser(
      id: domain.id,
      name: row['full_name']?.toString() ?? domain.name,
      email: domain.email,
      phone: domain.phone,
      contactPhone: AuthFormRules.e164Of(row['contact_phone']?.toString()),
      phoneVerified: domain.phoneVerified,
      avatarUrl: _nonEmpty(row['avatar_url']),
      emailVerified: domain.emailVerified,
    );
    await _cacheProfile(result);
    return result;
  }

  static const String _profileCacheKey = 'cached_profile_v2';
  static const String _legacyProfileCacheKey = 'cached_profile_v1';

  Future<void> _clearCachedProfile() async {
    await SharedPref.setValue(key: _profileCacheKey, value: '');
    await SharedPref.setValue(key: _legacyProfileCacheKey, value: '');
  }

  Future<void> _clearCachedProfileFor(String userId) async {
    final cached = await _cachedProfile();
    if (cached?.id == userId) await _clearCachedProfile();
  }

  Future<void> _cacheProfile(AuthUser user) async {
    await SharedPref.setValue(
      key: _profileCacheKey,
      value: jsonEncode(<String, dynamic>{
        'id': user.id,
        'name': user.name,
        'email': user.email,
        'phone': user.phone,
        'contact_phone': user.contactPhone,
        'phone_verified': user.phoneVerified,
        'avatar_url': user.avatarUrl,
        'email_verified': user.emailVerified,
      }),
    );
  }

  Future<AuthUser?> _cachedProfile() async {
    final raw = await SharedPref.getValue(key: _profileCacheKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      return AuthUser(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString(),
        email: json['email']?.toString(),
        phone: json['phone']?.toString(),
        contactPhone: json['contact_phone']?.toString(),
        phoneVerified: json['phone_verified'] == true,
        avatarUrl: json['avatar_url']?.toString(),
        emailVerified: json['email_verified'] == true,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _refreshProfileCache(User user) async {
    try {
      final row = await _client
          .from('profiles')
          .select('full_name,contact_phone')
          .eq('id', user.id)
          .maybeSingle();
      if (row == null) {
        if (_client.auth.currentUser?.id == user.id) {
          try {
            await _client.auth.signOut();
          } catch (_) {}
        }
        await _clearCachedProfileFor(user.id);
        return;
      }
      if (_client.auth.currentUser?.id != user.id) return;
      final domain = _toDomain(user);
      final name = row['full_name']?.toString();
      await _cacheProfile(
        AuthUser(
          id: domain.id,
          name: (name != null && name.isNotEmpty) ? name : domain.name,
          email: domain.email,
          phone: domain.phone,
          contactPhone: AuthFormRules.e164Of(row['contact_phone']?.toString()),
          phoneVerified: domain.phoneVerified,
          avatarUrl: _nonEmpty(row['avatar_url']),
          emailVerified: domain.emailVerified,
        ),
      );
    } catch (_) {}
  }

  // -------------------------------------------------------------------------
  // Social providers
  // -------------------------------------------------------------------------

  static bool _googleInitialized = false;

  @override
  Future<AuthUser> signInWithGoogle() async {
    _guard;
    if (kIsWeb) {
      // google_sign_in_web intentionally does not implement authenticate().
      // Use Supabase's PKCE redirect flow on web; native platforms retain the
      // ID-token flow below.
      try {
        final launched = await _client.auth.signInWithOAuth(
          OAuthProvider.google,
          redirectTo: Uri.base.origin,
          authScreenLaunchMode: LaunchMode.platformDefault,
        );
        if (!launched) {
          throw const AuthException('google_sign_in_unavailable');
        }
      } on AuthException {
        rethrow;
      } catch (error) {
        throw AuthException(_mapAuthError(error));
      }
      // The same-tab OAuth flow is replacing this page. The fresh app instance
      // restores the PKCE session from Supabase after the callback completes.
      return Completer<AuthUser>().future;
    }
    GoogleSignInAccount account;
    try {
      // Setup can refuse before a single sheet opens: an OAuth client that no
      // Google app recognises fails inside `initialize`, not inside
      // `authenticate`. Keeping it in this handler is what makes that failure
      // read as "Google sign-in is unavailable" instead of the catch-all.
      await _ensureGoogleInitialized();
      account = await GoogleSignIn.instance.authenticate();
    } on GoogleSignInException catch (error) {
      _logGoogleFailure(
        'GoogleSignInException code=${error.code.name} '
        'reason=${credentialManagerReason(error.description) ?? 'none'}',
      );
      if (error.code == GoogleSignInExceptionCode.canceled) {
        // Credential Manager reports two very different things as `canceled`:
        // the customer closing the account sheet, and the framework refusing
        // the account it was given. Only the first is a dismissal. The second
        // arrives with the provider's own reason in the message -
        // `[16] Account reauth failed` for a certificate or client that Google
        // does not accept - and going silent there leaves the customer tapping
        // the button again and again for nothing.
        final reason = credentialManagerReason(error.description);
        if (reason == null) {
          throw const AuthException('google_sign_in_canceled');
        }
        throw AuthException('google_sign_in_refused: $reason');
      }
      if (error.code == GoogleSignInExceptionCode.clientConfigurationError ||
          error.code == GoogleSignInExceptionCode.providerConfigurationError) {
        // The OAuth client that matches this build's signing certificate is
        // missing or wrong. Debug and release are signed with different
        // certificates, so each one needs its own SHA-1 registered with the
        // Android OAuth client.
        throw const AuthException('google_client_configuration_error');
      }
      // A phone with no Google account on it is reported as an unknown error
      // with the plugin's own sentence in front of it. It is not a retryable
      // failure, and "please try again" is the wrong advice.
      final description = error.description ?? '';
      if (description.contains('No credential available')) {
        throw const AuthException('google_no_account_on_device');
      }
      throw AuthException('google_sign_in_failed: ${error.code.name}');
    } on PlatformException catch (error) {
      // Credential Manager reports a misconfigured client as a platform error
      // rather than a GoogleSignInException, so this branch is what a release
      // build actually hits.
      _logGoogleFailure('PlatformException code=${error.code}');
      throw AuthException('google_sign_in_failed: ${error.code}');
    }
    final idToken = account.authentication.idToken;
    if (idToken == null || idToken.isEmpty) {
      _logGoogleFailure('MissingIdToken');
      throw const AuthException('google_sign_in_missing_token');
    }
    const scopes = <String>['email', 'profile'];
    final GoogleSignInClientAuthorization authorization;
    try {
      authorization =
          await account.authorizationClient.authorizationForScopes(scopes) ??
          await account.authorizationClient.authorizeScopes(scopes);
    } on GoogleSignInException catch (error) {
      _logGoogleFailure(
        'AuthorizationException code=${error.code.name} '
        'reason=${credentialManagerReason(error.description) ?? 'none'}',
      );
      throw AuthException('google_sign_in_failed: ${error.code.name}');
    } on PlatformException catch (error) {
      _logGoogleFailure('AuthorizationPlatformException code=${error.code}');
      throw AuthException('google_sign_in_failed: ${error.code}');
    }
    // No nonce is sent to Supabase here, and that is deliberate.
    //
    // Measured on emulator-5554 on 2026-11-02 with a correctly registered
    // Android OAuth client: Credential Manager issues a fresh ID token
    // (`iat` one second before the exchange) whose `nonce` claim is its own
    // value, not SHA-256 of the nonce passed to `GoogleSignIn.initialize` -
    // claim `6f4f02d1…` against local SHA-256 `7c7d8ba1…`. GoTrue compares the
    // two and refuses the exchange with `nonces mismatch`, so a client nonce
    // on this path can never be satisfied. Supabase's own native Flutter
    // sample sends no nonce either; the token is still bound to this app by
    // `aud` (the web client id) and verified by Google's signature.
    try {
      final response = await _client.auth.signInWithIdToken(
        provider: OAuthProvider.google,
        idToken: idToken,
        accessToken: authorization.accessToken,
      );
      final user = response.user;
      if (user == null) {
        throw const AuthException('google_sign_in_missing_token');
      }
      // The same refusal the email password path applies: a Google account that
      // belongs to staff has no customer row, and letting it in produces a
      // broken store instead of a clear answer.
      return await _resolveCustomerProfile(user);
    } on AuthException {
      // Already an app token, including the staff refusal above.
      rethrow;
    } catch (error) {
      // The SDK's own AuthException is a different class from this app's — it
      // is hidden in the import above — so a refused exchange ("provider not
      // enabled", a rejected token, a dropped connection) comes through here
      // and is normalised like every other Supabase answer.
      throw AuthException(_mapAuthError(error));
    }
  }

  /// Writes a Google Sign-In failure where the person debugging it will look.
  ///
  /// Measured on emulator-5554: a `developer.log` line from this file never
  /// reached logcat at all, while the cubit's `debugPrint` did - `dart:developer`
  /// hands its output to a connected DevTools session, and a phone driven
  /// straight from `adb` has none. `debugPrint` is throttled but it is what
  /// actually arrives, in debug and in release.
  static void _logGoogleFailure(String kind) {
    debugPrint('[GoogleSignIn] Google sign-in failed: kind=$kind');
  }

  /// The Credential Manager reason hidden inside a `canceled` message, or null
  /// when the customer really did dismiss the sheet.
  ///
  /// The androidx exception writes its own reason code into the message it
  /// hands to the plugin — `[16] Account reauth failed.` — while a plain
  /// dismissal says `User canceled activity.` with no code. Exposed so a test
  /// can prove the two are told apart without a device.
  @visibleForTesting
  static String? credentialManagerReason(String? description) {
    final text = (description ?? '').trim();
    if (text.isEmpty) return null;
    final reason = RegExp(r'\[(\d+)\]\s*([^.\]]+)').firstMatch(text);
    if (reason == null) return null;
    return '${reason.group(1)} ${reason.group(2)!.trim()}';
  }

  Future<void> _ensureGoogleInitialized() async {
    if (_googleInitialized) return;
    final configuration = googleSignInClientConfiguration();
    await GoogleSignIn.instance.initialize(
      clientId: configuration.clientId,
      serverClientId: configuration.serverClientId,
    );
    _googleInitialized = true;
  }

  /// Platform-specific IDs for the `google_sign_in` plugin.
  ///
  /// Web requires the OAuth Web client as `clientId` and rejects
  /// `serverClientId`. Native Android uses the Web client as its server
  /// audience from the same Google project as its package/SHA-1 registration,
  /// while iOS also needs its bundle-specific native client.
  @visibleForTesting
  static ({String? clientId, String? serverClientId})
  googleSignInClientConfiguration({bool? isWeb, TargetPlatform? platform}) {
    final web = isWeb ?? kIsWeb;
    final target = platform ?? defaultTargetPlatform;
    final configuredServerClientId = !web && target == TargetPlatform.android
        ? AppConfig.googleAndroidServerClientId
        : AppConfig.googleServerClientId;
    final serverClientId = configuredServerClientId.isEmpty
        ? null
        : configuredServerClientId;
    return (
      clientId: web
          ? serverClientId
          : target == TargetPlatform.iOS
          ? AppConfig.googleIosClientId
          : null,
      serverClientId: web ? null : serverClientId,
    );
  }

  // -------------------------------------------------------------------------
  // Phone
  //
  // The number is the credential, the message is the proof of it. Two calls
  // talk to the provider: one asks for a code, one trades the typed code for a
  // session. Both normalise the number first, because the provider only reads
  // E.164 and the customer types whatever they know by heart.
  //
  // Delivery of the message itself is server-side: Supabase calls the
  // `send-sms` Edge Function (supabase/functions/send-sms) as its Send SMS
  // hook, and the provider key never comes near this app.
  // -------------------------------------------------------------------------

  @override
  Future<void> sendPhoneCode({required String phone}) async {
    _guard;
    final e164 = AuthFormRules.e164Of(phone);
    if (e164 == null) throw const AuthException('invalid phone number');
    try {
      // `create_user` is left at the SDK default: a code sent to a number that
      // has never been seen is how a new customer is created, and the screen
      // does not ask them to sign up separately.
      await _client.auth.signInWithOtp(phone: e164);
    } on AuthException {
      rethrow;
    } catch (error) {
      throw AuthException(_mapAuthError(error));
    }
  }

  @override
  Future<void> sendPhoneChangeCode({required String phone}) async {
    _guard;
    final e164 = AuthFormRules.e164Of(phone);
    if (e164 == null) throw const AuthException('invalid phone number');
    if (_client.auth.currentUser == null) {
      throw const AuthException('not signed in');
    }
    try {
      await _client.auth.updateUser(UserAttributes(phone: e164));
    } catch (error) {
      throw AuthException(_mapAuthError(error));
    }
  }

  @override
  Future<void> resendPhoneChangeCode({required String phone}) async {
    _guard;
    final e164 = AuthFormRules.e164Of(phone);
    if (e164 == null) throw const AuthException('invalid phone number');
    if (_client.auth.currentUser == null) {
      throw const AuthException('not signed in');
    }
    try {
      await _client.auth.resend(type: OtpType.phoneChange, phone: e164);
    } catch (error) {
      throw AuthException(_mapAuthError(error));
    }
  }

  @override
  Future<AuthUser> verifyPhoneChangeCode({
    required String phone,
    required String code,
  }) async {
    _guard;
    final e164 = AuthFormRules.e164Of(phone);
    if (e164 == null) throw const AuthException('invalid phone number');
    try {
      final current = _client.auth.currentUser;
      if (current == null) throw const AuthException('not signed in');
      final response = await _client.auth.verifyOTP(
        phone: e164,
        token: code.trim(),
        type: OtpType.phoneChange,
      );
      final user = response.user;
      if (user == null ||
          user.id != current.id ||
          user.phone != e164 ||
          user.phoneConfirmedAt == null) {
        throw const AuthException('phone verification failed');
      }
      return await _resolveCustomerProfile(user);
    } on AuthException {
      rethrow;
    } catch (error) {
      throw AuthException(_mapAuthError(error));
    }
  }

  @override
  Future<AuthUser> verifyPhoneCode({
    required String phone,
    required String code,
  }) async {
    _guard;
    final e164 = AuthFormRules.e164Of(phone);
    if (e164 == null) throw const AuthException('invalid phone number');
    try {
      final response = await _client.auth.verifyOTP(
        phone: e164,
        token: code.trim(),
        type: OtpType.sms,
      );
      final user = response.user;
      if (user == null) {
        throw const AuthException('No user returned for this code.');
      }
      // The same refusal the email and Google paths apply: a number that
      // belongs to staff has no customer row, and letting it in produces a
      // broken store instead of a clear answer.
      return await _resolveCustomerProfile(user);
    } on AuthException {
      rethrow;
    } catch (error) {
      throw AuthException(_mapAuthError(error));
    }
  }

  // -------------------------------------------------------------------------
  // E-mail code
  //
  // The same two calls the phone path makes, with the mailbox as the delivery:
  // one asks the provider for a code, one trades the typed code for a session.
  //
  // Whether the message carries a code or a link is decided by the server's
  // template (`{{ .Token }}` sends the code, `{{ .ConfirmationURL }}` sends a
  // link), and who delivers it is decided by the project's SMTP settings. The
  // app only ever handles the code the customer reads out of the mail, so no
  // provider key sits in this binary.
  // -------------------------------------------------------------------------

  @override
  Future<void> sendEmailCode({required String email}) async {
    _guard;
    final address = email.trim().toLowerCase();
    final emailError = AuthFormRules.emailForDelivery(address);
    if (emailError != null) {
      throw _emailValidationException(emailError);
    }
    try {
      // A code requested for an address the project has never seen creates the
      // account, exactly like the phone path: `identity.handle_new_user()`
      // copies it into identity.profiles, so the customer has a row to order
      // under without going through the password form first.
      await _client.auth.signInWithOtp(email: address);
    } on AuthException {
      rethrow;
    } catch (error) {
      throw AuthException(_mapAuthError(error));
    }
  }

  @override
  Future<void> resendSignupConfirmationCode({required String email}) async {
    _guard;
    final address = email.trim().toLowerCase();
    final emailError = AuthFormRules.emailForDelivery(address);
    if (emailError != null) {
      throw _emailValidationException(emailError);
    }
    try {
      await _client.auth.resend(type: OtpType.signup, email: address);
    } on AuthException {
      rethrow;
    } catch (error) {
      throw AuthException(_mapAuthError(error));
    }
  }

  @override
  Future<AuthUser> verifyEmailCode({
    required String email,
    required String code,
  }) async {
    _guard;
    final address = email.trim().toLowerCase();
    final emailError = AuthFormRules.emailForDelivery(address);
    if (emailError != null) {
      throw _emailValidationException(emailError);
    }
    try {
      final response = await _client.auth.verifyOTP(
        email: address,
        token: code.trim(),
        type: OtpType.email,
      );
      final user = response.user;
      if (user == null) {
        throw const AuthException('No user returned for this code.');
      }
      // The same refusal the phone and Google paths apply: an address that
      // belongs to staff has no customer row.
      return await _resolveCustomerProfile(user);
    } on AuthException {
      rethrow;
    } catch (error) {
      throw AuthException(_mapAuthError(error));
    }
  }

  @override
  Future<AuthUser> verifySignupEmailCode({
    required String email,
    required String code,
  }) async {
    _guard;
    final address = email.trim().toLowerCase();
    final emailError = AuthFormRules.emailForDelivery(address);
    if (emailError != null) {
      throw _emailValidationException(emailError);
    }
    try {
      final response = await _client.auth.verifyOTP(
        email: address,
        token: code.trim(),
        type: OtpType.signup,
      );
      final user = response.user;
      if (user == null) {
        throw const AuthException('No user returned for this code.');
      }
      await _requireCustomerAccount(user.id);
      final domain = _toDomain(user);
      await _cacheProfile(domain);
      return domain;
    } on AuthException {
      rethrow;
    } catch (error) {
      throw AuthException(_mapAuthError(error));
    }
  }

  /// The two providers that still say they are missing, instead of faking a
  /// success the screens would then have to unwind.
  @override
  Future<AuthUser> signInWithFacebook() =>
      Future.error(AuthException(_socialMessage('Facebook')));

  @override
  Future<AuthUser> signInWithApple() async {
    _guard;
    final nativeApple =
        _forceNativeAppleSignIn ??
        (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS);
    if (!nativeApple) return _signInWithAppleOAuth();

    final rawNonce = _client.auth.generateRawNonce();
    final hashedNonce = sha256.convert(utf8.encode(rawNonce)).toString();
    final AppleSignInCredential credential;
    try {
      credential = await (_appleCredentialReader ?? _readNativeAppleCredential)(
        hashedNonce,
      );
    } on SignInWithAppleAuthorizationException catch (error) {
      if (error.code == AuthorizationErrorCode.canceled) {
        throw const AuthException('apple_sign_in_canceled');
      }
      throw const AuthException('apple_sign_in_unavailable');
    } on SignInWithAppleException {
      throw const AuthException('apple_sign_in_unavailable');
    } on PlatformException {
      throw const AuthException('apple_sign_in_unavailable');
    }

    final idToken = _nonEmpty(credential.identityToken);
    if (idToken == null) {
      throw const AuthException('apple_sign_in_missing_token');
    }
    try {
      final response = await _client.auth.signInWithIdToken(
        provider: OAuthProvider.apple,
        idToken: idToken,
        nonce: rawNonce,
      );
      final user = response.user;
      if (user == null) {
        throw const AuthException('apple_sign_in_missing_token');
      }
      return await _resolveAppleCustomerProfile(
        user,
        firstAuthorizationName: credential.fullName,
      );
    } on AuthException {
      rethrow;
    } catch (error) {
      throw AuthException(_mapAuthError(error));
    }
  }

  Future<AppleSignInCredential> _readNativeAppleCredential(
    String hashedNonce,
  ) async {
    final credential = await SignInWithApple.getAppleIDCredential(
      scopes: const [
        AppleIDAuthorizationScopes.email,
        AppleIDAuthorizationScopes.fullName,
      ],
      nonce: hashedNonce,
    );
    return AppleSignInCredential(
      identityToken: credential.identityToken,
      email: credential.email,
      givenName: credential.givenName,
      familyName: credential.familyName,
    );
  }

  @override
  Future<List<AuthIdentityMethod>> linkedIdentityMethods() async {
    _guard;
    final user = _client.auth.currentUser;
    if (user == null) throw const AuthException('identity_sign_in_required');
    await _requireCustomerAccount(user.id);
    final identities = await _client.auth.getUserIdentities();
    if (_client.auth.currentUser?.id != user.id) {
      throw const AuthException('identity_account_changed');
    }
    return identities
        .map(
          (identity) => AuthIdentityMethod(
            identityId: identity.identityId,
            userId: identity.userId,
            provider: identity.provider,
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<IdentityReauthenticationChannel>
  requestIdentityReauthentication() async {
    _guard;
    final user = _client.auth.currentUser;
    final session = _client.auth.currentSession;
    if (user == null || session == null) {
      throw const AuthException('identity_sign_in_required');
    }
    final refreshToken = _nonEmpty(session.refreshToken);
    if (refreshToken == null) {
      throw const AuthException('identity_session_recovery_unavailable');
    }
    await _requireCustomerAccount(user.id);
    _identityProofUserId = null;
    _identityProofExpiresAt = null;
    _identityProofRefreshToken = null;
    _pendingIdentityReauthentication = null;

    final email = _nonEmpty(user.email);
    if (email != null && user.emailConfirmedAt != null) {
      await _client.auth.signInWithOtp(email: email, shouldCreateUser: false);
      _pendingIdentityReauthentication = _PendingIdentityReauthentication(
        userId: user.id,
        email: email,
        refreshToken: refreshToken,
      );
      return IdentityReauthenticationChannel.email;
    }

    final phone = user.phoneConfirmedAt != null ? _nonEmpty(user.phone) : null;
    if (phone != null &&
        (_phoneOtpEnabledOverride ?? AppConfig.phoneOtpEnabled)) {
      await _client.auth.signInWithOtp(phone: phone, shouldCreateUser: false);
      _pendingIdentityReauthentication = _PendingIdentityReauthentication(
        userId: user.id,
        phone: phone,
        refreshToken: refreshToken,
      );
      return IdentityReauthenticationChannel.verifiedPhone;
    }
    throw const AuthException('identity_reauthentication_unavailable');
  }

  @override
  Future<void> verifyIdentityReauthentication({required String code}) async {
    _guard;
    final pending = _pendingIdentityReauthentication;
    final current = _client.auth.currentUser;
    if (pending == null || current?.id != pending.userId) {
      throw const AuthException('identity_reauthentication_expired');
    }
    if (!RegExp(r'^\d{4,10}$').hasMatch(code.trim())) {
      throw const AuthException('invalid otp');
    }
    final response = await _client.auth.verifyOTP(
      email: pending.email,
      phone: pending.phone,
      token: code.trim(),
      type: pending.email != null ? OtpType.email : OtpType.sms,
    );
    if (response.user?.id != pending.userId ||
        _client.auth.currentUser?.id != pending.userId) {
      _pendingIdentityReauthentication = null;
      await _restoreIdentitySession(pending.refreshToken);
      throw const AuthException('identity_account_changed');
    }
    await _requireCustomerAccount(pending.userId);
    _identityProofUserId = pending.userId;
    _identityProofExpiresAt = DateTime.now().add(const Duration(minutes: 5));
    _identityProofRefreshToken =
        _nonEmpty(_client.auth.currentSession?.refreshToken) ??
        pending.refreshToken;
    _pendingIdentityReauthentication = null;
  }

  @override
  Future<void> linkIdentity({
    required String provider,
    required bool consentGiven,
  }) async {
    _guard;
    if (!consentGiven) throw const AuthException('identity_consent_required');
    final oauthProvider = _oauthProvider(provider);
    final uid = await _consumeRecentIdentityProof();
    final refreshToken = _nonEmpty(_client.auth.currentSession?.refreshToken);
    if (_client.auth.currentUser?.id != uid || refreshToken == null) {
      throw const AuthException('identity_account_changed');
    }
    try {
      final client = _client;
      final before = await client.auth.getUserIdentities();
      if (client.auth.currentUser?.id != uid) {
        throw const AuthException('identity_account_changed');
      }
      if (before.any((identity) => identity.provider == provider)) {
        throw const AuthException('identity_already_linked');
      }
      final launched = await (_identityOAuthStarter ?? _startIdentityOAuthLink)(
        client,
        oauthProvider,
        AppConfig.appleOAuthRedirectUrl,
      );
      if (!launched) throw const AuthException('identity_link_unavailable');
      await (_identityLinkCallbackWaiter ?? _waitForIdentityCallback)(
        client,
        uid,
        _appleOAuthCallbackWait,
      );
      if (_client.auth.currentUser?.id != uid) {
        throw const AuthException('identity_account_changed');
      }
      final after = await _client.auth.getUserIdentities();
      if (!after.any(
        (identity) => identity.provider == provider && identity.userId == uid,
      )) {
        throw const AuthException('identity_link_incomplete');
      }
    } catch (error) {
      if (error is AuthException &&
          error.message == 'identity_account_changed') {
        await _restoreIdentitySession(refreshToken);
      }
      if (error is AuthException) rethrow;
      throw AuthException(_mapIdentityError(error));
    }
  }

  @override
  Future<void> unlinkIdentity({required String identityId}) async {
    _guard;
    final uid = await _consumeRecentIdentityProof();
    final refreshToken = _nonEmpty(_client.auth.currentSession?.refreshToken);
    if (_client.auth.currentUser?.id != uid || refreshToken == null) {
      throw const AuthException('identity_account_changed');
    }
    try {
      final client = _client;
      final identities = await client.auth.getUserIdentities();
      if (client.auth.currentUser?.id != uid) {
        throw const AuthException('identity_account_changed');
      }
      if (identities.length < 2) {
        throw const AuthException('identity_last_method');
      }
      final identity = identities.where(
        (candidate) =>
            candidate.identityId == identityId && candidate.userId == uid,
      );
      if (identity.length != 1) {
        throw const AuthException('identity_not_owned');
      }
      await client.auth.unlinkIdentity(identity.single);
      final remaining = await client.auth.getUserIdentities();
      if (client.auth.currentUser?.id != uid) {
        throw const AuthException('identity_account_changed');
      }
      if (remaining.isEmpty ||
          remaining.any((candidate) => candidate.identityId == identityId)) {
        throw const AuthException('identity_unlink_incomplete');
      }
    } catch (error) {
      if (error is AuthException &&
          error.message == 'identity_account_changed') {
        await _restoreIdentitySession(refreshToken);
      }
      if (error is AuthException) rethrow;
      throw AuthException(_mapIdentityError(error));
    }
  }

  OAuthProvider _oauthProvider(String name) => switch (name) {
    'apple' => OAuthProvider.apple,
    'google' => OAuthProvider.google,
    _ => throw const AuthException('identity_provider_unsupported'),
  };

  Future<String> _consumeRecentIdentityProof() async {
    final userId = _identityProofUserId;
    final expiresAt = _identityProofExpiresAt;
    final refreshToken = _identityProofRefreshToken;
    _identityProofUserId = null;
    _identityProofExpiresAt = null;
    _identityProofRefreshToken = null;
    if (userId == null ||
        expiresAt == null ||
        refreshToken == null ||
        DateTime.now().isAfter(expiresAt)) {
      throw const AuthException('identity_reauthentication_required');
    }
    final user = _client.auth.currentUser;
    if (user == null || user.id != userId) {
      await _restoreIdentitySession(refreshToken);
      throw const AuthException('identity_account_changed');
    }
    await _requireCustomerAccount(userId);
    return userId;
  }

  Future<void> _restoreIdentitySession(String refreshToken) async {
    try {
      await _client.auth.setSession(refreshToken);
    } catch (_) {
      // Do not continue an identity operation after failed ownership recovery.
      throw const AuthException('identity_session_recovery_required');
    }
  }

  Future<bool> _startIdentityOAuthLink(
    SupabaseClient client,
    OAuthProvider provider,
    String redirectTo,
  ) => client.auth.linkIdentity(
    provider,
    redirectTo: redirectTo,
    authScreenLaunchMode: kIsWeb
        ? LaunchMode.platformDefault
        : LaunchMode.externalApplication,
  );

  Future<void> _waitForIdentityCallback(
    SupabaseClient client,
    String userId,
    Duration timeout,
  ) async {
    final completer = Completer<void>();
    late final StreamSubscription<AuthState> subscription;
    subscription = client.auth.onAuthStateChange.listen(
      (state) {
        if (state.event != AuthChangeEvent.signedIn &&
            state.event != AuthChangeEvent.userUpdated) {
          return;
        }
        final callbackUserId = state.session?.user.id;
        if (callbackUserId != null && callbackUserId != userId) {
          if (!completer.isCompleted) {
            completer.completeError(
              const AuthException('identity_account_changed'),
            );
          }
        } else if (callbackUserId == userId && !completer.isCompleted) {
          completer.complete();
        }
      },
      onError: (Object error, StackTrace stackTrace) {
        if (!completer.isCompleted) {
          completer.completeError(const AuthException('identity_link_failed'));
        }
      },
    );
    try {
      await completer.future.timeout(timeout);
    } on TimeoutException {
      throw const AuthException('identity_link_incomplete');
    } finally {
      await subscription.cancel();
    }
  }

  static String _mapIdentityError(Object error) {
    final text = error.toString().toLowerCase();
    if (text.contains('identity_already_exists') ||
        text.contains('identity already exists') ||
        text.contains('already linked')) {
      return 'identity_conflict';
    }
    if (text.contains('provider_not_enabled') ||
        text.contains('provider disabled') ||
        text.contains('manual linking')) {
      return 'identity_provider_unavailable';
    }
    if (text.contains('reauthentication')) {
      return 'identity_reauthentication_required';
    }
    return 'identity_link_failed';
  }

  Future<AuthUser> _signInWithAppleOAuth() async {
    final client = _client;
    final callback = Completer<User>();
    final subscription = client.auth.onAuthStateChange.listen((state) {
      if (state.event != AuthChangeEvent.signedIn) return;
      final user = state.session?.user;
      if (user != null && !callback.isCompleted) callback.complete(user);
    });
    try {
      final launched = await client.auth.signInWithOAuth(
        OAuthProvider.apple,
        redirectTo: AppConfig.appleOAuthRedirectUrl,
        authScreenLaunchMode: kIsWeb
            ? LaunchMode.platformDefault
            : LaunchMode.externalApplication,
      );
      if (!launched) throw const AuthException('apple_sign_in_unavailable');
      final user = await callback.future.timeout(_appleOAuthCallbackWait);
      return await _resolveAppleCustomerProfile(user);
    } on TimeoutException {
      throw const AuthException('apple_sign_in_incomplete');
    } on AuthException {
      rethrow;
    } catch (error) {
      throw AuthException(_mapAuthError(error));
    } finally {
      await subscription.cancel();
    }
  }

  String _socialMessage(String provider) =>
      '$provider sign-in is not configured yet. Add the provider in the '
      'Supabase dashboard and the matching Flutter SDK before enabling the '
      'button.';
}

class _PendingIdentityReauthentication {
  const _PendingIdentityReauthentication({
    required this.userId,
    required this.refreshToken,
    this.email,
    this.phone,
  });

  final String userId;
  final String refreshToken;
  final String? email;
  final String? phone;
}
