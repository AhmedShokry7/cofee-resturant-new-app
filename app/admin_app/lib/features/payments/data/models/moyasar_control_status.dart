enum ControlAvailability { configured, enabled, verified, unavailable, unknown }

enum WorkerHealth {
  healthy,
  running,
  pending,
  delayed,
  failed,
  disabled,
  unknown,
}

class MoyasarMethodStatus {
  const MoyasarMethodStatus({
    required this.code,
    required this.databaseEnabled,
    required this.online,
    required this.requiresSavedCard,
    this.serverEnabled,
    this.merchantVerified = false,
    this.configurationMismatch = false,
  });

  final String code;
  final bool databaseEnabled;
  final bool online;
  final bool requiresSavedCard;
  final bool? serverEnabled;
  final bool merchantVerified;
  final bool configurationMismatch;

  factory MoyasarMethodStatus.fromJson(Map<String, dynamic> json) {
    final server = json['server_enabled'];
    return MoyasarMethodStatus(
      code: (json['code'] ?? '').toString(),
      databaseEnabled: json['active'] == true,
      online: json['online'] == true,
      requiresSavedCard: json['requires_saved_card'] == true,
      serverEnabled: server is bool ? server : null,
      merchantVerified: json['merchant_verified'] == true,
      configurationMismatch: json['configuration_mismatch'] == true,
    );
  }
}

class MoyasarWorkerStatus {
  const MoyasarWorkerStatus({
    required this.name,
    required this.health,
    this.enabled,
    this.lastStartedAt,
    this.lastSucceededAt,
    this.nextExpectedAt,
    this.lastDuration,
  });

  final String name;
  final WorkerHealth health;
  final bool? enabled;
  final DateTime? lastStartedAt;
  final DateTime? lastSucceededAt;
  final DateTime? nextExpectedAt;
  final Duration? lastDuration;

  factory MoyasarWorkerStatus.fromJson(Map<String, dynamic> json) {
    DateTime? date(String key) =>
        DateTime.tryParse((json[key] ?? '').toString());
    final durationMs = json['last_duration_ms'];
    final health = switch (json['health']) {
      'healthy' => WorkerHealth.healthy,
      'running' => WorkerHealth.running,
      'pending' => WorkerHealth.pending,
      'delayed' => WorkerHealth.delayed,
      'failed' => WorkerHealth.failed,
      'disabled' => WorkerHealth.disabled,
      _ => WorkerHealth.unknown,
    };
    return MoyasarWorkerStatus(
      name: (json['worker'] ?? '').toString(),
      health: health,
      enabled: json['enabled'] is bool ? json['enabled'] as bool : null,
      lastStartedAt: date('last_started_at'),
      lastSucceededAt: date('last_succeeded_at'),
      nextExpectedAt: date('next_expected_at'),
      lastDuration: durationMs is num
          ? Duration(milliseconds: durationMs.toInt())
          : null,
    );
  }
}

class MoyasarWebhookReceipt {
  const MoyasarWebhookReceipt({
    required this.environment,
    required this.eventType,
    required this.providerEventId,
    required this.paymentReference,
    required this.authenticationOutcome,
    required this.processingOutcome,
    required this.duplicateCount,
    required this.failureClass,
    required this.reconciliationStatus,
    required this.receivedAt,
    required this.completedAt,
    required this.processingDuration,
  });

  final String environment;
  final String eventType;
  final String providerEventId;
  final String? paymentReference;
  final String authenticationOutcome;
  final String processingOutcome;
  final int duplicateCount;
  final String? failureClass;
  final String reconciliationStatus;
  final DateTime? receivedAt;
  final DateTime? completedAt;
  final Duration? processingDuration;

  factory MoyasarWebhookReceipt.fromJson(Map<String, dynamic> json) {
    final duration = json['processing_ms'];
    return MoyasarWebhookReceipt(
      environment: (json['environment'] ?? '').toString(),
      eventType: (json['event_type'] ?? '').toString(),
      providerEventId: (json['provider_event_id'] ?? '').toString(),
      paymentReference: _nullableString(json['payment_reference']),
      authenticationOutcome: (json['authentication_outcome'] ?? '').toString(),
      processingOutcome: (json['processing_outcome'] ?? '').toString(),
      duplicateCount: _integer(json['duplicate_count']),
      failureClass: _nullableString(json['failure_class']),
      reconciliationStatus: (json['reconciliation_status'] ?? 'unknown')
          .toString(),
      receivedAt: DateTime.tryParse((json['received_at'] ?? '').toString()),
      completedAt: DateTime.tryParse((json['completed_at'] ?? '').toString()),
      processingDuration: duration is num
          ? Duration(milliseconds: duration.toInt())
          : null,
    );
  }
}

