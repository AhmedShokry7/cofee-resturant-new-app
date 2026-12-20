/// Namespace for local Customer AI data.
///
/// Account data is keyed by the authenticated Supabase UID. Guest data has its
/// own namespace and can never be read as an account's history. The old v1
/// unscoped keys are deliberately not migrated because their owner is unknown.
class AssistantStorageScope {
  const AssistantStorageScope._(this.userId);

  const AssistantStorageScope.guest() : userId = null;

  factory AssistantStorageScope.user(String userId) {
    final normalized = userId.trim();
    if (normalized.isEmpty) return const AssistantStorageScope.guest();
    return AssistantStorageScope._(normalized);
  }

  final String? userId;

  bool get isGuest => userId == null;

  String keyFor(String legacyKey) {
    final owner = isGuest ? 'guest' : 'user_${Uri.encodeComponent(userId!)}';
    final currentKey = legacyKey.endsWith('_v1')
        ? '${legacyKey.substring(0, legacyKey.length - 3)}_v2'
        : '${legacyKey}_v2';
    return '${currentKey}_$owner';
  }
}
