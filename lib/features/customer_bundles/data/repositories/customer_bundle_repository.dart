import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:new_coffee/core/image_compression/flutter_image_compress_adapter.dart';
import 'package:new_coffee/core/image_compression/image_compression_policy.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/features/customer_bundles/data/model/customer_bundle.dart';

class CustomerBundleRepository {
  static const String _imageBucket = 'customer-bundle-images';
  static const int _signedImageLifetimeSeconds = 24 * 60 * 60;

  CustomerBundleRepository({SupabaseClient? client})
    : _client =
          client ?? (SupabaseService.isReady ? SupabaseService.client : null);

  final SupabaseClient? _client;

  SupabaseClient get _db {
    final c = _client;
    if (c == null) throw StateError('Supabase client unavailable');
    return c;
  }

  String get _uid {
    final uid = _db.auth.currentUser?.id;
    if (uid == null || uid.isEmpty) throw StateError('Not authenticated');
    return uid;
  }

  Future<List<CustomerBundle>> listMyBundles() async {
    final uid = _uid;
    final rows = await _db
        .from('customer_bundles')
        // PostgREST cannot parse a schema-qualified relation name in an
        // embedded select. Load the foreign-schema products in a second query.
        .select('*, items:customer_bundle_items(*)')
        .eq('user_id', uid)
        .order('is_favorite', ascending: false)
        .order('updated_at', ascending: false)
        .order('sort_order', referencedTable: 'items');
    return _mapBundles((rows as List).whereType<Map>());
  }

  Future<CustomerBundle?> getBundle(String id) async {
    final uid = _uid;
    final row = await _db
        .from('customer_bundles')
        .select('*, items:customer_bundle_items(*)')
        .eq('id', id)
        .eq('user_id', uid)
        .order('sort_order', referencedTable: 'items')
        .maybeSingle();
    if (row == null) return null;
    return (await _mapBundles([Map<String, dynamic>.from(row)])).first;
  }

  Future<CustomerBundle> createBundle({
    String? name,
    String? description,
    String? nameAr,
    String? nameEn,
    String? descriptionAr,
    String? descriptionEn,
    bool isFavorite = false,
    List<CustomerBundleItem> items = const [],
    Uint8List? imageBytes,
  }) async {
    final bundleId = await _saveBundle(
      id: null,
      name: name,
      description: description,
      nameAr: nameAr,
      nameEn: nameEn,
      descriptionAr: descriptionAr,
      descriptionEn: descriptionEn,
      isFavorite: isFavorite,
      isActive: true,
      items: items,
      imageBytes: imageBytes,
      updateLocalizedContent: true,
    );
    return (await getBundle(bundleId)) ??
        (throw StateError('Created bundle could not be loaded'));
  }

  Future<CustomerBundle> updateBundle({
    required String id,
    String? name,
    String? description,
    String? nameAr,
    String? nameEn,
    String? descriptionAr,
    String? descriptionEn,
    bool? isFavorite,
    bool? isActive,
    List<CustomerBundleItem>? items,
    bool updateLocalizedContent = false,
    Uint8List? imageBytes,
    bool removeImage = false,
    String? currentImagePath,
  }) async {
    final bundleId = await _saveBundle(
      id: id,
      name: name,
      description: description,
      nameAr: nameAr,
      nameEn: nameEn,
      descriptionAr: descriptionAr,
      descriptionEn: descriptionEn,
      isFavorite: isFavorite,
      isActive: isActive,
      items: items,
      updateLocalizedContent: updateLocalizedContent,
      imageBytes: imageBytes,
      removeImage: removeImage,
      currentImagePath: currentImagePath,
    );
    return (await getBundle(bundleId)) ??
        (throw StateError('Updated bundle could not be loaded'));
  }

  Future<void> deleteBundle(String id) async {
    final uid = _uid;
    final row = await _db
        .from('customer_bundles')
        .select('image_path')
        .eq('id', id)
        .eq('user_id', uid)
        .maybeSingle();
    final imagePath = row?['image_path']?.toString();
    await _db.rpc('delete_my_customer_bundle', params: {'p_bundle_id': id});
    if (imagePath != null && imagePath.isNotEmpty) {
      await _removeImage(imagePath);
    }
  }

