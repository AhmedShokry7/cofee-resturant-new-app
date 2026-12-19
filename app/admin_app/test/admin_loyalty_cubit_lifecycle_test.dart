import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:admin_app/features/loyalty/domain/entities/admin_loyalty_member.dart';
import 'package:admin_app/features/loyalty/domain/entities/admin_loyalty_overview.dart';
import 'package:admin_app/features/loyalty/domain/entities/admin_loyalty_reward.dart';
import 'package:admin_app/features/loyalty/domain/entities/admin_loyalty_reward_draft.dart';
import 'package:admin_app/features/loyalty/domain/entities/admin_loyalty_reward_type.dart';
import 'package:admin_app/features/loyalty/domain/entities/admin_loyalty_rule_draft.dart';
import 'package:admin_app/features/loyalty/domain/entities/admin_loyalty_target_option.dart';
import 'package:admin_app/features/loyalty/domain/entities/admin_loyalty_transaction.dart';
import 'package:admin_app/features/loyalty/domain/entities/admin_loyalty_tier_threshold.dart';
import 'package:admin_app/features/loyalty/domain/repositories/loyalty_repository.dart';
import 'package:admin_app/features/loyalty/presentation/manager/admin_loyalty_cubit.dart';

class _DeferredLoyaltyRepository implements LoyaltyRepository {
  final save = Completer<LoyaltyRewardSaveOutcome>();
  final setActive = Completer<LoyaltyRewardMutationOutcome>();
  final delete = Completer<LoyaltyRewardMutationOutcome>();
  int readCalls = 0;

  @override
  Future<AdminLoyaltyOverview> loadOverview() async {
    readCalls++;
    return AdminLoyaltyOverview.empty;
  }

  @override
  Future<List<AdminLoyaltyReward>> loadRewards() async {
    readCalls++;
    return const [];
  }

  @override
  Future<List<AdminLoyaltyMember>> loadMembers() async {
    readCalls++;
    return const [];
  }

  @override
  Future<LoyaltyPointsBalanceImportOutcome> setMemberPointsBalance({
    required String userId,
    required int pointsBalance,
    String? note,
  }) async => LoyaltyPointsBalanceImportOutcome.updated;

  @override
  Future<AdminLoyaltyTransactionFeed> loadTransactions({
    int limit = 300,
  }) async {
    readCalls++;
    return AdminLoyaltyTransactionFeed.empty;
  }

  @override
  Future<List<AdminLoyaltyTierThreshold>> loadTierThresholds() async {
    readCalls++;
    return const [];
  }

  @override
  Future<LoyaltyTierSaveOutcome> saveTierThresholds(
    List<AdminLoyaltyTierThreshold> tiers,
  ) async => LoyaltyTierSaveOutcome.saved;

  @override
  Future<List<AdminLoyaltyTargetOption>> loadTargetOptions() async {
    readCalls++;
    return const [];
  }

  @override
  Future<LoyaltyRuleSaveOutcome> saveRule(AdminLoyaltyRuleDraft draft) async =>
      LoyaltyRuleSaveOutcome.saved;

  @override
  Future<LoyaltyRewardSaveOutcome> saveReward(AdminLoyaltyRewardDraft draft) =>
      save.future;

  @override
  Future<LoyaltyRewardMutationOutcome> setRewardActive(
    String rewardId,
    bool active,
  ) => setActive.future;

  @override
  Future<LoyaltyRewardMutationOutcome> deleteReward(String rewardId) =>
      delete.future;
}

void main() {
  test('loyalty save finishing after close does not refresh state', () async {
    final repository = _DeferredLoyaltyRepository();
    final cubit = AdminLoyaltyCubit(repository: repository);
    final save = cubit.saveReward(
      const AdminLoyaltyRewardDraft(
        type: AdminLoyaltyRewardType.product,
        targetId: 'p1',
        pointsCost: 10,
      ),
    );
    await cubit.close();
    final closedState = cubit.state;

    repository.save.complete(LoyaltyRewardSaveOutcome.saved);
    expect(await save, LoyaltyRewardSaveOutcome.saved);
    expect(repository.readCalls, 0);
    expect(identical(cubit.state, closedState), isTrue);
  });

  test(
    'reward activation finishing after close does not refresh state',
    () async {
      final repository = _DeferredLoyaltyRepository();
      final cubit = AdminLoyaltyCubit(repository: repository);
      final mutation = cubit.setRewardActive('r1', true);
      await cubit.close();
      final closedState = cubit.state;

      repository.setActive.complete(LoyaltyRewardMutationOutcome.success);
      expect(await mutation, LoyaltyRewardMutationOutcome.success);
      expect(repository.readCalls, 0);
      expect(identical(cubit.state, closedState), isTrue);
    },
  );

  test(
    'reward deletion finishing after close does not refresh state',
    () async {
      final repository = _DeferredLoyaltyRepository();
      final cubit = AdminLoyaltyCubit(repository: repository);
      final mutation = cubit.deleteReward('r1');
      await cubit.close();
      final closedState = cubit.state;

      repository.delete.complete(LoyaltyRewardMutationOutcome.success);
      expect(await mutation, LoyaltyRewardMutationOutcome.success);
      expect(repository.readCalls, 0);
      expect(identical(cubit.state, closedState), isTrue);
    },
  );
}
