import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    as fl
    show GlobalWidgetsLocalizations;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/features/websites/data/supabase_customer_website_repository.dart';
import 'package:admin_app/features/websites/domain/customer_website.dart';
import 'package:admin_app/features/websites/domain/customer_website_repository.dart';
import 'package:admin_app/features/websites/presentation/manager/customer_websites_cubit.dart';
import 'package:admin_app/features/websites/presentation/manager/customer_websites_state.dart';
import 'package:admin_app/features/websites/presentation/pages/customer_websites_page.dart';

void main() {
  setUp(() => AppLocale.instance.debugSet(AppLanguage.english));

  test(
    'repository pages public bridge rows and sanitizes search syntax',
    () async {
      late http.Request request;
      final client = SupabaseClient(
        'https://test-project.supabase.co',
        'test-publishable-key',
        httpClient: MockClient((incoming) async {
          request = incoming;
          return http.Response(
            jsonEncode(<Map<String, Object?>>[
              <String, Object?>{
                'id': 'website-1',
                'user_id': 'customer-1',
                'title': 'Coffee',
                'description': 'A cafe',
                'contact_email': 'owner@example.com',
                'contact_phone': '+966500000000',
                'theme': 'classic',
                'created_at': '2026-12-01T10:00:00Z',
                'updated_at': '2026-12-02T10:00:00Z',
              },
            ]),
            200,
            headers: <String, String>{
              'content-type': 'application/json',
              'content-range': '20-20/21',
            },
            request: incoming,
          );
        }),
      );

      final result = await SupabaseCustomerWebsiteRepository(client).loadPage(
        page: 1,
        pageSize: 20,
        search: 'owner@example.com),evil.eq.true',
      );

      expect(result.totalCount, 21);
      expect(result.records.single.contactEmail, 'owner@example.com');
      expect(request.url.path, '/rest/v1/customer_websites');
      expect(request.url.queryParameters['offset'], '20');
      expect(request.url.queryParameters['limit'], '20');
      expect(
        request.url.queryParameters['or'],
        contains('contact_email.ilike'),
      );
      final filters = request.url.queryParameters['or']!;
      expect(filters.split('title.ilike').length, 2);
      expect(filters.split('contact_email.ilike').length, 2);
      expect(filters.split('contact_phone.ilike').length, 2);
      expect(request.headers['Accept-Profile'], isNot('engagement'));
    },
  );

  test(
    'Cubit requests requested page and reports repository failures',
    () async {
      final repository = _MemoryWebsiteRepository();
      final cubit = CustomerWebsitesCubit(repository: repository);
      await cubit.load();
      await cubit.load(page: 1, search: 'cafe');
      expect(repository.lastPage, 1);
      expect(repository.lastSearch, 'cafe');
      expect(cubit.state.totalCount, 21);
      await cubit.close();
      await expectLater(cubit.load(page: 0), completes);

      final failed = CustomerWebsitesCubit(
        repository: _MemoryWebsiteRepository(error: StateError('db failure')),
      );
      await failed.load();
      expect(failed.state.status, CustomerWebsitesStatus.failure);
      expect(failed.state.errorMessage, isNot(contains('db failure')));
      await failed.close();
    },
  );

  testWidgets('page displays website details and pagination', (tester) async {
    final repository = _MemoryWebsiteRepository();
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          GlobalMaterialLocalizations.delegate,
          fl.GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const <Locale>[Locale('en')],
        home: Scaffold(
          body: CustomerWebsitesPage(canRead: true, repository: repository),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Sunrise Cafe'), findsOneWidget);
    expect(find.textContaining('owner@example.com'), findsOneWidget);
    expect(find.textContaining('Customer ID'), findsOneWidget);
    expect(find.textContaining('21 websites'), findsOneWidget);
  });

  testWidgets('page does not query or reveal data without read permission', (
    tester,
  ) async {
    final repository = _MemoryWebsiteRepository();
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          GlobalMaterialLocalizations.delegate,
          fl.GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const <Locale>[Locale('en')],
        home: Scaffold(
          body: CustomerWebsitesPage(canRead: false, repository: repository),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(repository.calls, 0);
    expect(find.text('Sunrise Cafe'), findsNothing);
  });
}

class _MemoryWebsiteRepository implements CustomerWebsiteRepository {
  _MemoryWebsiteRepository({this.error});

  final Object? error;
  int calls = 0;
  int lastPage = 0;
  String lastSearch = '';

  @override
  Future<CustomerWebsitePage> loadPage({
    required int page,
    required int pageSize,
    required String search,
  }) async {
    calls++;
    lastPage = page;
    lastSearch = search;
    if (error != null) throw error!;
    final record = CustomerWebsite(
      id: 'website-1',
      userId: 'customer-1',
      title: 'Sunrise Cafe',
      description: 'Neighborhood coffee',
      contactEmail: 'owner@example.com',
      contactPhone: '+966500000000',
      theme: 'classic',
      createdAt: DateTime.utc(2026, 12, 1),
      updatedAt: DateTime.utc(2026, 12, 2),
    );
    return CustomerWebsitePage(
      records: <CustomerWebsite>[record],
      totalCount: 21,
    );
  }
}
