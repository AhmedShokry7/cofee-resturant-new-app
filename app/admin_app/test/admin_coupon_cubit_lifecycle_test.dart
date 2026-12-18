import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:admin_app/features/coupons/domain/entities/admin_coupon.dart';
import 'package:admin_app/features/coupons/domain/entities/admin_coupon_draft.dart';
import 'package:admin_app/features/coupons/domain/entities/admin_coupon_metrics.dart';
import 'package:admin_app/features/coupons/domain/entities/admin_coupon_targets.dart';
import 'package:admin_app/features/coupons/domain/repositories/coupon_repository.dart';
import 'package:admin_app/features/coupons/presentation/manager/admin_coupon_cubit.dart';

class _DeferredCouponRepository implements CouponRepository {
  final coupons = Completer<List<AdminCoupon>>();
  final targets = Completer<AdminCouponTargets>();

  @override
  Future<List<AdminCoupon>> loadCoupons() => coupons.future;

  @override
  Future<AdminCouponMetrics> loadMetrics() async => AdminCouponMetrics.empty;

  @override
  Future<AdminCouponTargets> loadTargets() => targets.future;

  @override
  Future<CouponSaveOutcome> saveCoupon(AdminCouponDraft draft) async =>
      CouponSaveOutcome.failed;

  @override
  Future<CouponMutationOutcome> setCouponActive(
    String couponId,
    bool active,
  ) async => CouponMutationOutcome.failed;

  @override
  Future<CouponMutationOutcome> deleteCoupon(String couponId) async =>
      CouponMutationOutcome.failed;
}

void main() {
  test('a coupon directory read completing after close is ignored', () async {
    final repository = _DeferredCouponRepository();
    final cubit = AdminCouponCubit(repository: repository);
    final load = cubit.load();
    await cubit.close();

    repository.coupons.complete(const <AdminCoupon>[]);
    await load;

    expect(cubit.isClosed, isTrue);
  });

  test('a coupon directory error after close is ignored', () async {
    final repository = _DeferredCouponRepository();
    final cubit = AdminCouponCubit(repository: repository);
    final load = cubit.load();
    await cubit.close();

    repository.coupons.completeError(StateError('late catalog failure'));
    await load;

    expect(cubit.isClosed, isTrue);
  });

  test('a coupon target read completing after close is ignored', () async {
    final repository = _DeferredCouponRepository();
    final cubit = AdminCouponCubit(repository: repository);
    final load = cubit.loadTargets();
    await cubit.close();

    repository.targets.complete(const AdminCouponTargets());
    await load;

    expect(cubit.isClosed, isTrue);
  });

  test('a coupon target error after close is ignored', () async {
    final repository = _DeferredCouponRepository();
    final cubit = AdminCouponCubit(repository: repository);
    final load = cubit.loadTargets();
    await cubit.close();

    repository.targets.completeError(StateError('late target failure'));
    await load;

    expect(cubit.isClosed, isTrue);
  });
}