class MoyasarControlStatus {
  const MoyasarControlStatus({
    required this.mode,
    required this.credentialsConfigured,
    required this.configurationVerifiedAt,
    required this.methods,
    required this.workers,
    required this.transactionCount,
    required this.refundCount,
    required this.settlementCount,
    required this.recoveryIssueCount,
    required this.settlementIssueCount,
    required this.webhookReceiptCount,
    required this.webhookFailureCount,
    required this.webhookDuplicateCount,
    required this.webhookVisible,
    required this.webhookReceipts,
    required this.notificationPendingCount,
    required this.notificationEventCount,
    required this.notificationDeliveryCount,
    required this.notificationsActivated,
    required this.suspended,
    required this.suspensionReason,
    required this.canManageMethods,
    required this.canManageSuspension,
    required this.canViewGlobalConfig,
    required this.canViewAudit,
    required this.webhookConfigured,
    required this.merchantCapabilities,
  });

  final String? mode;
  final bool? credentialsConfigured;
  final DateTime? configurationVerifiedAt;
  final List<MoyasarMethodStatus> methods;
  final List<MoyasarWorkerStatus> workers;
  final int transactionCount;
  final int refundCount;
  final int settlementCount;
  final int recoveryIssueCount;
  final int settlementIssueCount;
  final int webhookReceiptCount;
  final int webhookFailureCount;
  final int webhookDuplicateCount;
  final bool webhookVisible;
  final List<MoyasarWebhookReceipt> webhookReceipts;
  final int notificationPendingCount;
  final int notificationEventCount;
  final int notificationDeliveryCount;
  final bool? notificationsActivated;
  final bool? suspended;
  final String? suspensionReason;
  final bool canManageMethods;
  final bool canManageSuspension;
  final bool canViewGlobalConfig;
  final bool canViewAudit;
  final bool? webhookConfigured;
  final String? merchantCapabilities;

  factory MoyasarControlStatus.fromJson(Map<String, dynamic> json) {
    final configuration = _map(json['configuration']);
    final financial = _map(json['financial_records']);
    final webhook = _map(json['webhook']);
    final notifications = _map(json['notifications']);
    final suspension = _map(json['emergency_suspension']);
    final permissions = _map(json['permissions']);
    return MoyasarControlStatus(
      mode: _nullableString(configuration['mode']),
      credentialsConfigured: configuration['credentials_configured'] is bool
          ? configuration['credentials_configured'] as bool
          : null,
      configurationVerifiedAt: DateTime.tryParse(
        (configuration['verified_at'] ?? '').toString(),
      ),
      methods: [
        for (final row in _list(configuration['available_methods']))
          if (row is Map) MoyasarMethodStatus.fromJson(_map(row)),
      ],
      workers: [
        for (final row in _list(json['workers']))
          if (row is Map) MoyasarWorkerStatus.fromJson(_map(row)),
      ],
      transactionCount: _integer(financial['transactions']),
      refundCount: _integer(financial['refunds']),
      settlementCount: _integer(financial['settlements']),
      recoveryIssueCount: _integer(json['open_recovery_issues']),
      settlementIssueCount: _integer(json['open_settlement_issues']),
      webhookReceiptCount: _integer(webhook['receipts']),
      webhookFailureCount: _integer(webhook['failures']),
      webhookDuplicateCount: _integer(webhook['duplicates']),
      webhookVisible: webhook['visible'] == true,
      webhookReceipts: [
        for (final row in _list(webhook['recent']))
          if (row is Map) MoyasarWebhookReceipt.fromJson(_map(row)),
      ],
      notificationPendingCount: _integer(
        notifications['pending_delivery_events'],
      ),
      notificationEventCount: _integer(notifications['recorded_events']),
      notificationDeliveryCount: _integer(notifications['delivered_events']),
      notificationsActivated: notifications['activated'] is bool
          ? notifications['activated'] as bool
          : null,
      suspended: suspension['suspended'] is bool
          ? suspension['suspended'] as bool
          : null,
      suspensionReason: _nullableString(suspension['reason']),
      canManageMethods: permissions['manage_methods'] == true,
      canManageSuspension: permissions['manage_suspension'] == true,
      canViewGlobalConfig: permissions['view_global_config'] == true,
      canViewAudit: permissions['view_audit'] == true,
      webhookConfigured: configuration['webhook_configured'] is bool
          ? configuration['webhook_configured'] as bool
          : null,
      merchantCapabilities: _nullableString(
        configuration['merchant_capabilities'],
      ),
    );
  }
}

Map<String, dynamic> _map(Object? value) =>
    value is Map ? Map<String, dynamic>.from(value) : const <String, dynamic>{};

List _list(Object? value) => value is List ? value : const [];

int _integer(Object? value) => value is num ? value.toInt() : 0;

String? _nullableString(Object? value) {
  if (value is! String || value.trim().isEmpty) return null;
  return value.trim();
}
