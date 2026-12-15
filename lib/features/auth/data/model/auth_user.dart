import 'package:flutter/foundation.dart';

@immutable
class AuthUser {
  const AuthUser({
    required this.id,
    this.name,
    this.email,
    this.phone,
    this.contactPhone,
    this.phoneVerified = false,
    this.avatarUrl,
    this.emailVerified = false,
  });

  final String id;
  final String? name;
  final String? email;
  final String? phone;

  /// Customer-supplied fulfillment contact. Its presence never means ownership
  /// was proven; [phone] remains reserved for a verified Auth phone.
  final String? contactPhone;
  final bool phoneVerified;
  final String? avatarUrl;
  final bool emailVerified;

  /// Profile completion is independent of provider verification and purchase
  /// eligibility. A missing contact number is requested only at fulfillment.
  bool get needsOptionalNameCompletion => name == null || name!.trim().isEmpty;
}