  Future<CustomerBundle> duplicateBundle(String id) async {
    final src = await getBundle(id);
    if (src == null) throw StateError('Bundle not found');
    Uint8List? imageBytes;
    final imagePath = src.imagePath;
    if (imagePath != null) {
      try {
        imageBytes = await _db.storage.from(_imageBucket).download(imagePath);
      } catch (_) {
        // A stale image should not stop the customer from copying the bundle.
      }
    }
    return createBundle(
      nameAr: src.nameAr == null && src.nameEn == null && src.name.isNotEmpty
          ? '${src.name} (نسخة)'
          : src.nameAr == null
          ? null
          : '${src.nameAr} (نسخة)',
      nameEn: src.nameEn == null ? null : '${src.nameEn} (copy)',
      descriptionAr: src.descriptionAr,
      descriptionEn: src.descriptionEn,
      description: src.descriptionAr == null && src.descriptionEn == null
          ? src.description
          : null,
      isFavorite: false,
      items: src.items,
      imageBytes: imageBytes,
    );
  }

  Future<void> markUsed(String id) async {
    final _ = _uid;
    await _db.rpc('mark_my_customer_bundle_used', params: {'p_bundle_id': id});
  }

  Future<String> _saveBundle({
    required String? id,
    String? name,
    String? description,
    String? nameAr,
    String? nameEn,
    String? descriptionAr,
    String? descriptionEn,
    required bool? isFavorite,
    required bool? isActive,
    required List<CustomerBundleItem>? items,
    bool updateLocalizedContent = false,
    Uint8List? imageBytes,
    bool removeImage = false,
    String? currentImagePath,
  }) async {
    final _ = _uid;
    String? normalized(String? value) {
      final trimmed = value?.trim();
      return trimmed == null || trimmed.isEmpty ? null : trimmed;
    }

    final normalizedNameAr = normalized(nameAr);
    final normalizedNameEn = normalized(nameEn);
    final normalizedDescriptionAr = normalized(descriptionAr);
    final normalizedDescriptionEn = normalized(descriptionEn);
    final legacyName =
        normalizedNameAr ?? normalizedNameEn ?? normalized(name) ?? '';
    final legacyDescription =
        normalizedDescriptionAr ??
        normalizedDescriptionEn ??
        normalized(description);
    final setImage = id == null || imageBytes != null || removeImage;
    final setLocalizedContent = id == null || updateLocalizedContent;
    String? uploadedImagePath;
    final String? imagePath;
    if (imageBytes != null) {
      uploadedImagePath = await _uploadImage(imageBytes);
      imagePath = uploadedImagePath;
    } else if (removeImage) {
      imagePath = null;
    } else {
      imagePath = null;
    }

    try {
      final result = await _db.rpc(
        'save_my_customer_bundle_localized',
        params: {
          'p_bundle_id': id,
          'p_name_ar': normalizedNameAr,
          'p_name_en': normalizedNameEn,
          'p_description_ar': normalizedDescriptionAr,
          'p_description_en': normalizedDescriptionEn,
          'p_legacy_name': legacyName,
          'p_legacy_description': legacyDescription,
          'p_is_favorite': isFavorite,
          'p_is_active': isActive,
          'p_replace_items': items != null,
          'p_items': items?.map((item) => item.toInsertJson()).toList(),
          'p_set_content': setLocalizedContent,
          'p_set_image': setImage,
          'p_image_path': imagePath,
        },
      );
      if (result is! String || result.isEmpty) {
        throw const FormatException('Bundle save returned no identifier');
      }
      if (setImage &&
          currentImagePath != null &&
          currentImagePath.isNotEmpty &&
          currentImagePath != imagePath) {
        await _removeImage(currentImagePath);
      }
      return result;
    } catch (_) {
      if (uploadedImagePath != null) {
        var imageWasPersisted = false;
        try {
          final imageRow = id == null
              ? await _db
                    .from('customer_bundles')
                    .select('id')
                    .eq('user_id', _uid)
                    .eq('image_path', uploadedImagePath)
                    .maybeSingle()
              : await _db
                    .from('customer_bundles')
                    .select('id')
                    .eq('id', id)
                    .eq('user_id', _uid)
                    .eq('image_path', uploadedImagePath)
                    .maybeSingle();
          imageWasPersisted = imageRow != null;
        } catch (_) {
          // Keep the object when the database outcome cannot be confirmed.
        }
        if (!imageWasPersisted) await _removeImage(uploadedImagePath);
      }
      rethrow;
    }
  }

