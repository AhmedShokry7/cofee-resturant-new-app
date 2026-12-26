import 'package:admin_app/core/services/admin_avatar_links.dart';
import 'package:admin_app/core/services/supabase_service.dart';
import 'package:admin_app/features/orders/domain/entities/admin_subscription_pickup.dart';

class AdminSubscriptionPickupRepository {
  const AdminSubscriptionPickupRepository({this.rpc});
  final Future<dynamic> Function(String, Map<String, dynamic>)? rpc;
  Future<dynamic> _call(String name, Map<String, dynamic> params) =>
      (rpc?.call(name, params) ??
              SupabaseService.client.rpc(name, params: params))
          .timeout(const Duration(seconds: 20));
  Future<List<AdminSubscriptionPickup>> list({
    String? branchId,
    String? status,
  }) async {
    // Avatar paths live in the private bucket: exchange them for signed
    // display URLs here, like the orders directory does, so the entity
    // only ever carries something the avatar widget can actually show.
    final response = await AdminAvatarLinks.signTree(
      await _call('staff_subscription_pickup_requests', {
        'p_branch_id': branchId,
        'p_status': status,
        'p_limit': 100,
      }),
    );
    return [
      for (final row in response as List)
        AdminSubscriptionPickup.fromJson(Map<String, dynamic>.from(row as Map)),
    ];
  }

  Future<AdminSubscriptionPickup> update(
    String id,
    String status, {
    String? pickupCode,
  }) async => AdminSubscriptionPickup.fromJson(
    Map<String, dynamic>.from(
      await _call('update_subscription_pickup_request', {
        'p_request_id': id,
        'p_status': status,
        'p_pickup_code': ?pickupCode,
      }) as Map,
    ),
  );
}
