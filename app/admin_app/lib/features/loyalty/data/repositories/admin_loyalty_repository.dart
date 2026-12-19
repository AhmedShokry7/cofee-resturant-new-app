import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:admin_app/core/services/admin_avatar_links.dart';
import 'package:admin_app/core/services/supabase_service.dart';
import 'package:admin_app/features/loyalty/domain/entities/admin_loyalty_member.dart';
import 'package:admin_app/features/loyalty/domain/entities/admin_loyalty_overview.dart';
import 'package:admin_app/features/loyalty/domain/entities/admin_loyalty_reward.dart';
import 'package:admin_app/features/loyalty/domain/entities/admin_loyalty_reward_draft.dart';
import 'package:admin_app/features/loyalty/domain/entities/admin_loyalty_rule_draft.dart';
import 'package:admin_app/features/loyalty/domain/entities/admin_loyalty_target_option.dart';
import 'package:admin_app/features/loyalty/domain/entities/admin_loyalty_transaction.dart';
import 'package:admin_app/features/loyalty/domain/entities/admin_loyalty_tier_threshold.dart';
import 'package:admin_app/features/loyalty/domain/repositories/loyalty_repository.dart';

class AdminLoyaltyRepository implements LoyaltyRepository {
  AdminLoyaltyRepository([this._client]);

  final SupabaseClient? _client;

  SupabaseClient get _supabase => _client ?? SupabaseService.client;

  @override
  Future<AdminLoyaltyOverview> loadOverview() async {
    final response = await _supabase.rpc('admin_loyalty_overview');
    if (response is Map) {
      return AdminLoyaltyOverview.fromJson(Map<String, dynamic>.from(response));
    }
    return AdminLoyaltyOverview.empty;
  }

  @override
  Future<List<AdminLoyaltyReward>> loadRewards() async {
    final response = await _supabase.rpc('admin_loyalty_rewards');
    return _mapList(response, AdminLoyaltyReward.fromJson);
  }

  @override
  Future<List<AdminLoyaltyTargetOption>> loadTargetOptions() async {
    final response = await _supabase.rpc('admin_loyalty_reward_targets');
    return _mapList(response, AdminLoyaltyTargetOption.fromJson);
  }

  @override
  Future<List<AdminLoyaltyMember>> loadMembers() async {
    final response = await AdminAvatarLinks.signTree(
      await _supabase.rpc('admin_loyalty_members'),
      client: _supabase,
    );
    return _mapList(response, AdminLoyaltyMember.fromJson);
  }

  @override
  Future<LoyaltyPointsBalanceImportOutcome> setMemberPointsBalance({
    required String userId,
    required int pointsBalance,
    String? note,
  }) async {
    final response = await _supabase.rpc(
      'admin_set_loyalty_points_balance',
      params: {
        'p_user_id': userId,
        'p_points_balance': pointsBalance,
        'p_note': note,
      },
    );
    if (response is Map && response['ok'] == true) {
      return response['changed'] == false
          ? LoyaltyPointsBalanceImportOutcome.unchanged
          : LoyaltyPointsBalanceImportOutcome.updated;
    }
    return switch (_reason(response)) {
      'member_not_found' => LoyaltyPointsBalanceImportOutcome.memberNotFound,
      'invalid_balance' => LoyaltyPointsBalanceImportOutcome.invalidBalance,
      _ => LoyaltyPointsBalanceImportOutcome.failed,
    };
  }

  @override
  Future<AdminLoyaltyTransactionFeed> loadTransactions({
    int limit = 300,
  }) async {
    final response = await AdminAvatarLinks.signTree(
      await _supabase.rpc(
        'admin_loyalty_transactions',
        params: {'p_limit': limit},
      ),
      client: _supabase,
    );
    if (response is Map) {
      return AdminLoyaltyTransactionFeed.fromJson(
        Map<String, dynamic>.from(response),
      );
    }
    return AdminLoyaltyTransactionFeed.empty;
  }

  @override
  Future<List<AdminLoyaltyTierThreshold>> loadTierThresholds() async =>
      _mapList(
        await _supabase.rpc('admin_loyalty_tier_thresholds'),
        AdminLoyaltyTierThreshold.fromJson,
      );

