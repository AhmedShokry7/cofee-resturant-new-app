import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/preview/preview_repositories.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/features/product_subscriptions/data/model/product_subscription.dart';
import 'package:new_coffee/features/product_subscriptions/data/repositories/product_subscription_repository.dart';
import 'package:new_coffee/features/subscriptions/data/repositories/subscription_repository.dart';
import 'package:new_coffee/features/subscriptions/presentation/views/my_subscriptions_page.dart';

class _PendingProductSubscriptions implements ProductSubscriptionReader {
  final Completer<List<ProductSubscription>> response = Completer();

  @override
  Future<List<ProductSubscription>> listMine() => response.future;
}

void main() {
  testWidgets('a stalled read reaches the retry state within its deadline', (
    tester,
  ) async {
    AppLocale.instance.debugSet(AppLanguage.english);
    SupabaseService.debugSetSignedIn(true);
    addTearDown(() => SupabaseService.debugSetSignedIn(false));
    final products = _PendingProductSubscriptions();

    await tester.pumpWidget(
      MaterialApp(
        home: MultiRepositoryProvider(
          providers: [
            RepositoryProvider<SubscriptionRepository>.value(
              value: const PreviewSubscriptionRepository(),
            ),
            RepositoryProvider<ProductSubscriptionReader>.value(
              value: products,
            ),
          ],
          child: const MySubscriptionsPage(
            requestTimeout: Duration(milliseconds: 20),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 25));
    await tester.pump();

    expect(find.text(S.couldNotLoadSubscription), findsOneWidget);
    expect(find.text(S.retry), findsOneWidget);
  });
}
