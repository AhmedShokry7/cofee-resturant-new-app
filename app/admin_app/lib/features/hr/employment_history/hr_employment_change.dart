class HrEmploymentChange {
  const HrEmploymentChange({
    required this.id,
    required this.effectiveOn,
    required this.recordedAt,
    required this.eventType,
    required this.beforeValues,
    required this.afterValues,
    required this.actorName,
  });

  final String id;
  final DateTime effectiveOn;
  final DateTime recordedAt;
  final String eventType;
  final Map<String, Object?>? beforeValues;
  final Map<String, Object?> afterValues;
  final String actorName;

  factory HrEmploymentChange.fromJson(Map<String, dynamic> json) {
    DateTime date(Object? value, String field) {
      final parsed = DateTime.tryParse('$value');
      if (parsed == null) throw FormatException('Invalid $field');
      return parsed;
    }

    Map<String, Object?>? snapshot(Object? value) {
      if (value == null) return null;
      if (value is! Map) throw const FormatException('Invalid snapshot');
      return Map<String, Object?>.from(value);
    }

    final after = snapshot(json['after_values']);
    if (after == null) throw const FormatException('Missing after snapshot');
    return HrEmploymentChange(
      id: '${json['id'] ?? ''}',
      effectiveOn: date(json['effective_on'], 'effective date'),
      recordedAt: date(json['recorded_at'], 'recorded date'),
      eventType: '${json['event_type'] ?? ''}',
      beforeValues: snapshot(json['before_values']),
      afterValues: after,
      actorName: '${json['actor_name'] ?? ''}',
    );
  }
}
