int notificationInt(Object? value) => switch (value) {
  final num number => number.toInt(),
  final String text => int.tryParse(text) ?? 0,
  _ => 0,
};

double notificationDouble(Object? value) => switch (value) {
  final num number => number.toDouble(),
  final String text => double.tryParse(text) ?? 0,
  _ => 0,
};

DateTime? notificationDate(Object? value) {
  if (value is! String || value.trim().isEmpty) return null;
  return DateTime.tryParse(value)?.toLocal();
}

String? notificationText(Object? value) {
  if (value is! String) return null;
  final text = value.trim();
  return text.isEmpty ? null : text;
}

/// Keeps only stable error categories returned by RPCs. Older rows may contain
/// provider bodies, URLs, or tokens, so unknown text is always collapsed.
String? notificationErrorCode(Object? value) {
  final code = notificationText(value);
  if (code == null) return null;
  const safeCodes = {
    'no_address',
    'no_device_token',
    'push_disabled',
    'email_disabled',
    'type_disabled',
    'channel_not_targeted',
    'marketing_consent_required',
    'marketing_consent_revoked',
    'email_not_verified',
    'email_not_configured',
    'service_account_not_configured',
    'push_provider_failure',
    'email_provider_failure',
    'brevo_transport_failure',
    'push_delivery_internal_failure',
    'email_delivery_internal_failure',
    'delivery_failure',
  };
  if (safeCodes.contains(code) ||
      RegExp(r'^fcm_provider_rejected_[1-5][0-9]{2}$').hasMatch(code)) {
    return code;
  }
  return 'delivery_failure';
}

/// The pg_net error field can contain arbitrary transport diagnostics.
String? notificationWebhookErrorCode(Object? value) =>
    notificationText(value) == null ? null : 'webhook_failure';

Map<String, dynamic>? notificationMap(Object? value) {
  if (value is! Map) return null;
  return Map<String, dynamic>.from(value);
}

Map<String, dynamic> notificationPayload(Object? value) {
  final map = notificationMap(value);
  return map == null
      ? const <String, dynamic>{}
      : Map<String, dynamic>.unmodifiable(map);
}
