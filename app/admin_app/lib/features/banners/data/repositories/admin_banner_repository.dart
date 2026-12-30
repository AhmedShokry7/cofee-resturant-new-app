import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:admin_app/core/config/app_config.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/models/admin_product_image.dart';
import 'package:admin_app/core/services/supabase_service.dart';
import 'package:admin_app/features/banners/domain/entities/admin_banner.dart';
import 'package:admin_app/features/banners/domain/repositories/banner_repository.dart';

class AdminBannerRepository implements BannerRepository {
  AdminBannerRepository([this._client]);

  final SupabaseClient? _client;

  SupabaseClient get _supabase => _client ?? SupabaseService.client;

  @override
  Future<List<AdminBanner>> loadBanners() async {
    final rows = await _supabase.from('banners').select().order('sort_order');
    final banners = (rows as List)
        .whereType<Map>()
        .map((row) => AdminBanner.fromJson(Map<String, dynamic>.from(row)))
        .toList(growable: false);
    if (banners.isEmpty) return banners;
    final ids = banners.map((banner) => banner.id).toList(growable: false);
    // Banner links were added after the original banners table. Keep the
    // directory usable when that optional migration is absent or PostgREST's
    // schema cache has not picked it up yet; base banner read errors still
    // propagate normally.
    final links = await Future.wait([
      _loadOptionalLinkRows(
        () => _supabase
            .schema('marketing')
            .from('banner_products')
            .select('banner_id,product_id,sort_order')
            .inFilter('banner_id', ids)
            .order('sort_order'),
      ),
      _loadOptionalLinkRows(
        () => _supabase
            .schema('marketing')
            .from('banner_categories')
            .select('banner_id,category_id,sort_order')
            .inFilter('banner_id', ids)
            .order('sort_order'),
      ),
    ]);
    final productsByBanner = <String, List<String>>{};
    final categoriesByBanner = <String, List<String>>{};
    for (final row in links[0]) {
      productsByBanner
          .putIfAbsent(row['banner_id'].toString(), () => <String>[])
          .add(row['product_id'].toString());
    }
    for (final row in links[1]) {
      categoriesByBanner
          .putIfAbsent(row['banner_id'].toString(), () => <String>[])
          .add(row['category_id'].toString());
    }
    return banners
        .map(
          (banner) => banner.copyWith(
            linkedProductIds: productsByBanner[banner.id] ?? const <String>[],
            linkedCategoryIds:
                categoriesByBanner[banner.id] ?? const <String>[],
          ),
        )
        .toList(growable: false);
  }

  Future<List<Map<String, dynamic>>> _loadOptionalLinkRows(
    Future<List<Map<String, dynamic>>> Function() query,
  ) async {
    try {
      return await query();
    } on PostgrestException catch (error) {
      // PGRST205: relation missing from PostgREST's schema cache.
      // PGRST106: requested schema is not exposed.
      // 42P01: relation does not exist in the database.
      // 42703 / PGRST204: a link-table column is missing in an older schema.
      // These tables only enrich the banner cards; none should blank the page.
      if (_isUnavailableOptionalLinkSchema(error)) {
        return const <Map<String, dynamic>>[];
      }
      rethrow;
    }
  }

  bool _isUnavailableOptionalLinkSchema(PostgrestException error) => const {
    'PGRST205',
    'PGRST106',
    '42P01',
    '42703',
    'PGRST204',
  }.contains(error.code);

  @override
  Future<AdminBanner> createBanner(AdminBanner banner) async {
    final response = await _supabase
        .from('banners')
        .insert(banner.toJson())
        .select()
        .single();
    final created = AdminBanner.fromJson(Map<String, dynamic>.from(response));
    if (banner.linkedProductIds.isNotEmpty ||
        banner.linkedCategoryIds.isNotEmpty) {
      await saveBannerLinks(
        bannerId: created.id,
        productIds: banner.linkedProductIds,
        categoryIds: banner.linkedCategoryIds,
      );
    }
    return created.copyWith(
      linkedProductIds: banner.linkedProductIds,
      linkedCategoryIds: banner.linkedCategoryIds,
    );
  }