  @override
  Future<LoyaltyTierSaveOutcome> saveTierThresholds(
    List<AdminLoyaltyTierThreshold> tiers,
  ) async {
    final response = await _supabase.rpc(
      'admin_save_loyalty_tier_thresholds',
      params: {
        'p_thresholds': [for (final tier in tiers) tier.toJson()],
      },
    );
    if (_isOk(response)) return LoyaltyTierSaveOutcome.saved;
    return switch (_reason(response)) {
      'invalid_thresholds' => LoyaltyTierSaveOutcome.invalidThresholds,
      _ => LoyaltyTierSaveOutcome.failed,
    };
  }

  @override
  Future<LoyaltyRuleSaveOutcome> saveRule(AdminLoyaltyRuleDraft draft) async {
    final response = await _supabase.rpc(
      'admin_save_loyalty_rule',
      params: {'p_rule': draft.toJson()},
    );
    if (_isOk(response)) return LoyaltyRuleSaveOutcome.saved;
    return switch (_reason(response)) {
      'invalid_rate' => LoyaltyRuleSaveOutcome.invalidRate,
      'invalid_value' => LoyaltyRuleSaveOutcome.invalidValue,
      'not_found' => LoyaltyRuleSaveOutcome.notFound,
      _ => LoyaltyRuleSaveOutcome.failed,
    };
  }

  @override
  Future<LoyaltyRewardSaveOutcome> saveReward(
    AdminLoyaltyRewardDraft draft,
  ) async {
    final response = await _supabase.rpc(
      'admin_save_loyalty_reward',
      params: {'p_reward': draft.toJson()},
    );
    if (_isOk(response)) return LoyaltyRewardSaveOutcome.saved;
    return switch (_reason(response)) {
      'duplicate_target' => LoyaltyRewardSaveOutcome.duplicateTarget,
      'invalid_target' => LoyaltyRewardSaveOutcome.invalidTarget,
      'invalid_type' => LoyaltyRewardSaveOutcome.invalidType,
      'target_unavailable' => LoyaltyRewardSaveOutcome.targetUnavailable,
      'invalid_points' => LoyaltyRewardSaveOutcome.invalidPoints,
      'invalid_stock' => LoyaltyRewardSaveOutcome.invalidStock,
      'not_found' => LoyaltyRewardSaveOutcome.notFound,
      _ => LoyaltyRewardSaveOutcome.failed,
    };
  }

  @override
  Future<LoyaltyRewardMutationOutcome> setRewardActive(
    String rewardId,
    bool active,
  ) async {
    final response = await _supabase.rpc(
      'admin_set_loyalty_reward_active',
      params: {'p_reward_id': rewardId, 'p_active': active},
    );
    if (_isOk(response)) return LoyaltyRewardMutationOutcome.success;
    return switch (_reason(response)) {
      'not_found' => LoyaltyRewardMutationOutcome.notFound,
      'target_unavailable' => LoyaltyRewardMutationOutcome.targetUnavailable,
      _ => LoyaltyRewardMutationOutcome.failed,
    };
  }

  @override
  Future<LoyaltyRewardMutationOutcome> deleteReward(String rewardId) async {
    final response = await _supabase.rpc(
      'admin_delete_loyalty_reward',
      params: {'p_reward_id': rewardId},
    );
    if (_isOk(response)) return LoyaltyRewardMutationOutcome.success;
    return switch (_reason(response)) {
      'not_found' => LoyaltyRewardMutationOutcome.notFound,
      'has_redemptions' => LoyaltyRewardMutationOutcome.hasRedemptions,
      _ => LoyaltyRewardMutationOutcome.failed,
    };
  }

  static bool _isOk(Object? response) =>
      response is Map && response['ok'] == true;

  static String _reason(Object? response) =>
      response is Map ? '${response['reason'] ?? ''}' : '';

  static List<T> _mapList<T>(
    Object? response,
    T Function(Map<String, dynamic> json) fromJson,
  ) {
    if (response is! List) return <T>[];
    return response
        .whereType<Map>()
        .map((row) => fromJson(Map<String, dynamic>.from(row)))
        .toList(growable: false);
  }
}
