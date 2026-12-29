import 'dart:async';
import 'dart:collection';

import 'package:new_coffee/core/data/db_values.dart';
import 'package:new_coffee/core/services/supabase_read_service.dart';
import 'package:new_coffee/features/bundles/data/model/bundle_model.dart';
import 'package:new_coffee/features/categories/data/model/category_model.dart';
import 'package:new_coffee/features/home/data/model/banner_model.dart';
import 'package:new_coffee/features/home/data/model/banner_links.dart';
import 'package:new_coffee/features/home/data/repositories/banner_link_repository.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';
import 'package:new_coffee/features/menu/data/repositories/batch_product_repository.dart';
import 'package:new_coffee/features/menu/data/repositories/product_repository.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

/// Reads the catalogue from Supabase and sends searches through the quota
/// enforcing Edge boundary.
///
/// Talks to the `public` routing views created in 032 and to the RPCs in 035.
/// Those views are declared WITH (security_invoker = true), so every query here
/// runs under the caller's own role and the catalogue RLS policies decide the
/// rows. Nothing here needs a privileged key, and the service_role key is never
/// referenced.
class SupabaseProductRepository
    implements
        CatalogRepository,
        BatchProductRepository,
        ProductAvailabilityRepository,
        BannerLinkRepository {
  SupabaseProductRepository([SupabaseClient? client])
    : _client = client ?? SupabaseReadService.read;

  final SupabaseClient _client;
  final Map<String, Future<List<ProductModel>>> _productReadsInFlight = {};

  // Keep PostgREST `in` filters comfortably below common proxy URL limits.
  // A bounded worker count prevents a large related-product request from
  // turning into an unbounded burst of concurrent HTTP calls.
  static const _maxIdsPerRequest = 40;
  static const _maxConcurrentIdBatches = 3;
  // Search makes three sequential Auth/PostgREST calls against Zurich. The
  // default edge location was ap-south-1 for Saudi callers, adding a remote
  // round trip to each step. Use the query parameter rather than x-region so
  // browser preflights keep working with the function's existing CORS headers.
  static const _catalogSearchRegion = 'eu-central-2';
  static int _activeIdRequests = 0;
  static final Queue<Completer<void>> _idRequestWaiters =
      Queue<Completer<void>>();

  static Future<T> _withIdRequestLimit<T>(Future<T> Function() read) async {
    if (_activeIdRequests >= _maxConcurrentIdBatches) {
      final waiter = Completer<void>();
      _idRequestWaiters.addLast(waiter);
      await waiter.future;
      // The completing reader transfers its slot directly to this waiter.
    } else {
      _activeIdRequests++;
    }
    try {
      return await read();
    } finally {
      if (_idRequestWaiters.isNotEmpty) {
        _idRequestWaiters.removeFirst().complete();
      } else {
        _activeIdRequests--;
      }
    }
  }

  /// These helpers wrap idempotent GET/SELECT reads only. One delayed retry is
  /// enough to recover a short transport or server interruption without
  /// multiplying load during a sustained outage.
  static bool _isTransientReadError(Object error) {
    if (error is TimeoutException || error is http.ClientException) return true;
    if (error is PostgrestException) {
      final status = int.tryParse(error.code ?? '');
      return status == 408 ||
          status == 429 ||
          (status != null && status >= 500);
    }
    return false;
  }

  static List<List<String>> _idBatches(List<String> ids) {
    final unique = ids.toSet().toList(growable: false);
    return [
      for (var start = 0; start < unique.length; start += _maxIdsPerRequest)
        unique.sublist(
          start,
          start + _maxIdsPerRequest > unique.length
              ? unique.length
              : start + _maxIdsPerRequest,
        ),
    ];
  }

  Future<List<T>> _readIdBatches<T>(
    List<String> ids,
    Future<List<T>> Function(List<String> batch) read,
  ) async {
    final batches = _idBatches(ids);
    if (batches.isEmpty) return const [];
    final results = List<List<T>?>.filled(batches.length, null);
    var next = 0;
    Future<void> worker() async {
      while (true) {
        final index = next++;
        if (index >= batches.length) return;
        try {
          results[index] = await _withIdRequestLimit(
            () => read(batches[index]),
          );
        } catch (error) {
          if (!_isTransientReadError(error)) rethrow;
          await Future<void>.delayed(const Duration(milliseconds: 180));
          // No loop: a second failure propagates to the caller.
          results[index] = await _withIdRequestLimit(
            () => read(batches[index]),
          );
        }
      }
    }

    await Future.wait([
      for (var i = 0; i < _maxConcurrentIdBatches && i < batches.length; i++)
        worker(),
    ]);
    return [for (final result in results) ...?result];
  }

  // Explicit column lists instead of select('*'): the client asks for exactly
  // what its models read, so a future column on the table can never leak into
  // the app or break a parser by surprise.
  static const _productColumns =
      'id, category_id, sku, slug, name_ar, name_en, description_ar, '
      'description_en, base_price, compare_at_price, image_url, is_featured, '
      'discount_percentage, discount_starts_at, discount_ends_at, '
      'prep_minutes, calories, category_slug, category_name_ar, category_name_en, '
      // `public.products` intentionally omits `archived_at`; the underlying
      // catalog RLS policy already filters archived products for customers.
      'related_product_ids, allergens, is_active';

  static const _productImageColumns =
      'id, product_id, image_url, alt_ar, alt_en, is_primary, sort_order, fit, alignment';

  static const _optionGroupColumns =
      'id, code, name_ar, name_en, selection_type, min_select, max_select, '
      'is_required, sort_order, is_active';

  static const _optionValueColumns =
      'id, group_id, code, name_ar, name_en, price_delta, short_label, '
      'is_default, sort_order, is_active';

  static const _bundleColumns =
      'id, name_ar, name_en, description_ar, description_en, image_url, '
      'bundle_price, is_active, sort_order, period_type, auto_renew, '
      'starts_at, ends_at';

  static const _bundleItemColumns =
      'id, bundle_id, product_id, quantity, allow_options, sort_order, '
      'product:products(id, name_ar, name_en, image_url)';

  static const _categoryColumns =
      'id, slug, parent_id, name_ar, name_en, description_ar, description_en, '
      'image_url, icon_key, sort_order, is_active, created_at';

  /// Fallback for gateways that do not embed branch pricing in product rows.
  Future<Map<String, _BranchPrice>> _branchPrices(
    List<String> productIds,
    String? branchId,
  ) async {
    if (branchId == null || productIds.isEmpty) return {};
    final rows = await _readIdBatches(
      productIds,
      (batch) async => await _client
          .from('branch_product_pricing')
          .select(
            'product_id, price_override, is_available, unavailable_reason, '
            'discount_percentage, discount_starts_at, discount_ends_at, '
            'use_general_discount',
          )
          .eq('branch_id', branchId)
          .inFilter('product_id', batch),
    );

    return _parseBranchPrices(rows);
  }

  Map<String, _BranchPrice> _parseBranchPrices(
    List<Map<String, dynamic>> rows,
  ) => {
    for (final r in rows)
      r['product_id']?.toString() ?? '': _BranchPrice(
        priceOverride: Db.asDoubleOrNull(r['price_override']),
        isAvailable: r['is_available'] == true,
        reason: Db.textOrNull(r['unavailable_reason']),
        discountPercentage: Db.asDoubleOrNull(r['discount_percentage']),
        discountStartsAt: r['discount_starts_at'] == null
            ? null
            : DateTime.tryParse('${r['discount_starts_at']}'),
        discountEndsAt: r['discount_ends_at'] == null
            ? null
            : DateTime.tryParse('${r['discount_ends_at']}'),
        useGeneralDiscount: r['use_general_discount'] != false,
      ),
  };

  /// Reads published review rows for a page in one request, then attaches the
  /// summary to each product. Keeping this batched avoids an N+1 request per card.
  Future<List<ProductModel>> _withReviewSummaries(
    List<ProductModel> products,
  ) async {
    if (products.isEmpty) return products;
    final totals = await _reviewTotals(
      products.map((product) => product.id).toList(),
    );
    return _applyReviewTotals(products, totals);
  }

  /// Reads published review totals for [productIds] in one request. Depends
  /// only on the ids, so a caller can run it alongside other batch reads.
  Future<Map<String, (int count, int sum)>> _reviewTotals(
    List<String> productIds,
  ) async {
    // Zurich grants this view to authenticated users only. Guests previously
    // waited for a guaranteed 401 on every catalogue page, then discarded it.
    if (productIds.isEmpty || _client.auth.currentUser == null) {
      return const {};
    }
    try {
      final rows = await _readIdBatches(
        productIds,
        (batch) async => await _client
            .from('product_reviews')
            .select('product_id, rating')
            .inFilter('product_id', batch)
            .eq('is_published', true),
      );
      final totals = <String, (int count, int sum)>{};
      for (final row in rows) {
        final id = row['product_id']?.toString();
        if (id == null) continue;
        final previous = totals[id] ?? (0, 0);
        totals[id] = (previous.$1 + 1, previous.$2 + Db.asInt(row['rating']));
      }
      return totals;
    } catch (_) {
      // Reviews are optional decoration; a review read outage must not hide
      // otherwise valid catalogue results.
      return const {};
    }
  }

  List<ProductModel> _applyReviewTotals(
    List<ProductModel> products,
    Map<String, (int count, int sum)> totals,
  ) => products
      .map((product) {
        final summary = totals[product.id];
        if (summary == null) return product;
        return product.copyWith(
          reviewCount: summary.$1,
          averageRating: summary.$2 / summary.$1,
        );
      })
      .toList(growable: false);

  /// The price the server stores is rounded to two decimals
  /// (catalog.resolve_effective_price rounds with round(..., 2)).
  ///
  /// The client has to round the same way, otherwise the cart shows a total
  /// that is a fraction of a cent away from the invoice the server writes, and
  /// the checkout loses the coupon row when the two subtotals drift apart.
  static double _round2(double value) => double.parse(value.toStringAsFixed(2));

  bool _isActiveDiscount(double? percentage, DateTime? start, DateTime? end) {
    if (percentage == null || percentage <= 0) return false;
    final now = DateTime.now();
    if (start != null && now.isBefore(start)) return false;
    if (end != null && now.isAfter(end)) return false;
    return true;
  }

  ProductModel _withBranch(
    ProductModel product,
    Map<String, _BranchPrice> prices,
  ) {
    final override = prices[product.id];

    if (override == null) {
      final generalPct =
          _isActiveDiscount(
            product.discountPercentage,
            product.discountStartsAt,
            product.discountEndsAt,
          )
          ? product.discountPercentage!
          : 0.0;
      if (generalPct <= 0) {
        return product.copyWith(clearAppliedDiscountPercentage: true);
      }
      return product.copyWith(
        price: _round2(product.price * (1 - generalPct / 100.0)),
        oldPrice: product.price,
        appliedDiscountPercentage: generalPct,
      );
    }

    final regular = override.priceOverride ?? product.price;

    final branchPct =
        _isActiveDiscount(
          override.discountPercentage,
          override.discountStartsAt,
          override.discountEndsAt,
        )
        ? override.discountPercentage!
        : null;

    final generalPct =
        _isActiveDiscount(
          product.discountPercentage,
          product.discountStartsAt,
          product.discountEndsAt,
        )
        ? product.discountPercentage!
        : null;

    final pct =
        branchPct ?? (override.useGeneralDiscount ? (generalPct ?? 0.0) : 0.0);

    if (pct <= 0) {
      return product.copyWith(
        price: regular,
        clearAppliedDiscountPercentage: true,
        isAvailableAtBranch: override.isAvailable,
        branchUnavailableReason: override.reason,
        clearBranchUnavailableReason: override.reason == null,
      );
    }
    return product.copyWith(
      price: _round2(regular * (1 - pct / 100.0)),
      oldPrice: regular,
      appliedDiscountPercentage: pct,
      isAvailableAtBranch: override.isAvailable,
      branchUnavailableReason: override.reason,
      clearBranchUnavailableReason: override.reason == null,
    );
  }

  /// Builds a product from a search row.
  ///
  /// The row carries the price the server applied, the regular price it came
  /// from and the discount that produced it, so the product knows it really is
  /// discounted instead of guessing from two prices.
  ProductModel _fromRpcRow(Map<String, dynamic> row) {
    final effective = Db.asDouble(row['effective_price'] ?? row['base_price']);
    final regular = Db.asDoubleOrNull(row['regular_price']);
    final percent = Db.asDoubleOrNull(row['discount_percentage']) ?? 0;
    final discounted = percent > 0 && regular != null;
    return ProductModel(
      id: Db.text(row['id']),
      name:
          Db.textOrNull(row['name']) ??
          Db.textOrNull(row['name_en']) ??
          Db.textOrNull(row['name_ar']) ??
          '',
      nameAr: Db.textOrNull(row['name_ar']),
      nameEn: Db.textOrNull(row['name_en']),
      description:
          Db.textOrNull(row['description']) ??
          Db.textOrNull(row['description_en']) ??
          Db.textOrNull(row['description_ar']) ??
          '',
      descriptionAr: Db.textOrNull(row['description_ar']),
      descriptionEn: Db.textOrNull(row['description_en']),
      category: Db.textOrNull(row['category_name']) ?? '',
      categoryAr: Db.textOrNull(row['category_name_ar']),
      categoryEn: Db.textOrNull(row['category_name_en']),
      categoryId: Db.textOrNull(row['category_id']),
      categorySlug: Db.textOrNull(row['category_slug']) ?? '',
      slug: Db.textOrNull(row['slug']),
      price: effective,
      oldPrice: discounted ? regular : null,
      appliedDiscountPercentage: discounted ? percent : null,
      image: Db.textOrNull(row['image_url']) ?? '',
      isFeatured: row['rank'] != null,
      calories: row['calories'] == null ? null : Db.asInt(row['calories']),
    );
  }

  @override
  Future<List<ProductModel>> getProducts({
    String? branchId,
    String? categoryId,
    int limit = CatalogLimits.products,
    int offset = 0,
  }) {
    final key = '${branchId ?? ''}|${categoryId ?? ''}|$limit|$offset';
    final pending = _productReadsInFlight[key];
    if (pending != null) return pending;
    late final Future<List<ProductModel>> request;
    request =
        _readProducts(
          branchId: branchId,
          categoryId: categoryId,
          limit: limit,
          offset: offset,
        ).whenComplete(() {
          if (identical(_productReadsInFlight[key], request)) {
            _productReadsInFlight.remove(key);
          }
        });
    _productReadsInFlight[key] = request;
    return request;
  }

  Future<List<ProductModel>> _readProducts({
    String? branchId,
    String? categoryId,
    required int limit,
    required int offset,
  }) async {
    const gallery = 'product_images($_productImageColumns)';
    const branchColumns =
        'branch_product_pricing(product_id, branch_id, '
        'price_override, is_available, unavailable_reason, '
        'discount_percentage, discount_starts_at, discount_ends_at, '
        'use_general_discount)';
    final selectColumns = branchId == null
        ? '$_productColumns,$gallery'
        : '$_productColumns,$gallery,$branchColumns';
    final active = _client
        .from('products')
        .select(selectColumns)
        .eq('is_active', true);
    final inCategory = categoryId == null
        ? active
        : active.eq('category_id', categoryId);
    final atBranch = branchId == null
        ? inCategory
        : inCategory.eq('branch_product_pricing.branch_id', branchId);
    final rows = await atBranch
        .range(offset, offset + limit - 1)
        .order('sort_order', ascending: true);
    if (rows.isEmpty) return [];

    final productIds = rows.map((r) => r['id'].toString()).toList();

    // PostgREST embeds the gallery through the product relationship, so the
    // list's image metadata arrives in the first request. Older test/local
    // gateways that omit the embedded field retain the batched fallback.
    final hasEmbeddedImages = rows.every(
      (row) => row['product_images'] is List,
    );
    final Future<List<Map<String, dynamic>>> imageRowsFuture = hasEmbeddedImages
        ? Future.value([
            for (final row in rows)
              for (final image in row['product_images'] as List)
                Map<String, dynamic>.from(image as Map),
          ])
        : _readIdBatches(
            productIds,
            (batch) async => await _client
                .from('product_images')
                .select(_productImageColumns)
                .inFilter('product_id', batch)
                .order('sort_order', ascending: true),
          );

    final hasEmbeddedPrices =
        branchId != null &&
        rows.every((row) => row['branch_product_pricing'] is List);
    final pricesFuture = hasEmbeddedPrices
        ? Future.value(
            _parseBranchPrices([
              for (final row in rows)
                for (final price in row['branch_product_pricing'] as List)
                  Map<String, dynamic>.from(price as Map),
            ]),
          )
        : _branchPrices(productIds, branchId);

    // Review totals also need only the ids, so they join the same batch. The
    // read swallows its own errors, so it cannot fail the whole page.
    final reviewTotalsFuture = _reviewTotals(productIds);

    // eagerError keeps the previous error semantics: the first failure is
    // reported straight away, and the sibling's rejection is absorbed here
    // instead of surfacing as an unhandled asynchronous error.
    final results = await Future.wait<Object>(<Future<Object>>[
      imageRowsFuture,
      pricesFuture,
      reviewTotalsFuture,
    ], eagerError: true);
    final imageRows = results[0] as List<Map<String, dynamic>>;
    final prices = results[1] as Map<String, _BranchPrice>;
    final reviewTotals = results[2] as Map<String, (int count, int sum)>;

    // Map image records to product IDs as ProductImage objects.
    final imageMap = <String, List<ProductImage>>{};
    for (final row in imageRows) {
      final pid = row['product_id'].toString();
      imageMap
          .putIfAbsent(pid, () => [])
          .add(ProductImage.fromJson(Map<String, dynamic>.from(row)));
    }
    for (final images in imageMap.values) {
      images.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    }

    final products = rows
        .map((r) {
          final product = ProductModel.fromJson(r);
          final images = imageMap[r['id'].toString()] ?? [];
          final imageUrls = images.map((img) => img.url).toList();
          final primary = _determinePrimaryImage(images);
          final primaryImageUrl =
              primary?.url ??
              (product.image.trim().isEmpty ? null : product.image.trim());
          return product.copyWith(
            imageUrls: imageUrls.isNotEmpty ? imageUrls : const [],
            primaryImageUrl: primaryImageUrl,
            isPrimaryImageAvailable: primaryImageUrl != null,
            // The dashboard decides how the picture of the product is shown.
            imageFit: primary?.fit ?? 'cover',
            imageAlignment: primary?.alignment ?? 'center',
          );
        })
        .toList()
        .map((product) => _withBranch(product, prices))
        .toList();
    return _applyReviewTotals(products, reviewTotals);
  }

  @override
  Future<ProductModel?> getById(String id, {String? branchId}) async =>
      (await _loadWithImages(id, branchId: branchId))?.product;

  /// The product row together with the gallery that was read for it.
  ///
  /// The details screen needs both, and used to ask for the gallery a second
  /// time right after [getById] had already fetched it.
  Future<({ProductModel product, List<ProductImage> images})?> _loadWithImages(
    String id, {
    String? branchId,
  }) async {
    // None of the three reads needs another's payload: the gallery and the
    // branch row are both keyed by the product id we already hold. Running them
    // one after another made the details page wait for three round trips before
    // it could draw a single price.
    final rowsFuture = _client
        .from('products')
        .select(_productColumns)
        .eq('id', id)
        .eq('is_active', true)
        .limit(1);
    final imagesFuture = _productImages(id);
    final pricesFuture = _branchPrices([id], branchId);

    // One `Future.wait` rather than three awaits: it subscribes to all three
    // here, so a rejection that lands while the product row is still on its way
    // is reported to the caller instead of surfacing as an unobserved error.
    // eagerError keeps the first failure and absorbs its siblings.
    final results = await Future.wait<Object>(<Future<Object>>[
      rowsFuture,
      imagesFuture,
      pricesFuture,
    ], eagerError: true);

    final rows = results[0] as List<Map<String, dynamic>>;
    if (rows.isEmpty) return null;
    final images = results[1] as List<ProductImage>;
    final prices = results[2] as Map<String, _BranchPrice>;

    final product = _withPrimaryImage(
      ProductModel.fromJson(rows.first),
      images,
    );
    return (product: _withBranch(product, prices), images: images);
  }

  @override
  Future<List<ProductModel>> getByIds(
    List<String> ids, {
    String? branchId,
  }) async {
    final productIds = ids.toSet().toList(growable: false);
    if (productIds.isEmpty) return const [];

    final rows = await _readIdBatches(productIds, (batch) async {
      final result = await _client.rpc(
        'catalog_products_by_ids',
        params: <String, dynamic>{
          'p_product_ids': batch,
          'p_branch_id': ?branchId,
        },
        // This function is STABLE and performs no writes, so GET is safe on a
        // Supabase read replica endpoint as well as on the primary.
        get: true,
      ) as List;
      return result
          .map((row) => Map<String, dynamic>.from(row as Map))
          .toList();
    });
    if (rows.isEmpty) return const [];
    final productsById = <String, ProductModel>{};
    for (final row in rows) {
      final product = ProductModel.fromJson(
        Map<String, dynamic>.from(row['product'] as Map),
      );
      final rawImages = row['images'];
      final images = rawImages is List
          ? rawImages
                .whereType<Map>()
                .map(
                  (image) =>
                      ProductImage.fromJson(Map<String, dynamic>.from(image)),
                )
                .toList()
          : const <ProductImage>[];
      final imageUrls = images.map((image) => image.url).toList();
      final primary = _determinePrimaryImage(images);
      final primaryImageUrl =
          primary?.url ??
          (product.image.trim().isEmpty ? null : product.image.trim());
      // The server states the price it applied and the discount that
      // produced it, so the product knows it is discounted rather than
      // inferring it from two prices that may be a compare-at pair.
      final effective = Db.asDouble(
        row['effective_price'],
        fallback: product.price,
      );
      final regular = Db.asDoubleOrNull(row['regular_price']);
      final percent = Db.asDoubleOrNull(row['discount_percentage']) ?? 0;
      final discounted = percent > 0 && regular != null;
      productsById[product.id] = product.copyWith(
        price: effective,
        oldPrice: discounted ? regular : product.oldPrice,
        appliedDiscountPercentage: discounted ? percent : null,
        clearAppliedDiscountPercentage: !discounted,
        imageUrls: imageUrls,
        primaryImageUrl: primaryImageUrl,
        isPrimaryImageAvailable: primaryImageUrl != null,
        imageFit: primary?.fit ?? product.imageFit,
        imageAlignment: primary?.alignment ?? product.imageAlignment,
      );
    }
    // The RPC has no ordering contract. Restore caller order after merging
    // bounded batches, while retaining the prior one-copy-per-ID semantics.
    return [
      for (final id in productIds)
        if (productsById[id] != null) productsById[id]!,
    ];
  }

  @override
  Future<Set<String>> unavailableProductIds(
    List<String> ids, {
    required String branchId,
  }) async {
    final uniqueIds = ids.toSet().toList(growable: false);
    if (uniqueIds.isEmpty) return const <String>{};
    final rows = await _readIdBatches(
      uniqueIds,
      (batch) async => await _client
          .from('branch_product_pricing')
          .select('product_id,is_available')
          .eq('branch_id', branchId)
          .inFilter('product_id', batch),
    );
    return {
      for (final row in rows)
        if (row['is_available'] == false) row['product_id'].toString(),
    };
  }

  @override
  Future<ProductWithOptions?> getWithOptions(
    String id, {
    String? branchId,
  }) async {
    // The product row and its option bindings do not depend on each other, so
    // they are fetched together rather than one round trip after another.
    final loadedFuture = _loadWithImages(id, branchId: branchId);
    final linksFuture = _productOptionLinks(id);

    final loaded = await loadedFuture;
    final links = await linksFuture;
    if (loaded == null) return null;
    final product = loaded.product;
    final images = loaded.images;

    final bindingByGroup = {
      for (final link in links) link['group_id'].toString(): link,
    };
    final groupIds = bindingByGroup.keys.toList();
    if (groupIds.isEmpty) {
      return ProductWithOptions(product: product, images: images);
    }

    // Both reads are keyed by the same group ids, so neither waits for the
    // other: one round trip fetches the groups and their values together.
    // The pricing read is keyed by the product id already in hand, so it runs
    // in the same round trip rather than after the values come back.
    final groupRowsFuture = _client
        .from('option_groups')
        .select(_optionGroupColumns)
        .eq('is_active', true)
        .inFilter('id', groupIds);
    final valueRowsFuture = _client
        .from('option_values')
        .select(_optionValueColumns)
        .eq('is_active', true)
        .inFilter('group_id', groupIds);
    final pricingFuture = _optionValuePricing([id]);

    final optionResults = await Future.wait<Object>(<Future<Object>>[
      groupRowsFuture,
      valueRowsFuture,
      pricingFuture,
    ], eagerError: true);
    final groupRows = optionResults[0] as List<Map<String, dynamic>>;
    final valueRows = optionResults[1] as List<Map<String, dynamic>>;
    final overrides =
        (optionResults[2] as Map<String, Map<String, double>>)[id] ??
        const <String, double>{};

    final valuesByGroup = <String, List<OptionValue>>{};
    for (final v in valueRows) {
      final gid = v['group_id'].toString();
      valuesByGroup
          .putIfAbsent(gid, () => [])
          .add(_withResolvedDelta(OptionValue.fromJson(v), overrides));
    }
    for (final list in valuesByGroup.values) {
      list.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    }

    final groups = <OptionGroup>[];
    for (final g in groupRows) {
      final parsed = OptionGroup.fromJson(g);
      final values = valuesByGroup[g['id'].toString()] ?? const <OptionValue>[];
      if (values.isEmpty) continue;
      final binding = bindingByGroup[parsed.id];
      groups.add(
        effectiveProductOptionGroup(
          group: parsed,
          bindingIsRequired: binding?['is_required'] == true,
          bindingSortOrder: (binding?['sort_order'] as num?)?.toInt() ?? 0,
          values: values,
        ),
      );
    }
    groups.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

    return ProductWithOptions(product: product, groups: groups, images: images);
  }

  /// Option groups for many products, in four shared queries instead of six
  /// per product.
  ///
  /// The assistant reads this for the whole menu at once when it opens. The
  /// groups themselves (size, sugar, extras) are a small shared catalogue, so
  /// one pass over the bindings is enough to rebuild every product's list.
  ///
  /// The four reads do not depend on each other, so they run together: the
  /// bindings only need the product ids when the caller has them, the groups
  /// and values are global, and the price overrides cover every product at once.
  @override
  Future<Map<String, List<OptionGroup>>> getOptionsByProduct(
    List<String> productIds,
  ) async {
    if (productIds.isEmpty) {
      final all = await _optionsFor(const []);
      return all;
    }
    return _optionsFor(productIds);
  }

  /// Every option binding for the batch, read in pages.
  ///
  /// A fixed `limit(2000)` is not a complete read when the server caps a single
  /// response below 2,000 rows (PostgREST `max-rows`), so the bindings after
  /// that cap were silently dropped. Pages are ordered by a stable key and read
  /// until a short page ends them.
  Future<List<Map<String, dynamic>>> _allOptionLinks(
    List<String> productIds,
  ) async {
    const pageSize = 1000;
    Future<List<Map<String, dynamic>>> readPages(List<String>? batch) async {
      final rows = <Map<String, dynamic>>[];
      for (var offset = 0; ; offset += pageSize) {
        final base = _client
            .from('product_option_groups_effective')
            .select('product_id, group_id, sort_order, is_required');
        final filtered = batch == null
            ? base
            : base.inFilter('product_id', batch);
        final page = await filtered
            .order('product_id', ascending: true)
            .order('group_id', ascending: true)
            .range(offset, offset + pageSize - 1);
        rows.addAll(page);
        if (page.length < pageSize) return rows;
      }
    }

    if (productIds.isEmpty) return readPages(null);
    return _readIdBatches(productIds, (batch) => readPages(batch));
  }

  /// The option reads for the batch, side by side.
  Future<Map<String, List<OptionGroup>>> _optionsFor(
    List<String> productIds,
  ) async {
    final linksFuture = _allOptionLinks(productIds);
    final groupsFuture = _client
        .from('option_groups')
        .select(_optionGroupColumns)
        .eq('is_active', true);
    final valuesFuture = _client
        .from('option_values')
        .select(_optionValueColumns)
        .eq('is_active', true);
    final pricingFuture = _optionValuePricing(productIds);

    final links = await linksFuture;
    final groupRows = await groupsFuture;
    final valueRows = await valuesFuture;
    final pricingByProduct = await pricingFuture;

    final wanted = productIds.isEmpty ? null : productIds.toSet();
    final groupsById = <String, OptionGroup>{};
    for (final g in groupRows) {
      final parsed = OptionGroup.fromJson(g);
      groupsById[parsed.id] = OptionGroup(
        id: parsed.id,
        code: parsed.code,
        nameAr: parsed.nameAr,
        nameEn: parsed.nameEn,
        isSingleSelect: parsed.isSingleSelect,
        minSelect: parsed.minSelect,
        maxSelect: parsed.maxSelect,
        isRequired: parsed.isRequired,
        sortOrder: parsed.sortOrder,
        values: const [],
      );
    }
    final valuesByGroup = <String, List<OptionValue>>{};
    for (final v in valueRows) {
      final gid = v['group_id'].toString();
      valuesByGroup.putIfAbsent(gid, () => []).add(OptionValue.fromJson(v));
    }
    for (final list in valuesByGroup.values) {
      list.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    }

    final byProduct = <String, List<OptionGroup>>{};
    for (final link in links) {
      final productId = link['product_id'].toString();
      if (wanted != null && !wanted.contains(productId)) continue;
      final group = groupsById[link['group_id'].toString()];
      if (group == null) continue;
      final overrides = pricingByProduct[productId] ?? const <String, double>{};
      final defaults = valuesByGroup[group.id] ?? const <OptionValue>[];
      final values = overrides.isEmpty
          ? defaults
          : [for (final v in defaults) _withResolvedDelta(v, overrides)];
      byProduct
          .putIfAbsent(productId, () => [])
          .add(
            effectiveProductOptionGroup(
              group: group,
              bindingIsRequired: link['is_required'] == true,
              bindingSortOrder: (link['sort_order'] as num?)?.toInt() ?? 0,
              values: values,
            ),
          );
    }
    for (final list in byProduct.values) {
      list.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    }
    return byProduct;
  }

  /// The product with the picture it is shown with, and the way it is shown.
  ///
  /// The primary picture wins, otherwise the first picture by sort order. When
  /// the product has no picture rows the product-level image is the fallback.
  static ProductModel _withPrimaryImage(
    ProductModel product,
    List<ProductImage> images,
  ) {
    final imageUrls = images.map((image) => image.url).toList(growable: false);
    final primary = _determinePrimaryImage(images);
    final primaryImageUrl =
        primary?.url ??
        (product.image.trim().isEmpty ? null : product.image.trim());
    return product.copyWith(
      imageUrls: imageUrls,
      primaryImageUrl: primaryImageUrl,
      isPrimaryImageAvailable: primaryImageUrl != null,
      imageFit: primary?.fit ?? product.imageFit,
      imageAlignment: primary?.alignment ?? product.imageAlignment,
    );
  }

  Future<List<ProductImage>> _productImages(String productId) async {
    final rows = await _client
        .from('product_images')
        .select(_productImageColumns)
        .eq('product_id', productId)
        .order('sort_order', ascending: true);
    return rows.map(ProductImage.fromJson).toList();
  }

  /// The option groups bound to one product, with the per-product overrides the
  /// binding row carries.
  ///
  /// Read from `product_option_groups_effective`, not the raw binding table: a
  /// group the admin scoped to a category or to every product has no binding row
  /// for this product, and the server prices and validates it anyway (224).
  /// Reading the raw table would hide options the customer is allowed to choose.
  ///
  /// A method rather than the query builder at the call site: a PostgREST
  /// builder only sends its request when something listens to it, so holding it
  /// in a variable beside an `await` would have run this read after the product
  /// read instead of next to it.
  Future<List<Map<String, dynamic>>> _productOptionLinks(
    String productId,
  ) async => _client
      .from('product_option_groups_effective')
      .select('group_id, sort_order, is_required')
      .eq('product_id', productId);

  /// Per-product overrides of an option value's price delta (migration 229).
  ///
  /// The server adds the override, else the group default, so the local
  /// estimate has to know the same rows. One query for the whole batch: a
  /// menu or feed read costs one request, not one per product. An empty id
  /// list asks for the whole small table, matching the all-products option
  /// read. Absent rows simply mean the value keeps its group default.
  Future<Map<String, Map<String, double>>> _optionValuePricing(
    List<String> productIds,
  ) async {
    final rows = productIds.isEmpty
        ? await _client
              .from('product_option_value_pricing')
              .select('product_id, value_id, price_delta')
        : await _readIdBatches(
            productIds,
            (batch) async => await _client
                .from('product_option_value_pricing')
                .select('product_id, value_id, price_delta')
                .inFilter('product_id', batch),
          );

    final byProduct = <String, Map<String, double>>{};
    for (final r in rows) {
      final delta = Db.asDoubleOrNull(r['price_delta']);
      if (delta == null) continue;
      byProduct.putIfAbsent(
        r['product_id'].toString(),
        () => <String, double>{},
      )[r['value_id'].toString()] = delta;
    }
    return byProduct;
  }

  /// The value with this product's override applied, so every reader of
  /// [OptionValue.priceDelta] sees the resolved number without learning about
  /// the join. Returns the value unchanged when it has no override.
  static OptionValue _withResolvedDelta(
    OptionValue value,
    Map<String, double> overrides,
  ) {
    final delta = overrides[value.id];
    if (delta == null) return value;
    return OptionValue(
      id: value.id,
      code: value.code,
      nameAr: value.nameAr,
      nameEn: value.nameEn,
      priceDelta: delta,
      shortLabel: value.shortLabel,
      isDefault: value.isDefault,
      sortOrder: value.sortOrder,
    );
  }

  /// The picture the product is shown with, and the way it is shown.
  ///
  /// The picture is the one marked as primary, or the one with the lowest
  /// sort_order. The display settings come with it, so the product looks the
  /// same in the list, in the card and in the details.
  static ProductImage? _determinePrimaryImage(List<ProductImage> images) {
    // 1. Image explicitly marked as primary.
    final primary = images.firstWhere(
      (img) => img.isPrimary,
      orElse: () => ProductImage(url: '', isPrimary: false),
    );
    if (primary.isPrimary && primary.url.isNotEmpty) {
      return primary;
    }

    // 2. Otherwise, the image with the lowest sort_order.
    final sorted = images..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    if (sorted.isNotEmpty && sorted.first.url.isNotEmpty) {
      return sorted.first;
    }

    // 3. Fall back to the product-level image_url.
    return null;
  }

  /// Parses a `timestamptz` value from PostgREST into UTC. Null when absent
  /// or unparseable, which the publish-window check treats as "no bound".
  static DateTime? _asUtcDate(Object? value) {
    if (value == null) return null;
    final parsed = DateTime.tryParse(value.toString());
    if (parsed == null) return null;
    return parsed.isUtc ? parsed : parsed.toUtc();
  }

  @override
  Future<List<ProductModel>> search(
    String query, {
    String? branchId,
    String? categoryId,
    double? minPrice,
    double? maxPrice,
    String sort = 'relevance',
    int limit = CatalogLimits.search,
    int offset = 0,
  }) async {
    final response = await _client.functions.invoke(
      'catalog-search',
      queryParameters: const {'forceFunctionRegion': _catalogSearchRegion},
      body: {
        'query': query.trim().isEmpty ? null : query.trim(),
        'branchId': branchId,
        'categoryId': categoryId,
        'minPrice': minPrice,
        'maxPrice': maxPrice,
        'sort': sort,
        'page': (offset ~/ limit) + 1,
        'pageSize': limit,
      },
    );
    if (response.data is! List) {
      throw const FormatException('Invalid catalogue search response');
    }
    final products = (response.data as List)
        .map((r) => _fromRpcRow(r as Map<String, dynamic>))
        .toList();
    return _withReviewSummaries(products);
  }

  @override
  Future<List<FeaturedProduct>> getFeatured({
    String? branchId,
    int limit = CatalogLimits.featured,
  }) async {
    final rows = await _client.rpc(
      'get_featured',
      params: {
        // p_branch_id has no default on the server, so it must always be sent.
        // Passing null explicitly is different from omitting the key: omission
        // makes PostgREST fail to match the signature (PGRST202).
        'p_branch_id': branchId,
        'p_limit': limit,
      },
    );
    return (rows as List).map((r) {
      final m = r as Map<String, dynamic>;
      return FeaturedProduct(
        productId: Db.text(m['product_id']),
        nameAr: Db.text(m['name_ar']),
        nameEn: Db.text(m['name_en']),
        imageUrl: Db.textOrNull(m['image_url']),
        effectivePrice: Db.asDouble(m['effective_price']),
        source: Db.text(m['source'], 'manual'),
        categoryAr: Db.textOrNull(m['category_name_ar']),
        categoryEn: Db.textOrNull(m['category_name_en']),
        regularPrice: Db.asDoubleOrNull(m['regular_price']),
        discountPercentage: Db.asDoubleOrNull(m['discount_percentage']) ?? 0,
      );
    }).toList();
  }

  @override
  Future<List<BestSeller>> getBestSellers({
    String? branchId,
    Duration period = const Duration(days: 30),
    int limit = CatalogLimits.bestSellers,
  }) async {
    final rows = await _client.rpc(
      'get_best_sellers',
      params: {
        'p_branch_id': branchId,
        'p_period': '${period.inDays} days',
        'p_limit': limit,
      },
    );
    return (rows as List).map((r) {
      final m = r as Map<String, dynamic>;
      return BestSeller(
        productId: Db.text(m['product_id']),
        nameAr: Db.text(m['name_ar']),
        nameEn: Db.text(m['name_en']),
        imageUrl: Db.textOrNull(m['image_url']),
        unitsSold: Db.asInt(m['units_sold']),
        revenue: Db.asDouble(m['revenue']),
      );
    }).toList();
  }

  @override
  Future<ResolvedPrice?> resolvePrice(
    String productId, {
    String? branchId,
    List<String> optionValueIds = const [],
  }) async {
    List rows;
    try {
      rows = await _client.rpc(
        'resolve_effective_price',
        params: {
          'p_branch_id': branchId,
          'p_product_id': productId,
          'p_option_value_ids': optionValueIds,
        },
      );
    } on PostgrestException catch (error) {
      // Measured against the live project 2026-11-03: the rpc raises P0002
      // rather than returning no row when the product is gone. A product the
      // shop deleted while it sat in a cart is a normal state, not an exception
      // one, and the declared answer for "the server has no price for this" is
      // null - which lets the details screen keep its local estimate.
      if (error.code == 'P0002') return null;
      rethrow;
    }
    if (rows.isEmpty) return null;
    final m = rows.first as Map<String, dynamic>;
    return ResolvedPrice(
      unitPrice: Db.asDouble(m['unit_price']),
      currencyCode: Db.text(m['currency_code'], 'SAR'),
      isAvailable: m['is_available'] == true,
      unavailableReason: Db.textOrNull(m['unavailable_reason']),
      regularPrice: Db.asDoubleOrNull(m['regular_price']),
    );
  }

  // --- Home page content ---------------------------------------------------

  /// Each placement has its own ascending order. Top carousel banners cannot
  /// change which banner appears in the independent in-page slot.

  @override
  Future<List<BannerModel>> getBanners({
    int limit = CatalogLimits.banners,
  }) async {
    // Each home slot gets its own limit and ordering. A long carousel can no
    // longer crowd the independent in-page slot out of the query result.
    const columns =
        'id,title_ar,title_en,subtitle_ar,subtitle_en,description_ar,'
        'description_en,image_url,cta_label_ar,cta_label_en,target_type,'
        'target_id,target_url,display_location,sort_order,is_published,'
        'starts_at,ends_at';
    Future<List<Map<String, dynamic>>> readLocation(String location) async {
      final response = await _client
          .from('banners')
          .select(columns)
          .eq('is_published', true)
          .eq('display_location', location)
          .order('sort_order', ascending: true)
          .limit(limit);
      return response
          .map((row) => Map<String, dynamic>.from(row))
          .toList(growable: false);
    }

    final groups = await Future.wait([
      readLocation('hero'),
      readLocation('inline'),
    ]);
    final fetched = groups.expand((rows) => rows).toList(growable: false);

    final now = DateTime.now().toUtc();
    final rows = fetched.where((r) {
      final start = _asUtcDate(r['starts_at']);
      if (start != null && now.isBefore(start)) return false;
      final end = _asUtcDate(r['ends_at']);
      if (end != null && now.isAfter(end)) return false;
      return true;
    }).toList();

    return rows.map((r) => BannerModel.fromJson(r)).toList();
  }

  @override
  Future<BannerLinks> getBannerLinks(String bannerId) async {
    // The two link tables are read together: neither answer feeds the other,
    // and a banner page that waited for one after the other would pay for two
    // round trips to draw one strip.
    Future<List<Map<String, dynamic>>> links(String table, String column) =>
        _client
            .from(table)
            .select('$column,sort_order')
            .eq('banner_id', bannerId)
            .order('sort_order', ascending: true);

    try {
      final both = await Future.wait([
        links('banner_products', 'product_id'),
        links('banner_categories', 'category_id'),
      ]);
      return BannerLinks.fromRows(productRows: both[0], categoryRows: both[1]);
    } on PostgrestException catch (error) {
      // PGRST205 is "no such table or view", which is what a database where
      // migration 222 has not been applied yet answers. The banner keeps the
      // single row behind its own target_id instead of opening on an error.
      if (error.code == 'PGRST205') return BannerLinks.none;
      rethrow;
    }
  }

  @override
  Future<List<BundleModel>> getBundles({
    String? branchId,
    int limit = CatalogLimits.bundles,
  }) async {
    final rows = await _client
        .from('bundles')
        .select(_bundleColumns)
        .eq('is_active', true)
        .order('sort_order', ascending: true)
        .limit(limit);
    if (rows.isEmpty) return [];

    final bundleIds = rows.map((r) => r['id'].toString()).toList();
    final items = await _readIdBatches(
      bundleIds,
      (batch) async => await _client
          .from('bundle_items')
          .select(_bundleItemColumns)
          .inFilter('bundle_id', batch)
          .order('sort_order', ascending: true),
    );

    final byBundle = _componentsByBundle(items);

    return rows
        .map(
          (r) => BundleModel.fromJson(
            r,
            components: byBundle[r['id'].toString()] ?? const [],
          ),
        )
        .toList();
  }

  /// Bundle component rows grouped by the bundle they belong to.
  ///
  /// Both bundle reads used to rebuild this map with their own copy of the
  /// loop, so a new component column had to be added twice.
  Map<String, List<BundleComponent>> _componentsByBundle(List rows) {
    final byBundle = <String, List<BundleComponent>>{};
    for (final row in rows) {
      final product = row['product'];
      final embedded = product is Map ? product : const <String, dynamic>{};
      byBundle
          .putIfAbsent(row['bundle_id'].toString(), () => [])
          .add(
            BundleComponent(
              productId: Db.text(row['product_id']),
              quantity: Db.asInt(row['quantity'], fallback: 1),
              allowOptions: row['allow_options'] == true,
              nameAr: Db.textOrNull(embedded['name_ar']),
              nameEn: Db.textOrNull(embedded['name_en']),
              imageUrl: Db.textOrNull(embedded['image_url']),
            ),
          );
    }
    return byBundle;
  }

  @override
  Future<BundleModel?> getBundleById(String id) async {
    final rows = await _client
        .from('bundles')
        .select(_bundleColumns)
        .eq('id', id)
        .eq('is_active', true)
        .limit(1);
    if (rows.isEmpty) return null;
    final bundle = rows.first;
    final bundleId = bundle['id'].toString();
    final items = await _client
        .from('bundle_items')
        .select(_bundleItemColumns)
        .eq('bundle_id', bundleId)
        .order('sort_order', ascending: true);

    return BundleModel.fromJson(
      bundle,
      components: _componentsByBundle(items)[bundleId] ?? const [],
    );
  }

  // --- CategoryRepository --------------------------------------------------

  @override
  Future<List<CategoryModel>> getCategories({
    bool includeInactive = false,
  }) async {
    // Built in one expression: the PostgREST builder changes type after each
    // filter, so reassigning a `var` across filters does not type check.
    final rows = await (includeInactive
        ? _client
              .from('categories')
              .select(_categoryColumns)
              .order('sort_order', ascending: true)
              .order('created_at', ascending: false)
              .order('id', ascending: true)
        : _client
              .from('categories')
              .select(_categoryColumns)
              .eq('is_active', true)
              .order('sort_order', ascending: true)
              .order('created_at', ascending: false)
              .order('id', ascending: true));
    return rows.map(CategoryModel.fromJson).toList()
      ..sort(compareCategoriesByCreatedAt);
  }

  @override
  Future<CategoryModel?> getCategoryById(String id) async {
    final rows = await _client
        .from('categories')
        .select(_categoryColumns)
        .eq('id', id)
        .limit(1);
    return rows.isEmpty ? null : CategoryModel.fromJson(rows.first);
  }

  @override
  Future<CategoryModel?> getCategoryBySlug(String slug) async {
    final rows = await _client
        .from('categories')
        .select(_categoryColumns)
        .eq('slug', slug)
        .limit(1);
    return rows.isEmpty ? null : CategoryModel.fromJson(rows.first);
  }

  @override
  Future<List<CategoryModel>> getCategoryChildren(String parentId) async {
    final rows = await _client
        .from('categories')
        .select(_categoryColumns)
        .eq('parent_id', parentId)
        .order('sort_order', ascending: true)
        .order('created_at', ascending: false)
        .order('id', ascending: true);
    return rows.map(CategoryModel.fromJson).toList()
      ..sort(compareCategoriesByCreatedAt);
  }
}

class _BranchPrice {
  const _BranchPrice({
    required this.isAvailable,
    this.priceOverride,
    this.reason,
    this.discountPercentage,
    this.discountStartsAt,
    this.discountEndsAt,
    this.useGeneralDiscount = true,
  });

  final double? priceOverride;
  final bool isAvailable;
  final String? reason;
  final double? discountPercentage;
  final DateTime? discountStartsAt;
  final DateTime? discountEndsAt;
  final bool useGeneralDiscount;
}
