import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:new_coffee/features/menu/data/repositories/supabase_product_repository.dart';

void main() {
  const branchId = '00000000-0000-4000-8000-000000000101';
  const categoryId = '00000000-0000-4000-8000-000000000202';

  test(
    'search uses the quota-enforcing Edge endpoint and maps its rows',
    () async {
      Map<String, dynamic>? sentBody;
      final client = SupabaseClient(
        'https://catalog.test',
        'anon-key',
        httpClient: MockClient((request) async {
          if (request.url.path.endsWith('/functions/v1/catalog-search')) {
            expect(request.method, 'POST');
            expect(
              request.url.queryParameters['forceFunctionRegion'],
              'eu-central-2',
            );
            expect(request.headers.containsKey('x-region'), isFalse);
            sentBody = jsonDecode(request.body) as Map<String, dynamic>;
            return http.Response(
              jsonEncode([
                {
                  'id': 'product-1',
                  'name_ar': 'لاتيه',
                  'name_en': 'Latte',
                  'description_ar': '',
                  'description_en': '',
                  'category_name_ar': 'قهوة',
                  'category_name_en': 'Coffee',
                  'category_id': categoryId,
                  'base_price': 100,
                  'effective_price': 80,
                  'regular_price': 100,
                  'discount_percentage': 20,
                  'image_url': 'https://images.test/latte.png',
                  'rank': 1,
                  'total_count': 1,
                },
              ]),
              200,
              request: request,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response(
            '[]',
            200,
            request: request,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      final products = await SupabaseProductRepository(client).search(
        ' latte ',
        branchId: branchId,
        categoryId: categoryId,
        minPrice: 10,
        maxPrice: 200,
        sort: 'priceLowHigh',
        limit: 20,
        offset: 40,
      );

      expect(sentBody, {
        'query': 'latte',
        'branchId': branchId,
        'categoryId': categoryId,
        'minPrice': 10,
        'maxPrice': 200,
        'sort': 'priceLowHigh',
        'page': 3,
        'pageSize': 20,
      });
      expect(products, hasLength(1));
      expect(products.single.price, 80);
      expect(products.single.oldPrice, 100);
      expect(products.single.appliedDiscountPercentage, 20);
    },
  );

  test(
    'a malformed Edge response is rejected at the repository boundary',
    () async {
      final client = SupabaseClient(
        'https://catalog.test',
        'anon-key',
        httpClient: MockClient((request) async {
          return http.Response(
            '{"rows":[]}',
            200,
            request: request,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      await expectLater(
        SupabaseProductRepository(client).search('latte'),
        throwsFormatException,
      );
    },
  );
}
