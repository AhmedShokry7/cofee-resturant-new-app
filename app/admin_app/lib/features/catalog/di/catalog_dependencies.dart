import 'package:admin_app/core/catalog/catalog_data.dart';
import 'package:admin_app/core/services/postgres_changes_feed.dart';
import 'package:admin_app/core/services/supabase_service.dart';
import 'package:admin_app/features/catalog/data/services/catalog_realtime_feed.dart';
import 'package:admin_app/features/catalog/data/repositories/admin_product_repository.dart';

/// نقطة تركيب اعتمادات فيتشر الكتالوج داخل الفيتشر نفسه،
/// فلا تستورد طبقة العرض `data/repositories` مباشرة.
abstract final class CatalogDependencies {
  CatalogDependencies._();

  static CatalogData? _catalog;

  /// نسخة مشتركة من العقد تُبنى عند أول استخدام.
  static CatalogData get catalog => _catalog ??= AdminProductRepository();

  /// Catalogue rows are delivered only as change hints; the screen reloads
  /// its permission-checked snapshot after a change or successful reconnect.
  static PostgresChangesFeed? newLiveFeed() =>
      SupabaseService.isReady ? CatalogRealtimeFeed() : null;
}