  Future<List<CustomerBundle>> _mapBundles(Iterable<Map> rows) async {
    final bundles = rows.map((row) => Map<String, dynamic>.from(row)).toList();
    final imagePaths = bundles
        .map((bundle) => bundle['image_path']?.toString().trim())
        .whereType<String>()
        .where((path) => path.isNotEmpty)
        .toSet()
        .toList(growable: false);
    final productIds = bundles
        .expand(
          (bundle) =>
              bundle['items'] is List ? bundle['items'] as List : const [],
        )
        .whereType<Map>()
        .map((item) => item['product_id']?.toString())
        .whereType<String>()
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();
    // These reads are independent. Starting them together removes one full
    // network round trip before the private bundle image can be requested.
    final imageUrlsFuture = _signedImageUrls(imagePaths);
    // Signing is best effort and catches its own errors. Observe the required
    // product lookup immediately so a failed read is delivered to the caller.
    final productsById = await _bundleProductsById(productIds);
    final imageUrls = await imageUrlsFuture;
    return bundles.map((bundle) {
      final imagePath = bundle['image_path']?.toString();
      bundle['image_url'] = imagePath == null ? null : imageUrls[imagePath];
      return _mapBundle(bundle, productsById);
    }).toList();
  }

  Future<Map<String, String>> _signedImageUrls(List<String> imagePaths) async {
    if (imagePaths.isEmpty) return const {};
    try {
      final signedUrls = await _db.storage
          .from(_imageBucket)
          .createSignedUrlsResult(imagePaths, _signedImageLifetimeSeconds);
      return {
        for (final result in signedUrls)
          if (result case SignedUrlSuccess(:final path, :final signedUrl))
            path: signedUrl,
      };
    } catch (_) {
      // A missing image must not prevent its saved bundle from loading.
      return const {};
    }
  }

  Future<Map<String, Map<String, dynamic>>> _bundleProductsById(
    List<String> productIds,
  ) async {
    if (productIds.isEmpty) return const {};
    final products = await _db
        .from('products')
        .select('id,name_ar,name_en,image_url,base_price')
        .inFilter('id', productIds);
    return {
      for (final product in (products as List).whereType<Map>())
        product['id'].toString(): Map<String, dynamic>.from(product),
    };
  }

  Future<String> _uploadImage(Uint8List bytes) async {
    final uid = _uid;
    final compressed = await defaultImageCompressionService.compress(
      bytes,
      ImageCompressionPolicies.product.copyWith(
        maxLongEdge: 1280,
        targetBytes: 350 * 1024,
      ),
    );
    if (!compressed.format.isBucketApproved) {
      throw const FormatException('Unsupported customer bundle image format');
    }
    final path =
        '$uid/bundles/${DateTime.now().microsecondsSinceEpoch}.${compressed.format.extension}';
    await _db.storage
        .from(_imageBucket)
        .uploadBinary(
          path,
          compressed.bytes,
          fileOptions: FileOptions(
            contentType: compressed.format.mimeType,
            upsert: false,
          ),
        );
    return path;
  }

  Future<void> _removeImage(String path) async {
    try {
      await _db.storage.from(_imageBucket).remove([path]);
    } catch (_) {
      // Database writes already succeeded; a stale private object is not
      // reachable without a bundle row and the owner's Storage session.
    }
  }

  CustomerBundle _mapBundle(
    Map<String, dynamic> json,
    Map<String, Map<String, dynamic>> productsById,
  ) {
    final rawItems = json['items'];
    final items = <CustomerBundleItem>[];
    if (rawItems is List) {
      for (final e in rawItems.whereType<Map>()) {
        final m = Map<String, dynamic>.from(e);
        final prod = productsById[m['product_id']?.toString()];
        if (prod != null) {
          final p = prod;
          m['product_name_ar'] = m['product_name_ar'] ?? p['name_ar'];
          m['product_name_en'] = m['product_name_en'] ?? p['name_en'];
          m['product_image_url'] = m['product_image_url'] ?? p['image_url'];
          m['unit_price'] = m['unit_price'] ?? p['base_price'];
        }
        items.add(CustomerBundleItem.fromJson(m));
      }
    }
    json['items'] = items
        .map(
          (i) => {
            'id': i.id,
            'bundle_id': i.bundleId,
            'product_id': i.productId,
            'quantity': i.quantity,
            'selected_options': i.selectedOptions,
            'note': i.note,
            'product_name_ar': i.productNameAr,
            'product_name_en': i.productNameEn,
            'product_image_url': i.productImageUrl,
            'unit_price': i.unitPrice,
          },
        )
        .toList();
    return CustomerBundle.fromJson(json);
  }
}
