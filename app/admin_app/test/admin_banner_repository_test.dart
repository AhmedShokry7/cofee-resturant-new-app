import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:admin_app/features/banners/data/repositories/admin_banner_repository.dart';
import 'package:admin_app/features/banners/domain/entities/admin_banner.dart';

SupabaseClient _client(
  Future<http.Response> Function(http.Request request) handler,
) => SupabaseClient(
  'https://banners.test',
  'test-key',
  authOptions: const FlutterAuthClientOptions(
    autoRefreshToken: false,
    persistSession: false,
  ),
  httpClient: MockClient(handler),
);

http.Response _bannersResponse(http.Request request) => http.Response(
  jsonEncode([
    {
      'id': 'banner-1',
      'title_ar': 'عرض القهوة',
      'title_en': 'Coffee offer',
      'image_url': 'https://example.com/banner.png',
      'target_type': 'none',
      'sort_order': 1,
      'is_published': true,
    },
  ]),
  200,
  headers: {'content-type': 'application/json'},
  request: request,
);

http.Response _linkResponse(
  http.Request request,
  List<Map<String, Object>> rows,
) => http.Response(
  jsonEncode(rows),
  200,
  headers: {'content-type': 'application/json'},
  request: request,
);

void main() {
  test('loads banner links through the configured marketing schema', () async {
    final requestedLinkTables = <String>{};
    final client = _client((request) async {
      if (request.url.path == '/rest/v1/banners') {
        return _bannersResponse(request);
      }
      if (request.url.path == '/rest/v1/banner_products') {
        requestedLinkTables.add(request.url.path);
        expect(request.headers['accept-profile'], 'marketing');
        return _linkResponse(request, [
          {'banner_id': 'banner-1', 'product_id': 'product-1', 'sort_order': 0},
        ]);
      }
      if (request.url.path == '/rest/v1/banner_categories') {
        requestedLinkTables.add(request.url.path);
        expect(request.headers['accept-profile'], 'marketing');
        return _linkResponse(request, [
          {
            'banner_id': 'banner-1',
            'category_id': 'category-1',
            'sort_order': 0,
          },
        ]);
      }
      return http.Response('{}', 404, request: request);
    });

    final banners = await AdminBannerRepository(client).loadBanners();

    expect(requestedLinkTables, {
      '/rest/v1/banner_products',
      '/rest/v1/banner_categories',
    });
    expect(banners.single.linkedProductIds, ['product-1']);
    expect(banners.single.linkedCategoryIds, ['category-1']);
  });

  test(
    'keeps banners visible when optional link tables are not in the schema',
    () async {
      final client = _client((request) async {
        if (request.url.path == '/rest/v1/banners') {
          return _bannersResponse(request);
        }
        return http.Response(
          jsonEncode({
            'code': 'PGRST205',
            'message': "Could not find the table in the schema cache",
          }),
          404,
          headers: {'content-type': 'application/json'},
          request: request,
        );
      });

      final banners = await AdminBannerRepository(client).loadBanners();

      expect(banners, hasLength(1));
      expect(banners.single.titleEn, 'Coffee offer');
      expect(banners.single.linkedProductIds, isEmpty);
      expect(banners.single.linkedCategoryIds, isEmpty);
    },
  );

  test('does not hide permission errors from link-table reads', () async {
    final client = _client((request) async {
      if (request.url.path == '/rest/v1/banners') {
        return _bannersResponse(request);
      }
      return http.Response(
        jsonEncode({'code': '42501', 'message': 'permission denied'}),
        401,
        headers: {'content-type': 'application/json'},
        request: request,
      );
    });

    await expectLater(
      AdminBannerRepository(client).loadBanners(),
      throwsA(
        isA<PostgrestException>().having(
          (error) => error.code,
          'code',
          '42501',
        ),
      ),
    );
  });

  test(
    'edits a base banner when optional link tables are unavailable',
    () async {
      final client = _client((request) async {
        if (request.url.path == '/rest/v1/banners' &&
            request.method == 'PATCH') {
          return http.Response('', 204, request: request);
        }
        return http.Response(
          jsonEncode({
            'code': 'PGRST205',
            'message': "Could not find the table in the schema cache",
          }),
          404,
          headers: {'content-type': 'application/json'},
          request: request,
        );
      });

      await expectLater(
        AdminBannerRepository(client).updateBanner(
          const AdminBanner(
            id: 'banner-1',
            titleAr: 'عرض القهوة',
            titleEn: 'Coffee offer updated',
            imageUrl: 'https://example.com/banner.png',
            targetType: 'none',
          ),
        ),
        completes,
      );
    },
  );
}