  @override
  Future<void> updateBanner(AdminBanner banner) async {
    await _supabase.from('banners').update(banner.toJson()).eq('id', banner.id);
    await saveBannerLinks(
      bannerId: banner.id,
      productIds: banner.linkedProductIds,
      categoryIds: banner.linkedCategoryIds,
    );
  }

  @override
  Future<void> saveBannerLinks({
    required String bannerId,
    required List<String> productIds,
    required List<String> categoryIds,
  }) async {
    await Future.wait([
      _deleteOptionalLinkRows(
        () => _supabase
            .schema('marketing')
            .from('banner_products')
            .delete()
            .eq('banner_id', bannerId),
      ),
      _deleteOptionalLinkRows(
        () => _supabase
            .schema('marketing')
            .from('banner_categories')
            .delete()
            .eq('banner_id', bannerId),
      ),
    ]);
    if (productIds.isNotEmpty) {
      await _supabase.schema('marketing').from('banner_products').insert([
        for (var i = 0; i < productIds.length; i++)
          {'banner_id': bannerId, 'product_id': productIds[i], 'sort_order': i},
      ]);
    }
    if (categoryIds.isNotEmpty) {
      await _supabase.schema('marketing').from('banner_categories').insert([
        for (var i = 0; i < categoryIds.length; i++)
          {
            'banner_id': bannerId,
            'category_id': categoryIds[i],
            'sort_order': i,
          },
      ]);
    }
  }

  Future<void> _deleteOptionalLinkRows(Future<dynamic> Function() query) async {
    try {
      await query();
    } on PostgrestException catch (error) {
      // A banner with no selected links can still be edited when the optional
      // link-table migration is unavailable. Link inserts below remain strict.
      if (_isUnavailableOptionalLinkSchema(error)) return;
      rethrow;
    }
  }

  @override
  Future<void> deleteBanner(String id) async {
    await _supabase.from('banners').delete().eq('id', id);
  }

  @override
  Future<void> setPublished(String id, bool value) async {
    await _supabase
        .from('banners')
        .update({'is_published': value})
        .eq('id', id);
  }

  @override
  Future<void> updateBannerImage(String bannerId, String? imageUrl) async {
    await _supabase
        .from('banners')
        .update({'image_url': imageUrl})
        .eq('id', bannerId);
  }

  @override
  Future<String> uploadBannerImage({
    String? bannerId,
    required Uint8List bytes,
    required String fileName,
    required String contentType,
  }) async {
    if (bytes.isEmpty) throw Exception(S.imageIsEmpty);
    if (bytes.length > adminImageMaxBytes) {
      throw Exception(S.imageTooLarge);
    }
    final extension = _extensionOf(fileName);
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final path = 'products/banners/${bannerId ?? 'new'}/$stamp$extension';

    await _supabase.storage
        .from('product-images')
        .uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: contentType, upsert: false),
        );

    final url =
        '${AppConfig.supabaseUrl}/storage/v1/object/public/product-images/$path';

    if (bannerId != null) {
      await updateBannerImage(bannerId, url);
    }
    return url;
  }

  @override
  Future<void> deleteBannerImageFile(String? imageUrl) async {
    if (imageUrl == null || imageUrl.trim().isEmpty) return;
    final marker = '/product-images/';
    final idx = imageUrl.indexOf(marker);
    if (idx < 0) return;
    final path = imageUrl.substring(idx + marker.length);
    try {
      await _supabase.storage.from('product-images').remove([path]);
    } catch (_) {}
  }

  String _extensionOf(String fileName) {
    final name = fileName.toLowerCase();
    for (final ext in ['.jpg', '.jpeg', '.png', '.webp']) {
      if (name.endsWith(ext)) return ext == '.jpeg' ? '.jpg' : ext;
    }
    return '.jpg';
  }
}
