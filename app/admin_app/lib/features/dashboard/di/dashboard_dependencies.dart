import 'package:admin_app/core/services/postgres_changes_feed.dart';
import 'package:admin_app/core/services/supabase_service.dart';
import 'package:admin_app/features/dashboard/data/repositories/admin_dashboard_repository.dart';
import 'package:admin_app/features/dashboard/domain/repositories/dashboard_repository.dart';

/// نقطة تركيب اعتمادات لوحة التحكم داخل الفيتشر نفسه، فلا تستورد طبقة العرض
/// `data/repositories` مباشرة.
abstract final class DashboardDependencies {
  DashboardDependencies._();

  static DashboardRepository? _repository;

  /// نسخة مشتركة من العقد تُبنى عند أول استخدام.
  static DashboardRepository get repository =>
      _repository ??= AdminDashboardRepository();

  /// Order writes from Checkout, POS, and staff actions all move the numbers
  /// on the dashboard. Reuse the shared reconnecting feed used by the shell.
  static PostgresChangesFeed? newLiveFeed() {
    if (!SupabaseService.isReady) return null;
    return PostgresChangesFeed(
      channelPrefix: 'admin-dashboard-live',
      tables: const <RealtimeTable>[RealtimeTable('orders', 'orders')],
    );
  }
}
