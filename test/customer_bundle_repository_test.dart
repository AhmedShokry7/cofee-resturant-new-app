import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:new_coffee/features/customer_bundles/data/model/customer_bundle.dart';
import 'package:new_coffee/features/customer_bundles/data/repositories/customer_bundle_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

http.Response _json(Object body, http.Request request) => http.Response(
  jsonEncode(body),
  200,
  request: request,
  headers: {'content-type': 'application/json'},
);

void main() {
  test('personal bundle image cache identity ignores signed URL rotation', () {
    final first = CustomerBundle.fromJson({
      'id': 'bundle-1',
      'user_id': 'customer-1',
      'name': 'Morning coffee',
      'image_path': 'customer-1/bundles/hero.webp',
      'image_url': 'https://storage.test/hero.webp?token=first',
    });
    final refreshed = CustomerBundle.fromJson({
      'id': 'bundle-1',
      'user_id': 'customer-1',
      'name': 'Morning coffee',
      'image_path': 'customer-1/bundles/hero.webp',
      'image_url': 'https://storage.test/hero.webp?token=rotated',
    });
    final otherCustomer = CustomerBundle.fromJson({
      'id': 'bundle-1',
      'user_id': 'customer-2',
      'name': 'Morning coffee',
      'image_path': 'customer-2/bundles/hero.webp',
      'image_url': 'https://storage.test/hero.webp?token=rotated',
    });

    expect(first.imageUrl, isNot(refreshed.imageUrl));
    expect(first.imageCacheKey, refreshed.imageCacheKey);
    expect(first.imageCacheKey, isNot(otherCustomer.imageCacheKey));
  });

  test('bundle image signing and product lookup start in parallel', () async {
    final bothReadsStarted = Completer<void>();
    var imageSigningStarted = false;
    var productLookupStarted = false;
    var failProductLookup = false;
    final releaseSigning = Completer<void>();

    Future<http.Response> respondAfterBothReads(
      http.Request request,
      Object body,
    ) async {
      if (request.url.path.endsWith(
        '/storage/v1/object/sign/customer-bundle-images',
      )) {
        imageSigningStarted = true;
      } else if (request.url.path.endsWith('/rest/v1/products')) {
        productLookupStarted = true;
      }
      if (imageSigningStarted &&
          productLookupStarted &&
          !bothReadsStarted.isCompleted) {
        bothReadsStarted.complete();
      }
      try {
        await bothReadsStarted.future.timeout(
          const Duration(milliseconds: 250),
        );
      } on TimeoutException {
        return http.Response(
          jsonEncode({'message': 'The two independent reads were serialized'}),
          500,
          request: request,
          headers: {'content-type': 'application/json'},
        );
      }
      return _json(body, request);
    }

    final client = SupabaseClient(
      'https://bundle.test',
      'publishable-test-key',
      authOptions: const FlutterAuthClientOptions(
        autoRefreshToken: false,
        persistSession: false,
      ),
      httpClient: MockClient((request) async {
        if (request.url.path.endsWith('/auth/v1/token')) {
          return _json({
            'access_token': 'test-access-token',
            'token_type': 'bearer',
            'expires_in': 3600,
            'refresh_token': 'test-refresh-token',
            'user': {
              'id': 'bundle-customer',
              'aud': 'authenticated',
              'role': 'authenticated',
              'email': 'bundle@example.test',
              'app_metadata': {'provider': 'email'},
              'user_metadata': <String, dynamic>{},
              'created_at': '2026-12-01T00:00:00Z',
            },
          }, request);
        }
        if (request.url.path.endsWith('/rest/v1/customer_bundles')) {
          return _json([
            {
              'id': 'bundle-1',
              'user_id': 'bundle-customer',
              'name': 'Morning coffee',
              'image_path': 'bundle-customer/bundles/hero.webp',
              'items': [
                {
                  'id': 'item-1',
                  'bundle_id': 'bundle-1',
                  'product_id': 'product-1',
                  'quantity': 1,
                },
              ],
            },
          ], request);
        }
        if (request.url.path.endsWith(
          '/storage/v1/object/sign/customer-bundle-images',
        )) {
          if (failProductLookup) await releaseSigning.future;
          return respondAfterBothReads(request, [
            {
              'path': 'bundle-customer/bundles/hero.webp',
              'signedURL': '/object/sign/customer-bundle-images/bundle-customer/bundles/hero.webp?token=fixture',
            },
          ]);
        }
        if (request.url.path.endsWith('/rest/v1/products')) {
          if (failProductLookup) {
            return http.Response(
              jsonEncode({'message': 'Product lookup unavailable'}),
              403,
              request: request,
              headers: {'content-type': 'application/json'},
            );
          }
          return respondAfterBothReads(request, [
            {
              'id': 'product-1',
              'name_ar': 'قهوة',
              'name_en': 'Coffee',
              'image_url': 'https://images.test/coffee.webp',
              'base_price': 20,
            },
          ]);
        }
        return http.Response(
          jsonEncode({'message': 'Unexpected request ${request.url.path}'}),
          500,
          request: request,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    addTearDown(client.dispose);
    await client.auth.signInWithPassword(
      email: 'bundle@example.test',
      password: 'synthetic-password',
    );

    final bundles = await CustomerBundleRepository(client: client)
        .listMyBundles();

    expect(bundles.single.imageUrl, contains('token=fixture'));
    expect(
      bundles.single.items.single.productImageUrl,
      'https://images.test/coffee.webp',
    );

    // A failed required lookup must reach the caller while optional signing
    // is still pending. A late error listener leaks an unhandled exception.
    failProductLookup = true;
    try {
      await expectLater(
        CustomerBundleRepository(client: client)
            .listMyBundles()
            .timeout(const Duration(seconds: 2)),
        throwsA(isA<PostgrestException>()),
      );
    } finally {
      releaseSigning.complete();
    }
  });

  test('bundle aggregate mutations use one owner-scoped RPC each', () async {
    const bundleId = 'bundle-1';
    const firstProduct = 'product-1';
    const secondProduct = 'product-2';
    final mutations = <Map<String, dynamic>>[];
    final itemsByBundle = <String, List<Map<String, dynamic>>>{};
    var name = '';
    var description = '';
    var isFavorite = false;
    var isActive = true;
    final client = SupabaseClient(
      'https://bundle.test',
      'publishable-test-key',
      authOptions: const FlutterAuthClientOptions(
        autoRefreshToken: false,
        persistSession: false,
      ),
      httpClient: MockClient((request) async {
        if (request.url.path.endsWith('/auth/v1/token')) {
          return _json({
            'access_token': 'test-access-token',
            'token_type': 'bearer',
            'expires_in': 3600,
            'refresh_token': 'test-refresh-token',
            'user': {
              'id': 'bundle-customer',
              'aud': 'authenticated',
              'role': 'authenticated',
              'email': 'bundle@example.test',
              'app_metadata': {'provider': 'email'},
              'user_metadata': <String, dynamic>{},
              'created_at': '2026-12-01T00:00:00Z',
            },
          }, request);
        }
        if (request.url.path.endsWith(
          '/rest/v1/rpc/save_my_customer_bundle_localized',
        )) {
          final payload = jsonDecode(request.body) as Map<String, dynamic>;
          mutations.add(payload);
          name = payload['p_legacy_name'] as String;
          description = payload['p_legacy_description'] as String? ?? '';
          isFavorite = payload['p_is_favorite'] as bool? ?? isFavorite;
          isActive = payload['p_is_active'] as bool? ?? isActive;
          if (payload['p_replace_items'] == true) {
            itemsByBundle[bundleId] = (payload['p_items'] as List)
                .cast<Map<String, dynamic>>();
          }
          return _json(bundleId, request);
        }
        if (request.url.path.endsWith('/rest/v1/customer_bundles')) {
          return _json([
            {
              'id': bundleId,
              'user_id': 'bundle-customer',
              'name': name,
              'description': description.isEmpty ? null : description,
              'is_favorite': isFavorite,
              'is_active': isActive,
              'items': itemsByBundle[bundleId] ?? const [],
            },
          ], request);
        }
        if (request.url.path.endsWith('/rest/v1/products')) {
          return _json([
            {
              'id': firstProduct,
              'name_ar': 'قهوة أولى',
              'name_en': 'First coffee',
              'image_url': 'first.png',
              'base_price': 10,
            },
            {
              'id': secondProduct,
              'name_ar': 'قهوة ثانية',
              'name_en': 'Second coffee',
              'image_url': 'second.png',
              'base_price': 12,
            },
          ], request);
        }
        return http.Response(
          jsonEncode({'message': 'Unexpected request ${request.url.path}'}),
          500,
          request: request,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    addTearDown(client.dispose);
    await client.auth.signInWithPassword(
      email: 'bundle@example.test',
      password: 'synthetic-password',
    );
    final repository = CustomerBundleRepository(client: client);

    final created = await repository.createBundle(
      name: ' Morning coffee ',
      description: ' Before work ',
      isFavorite: true,
      items: const [
        CustomerBundleItem(
          id: '',
          bundleId: '',
          productId: firstProduct,
          quantity: 2,
          selectedOptions: {'size': 'large'},
          note: 'extra hot',
        ),
      ],
    );

    expect(created.id, bundleId);
    expect(mutations, hasLength(1));
    expect(mutations.single['p_bundle_id'], isNull);
    expect(mutations.single['p_legacy_name'], 'Morning coffee');
    expect(mutations.single['p_legacy_description'], 'Before work');
    expect(mutations.single['p_is_favorite'], isTrue);
    expect(mutations.single['p_replace_items'], isTrue);
    expect(mutations.single['p_items'], [
      {
        'product_id': firstProduct,
        'quantity': 2,
        'selected_options': {'size': 'large'},
        'note': 'extra hot',
      },
    ]);

    final updated = await repository.updateBundle(
      id: bundleId,
      name: 'Evening coffee',
      description: null,
      isActive: false,
      items: const [
        CustomerBundleItem(
          id: '',
          bundleId: bundleId,
          productId: secondProduct,
          quantity: 1,
        ),
      ],
    );
    expect(updated.name, 'Evening coffee');
    expect(updated.items.single.productId, secondProduct);
    expect(mutations, hasLength(2));
    expect(mutations.last['p_bundle_id'], bundleId);
    expect(mutations.last['p_is_favorite'], isNull);
    expect(mutations.last['p_is_active'], isFalse);
    expect(mutations.last['p_replace_items'], isTrue);
  });
}
