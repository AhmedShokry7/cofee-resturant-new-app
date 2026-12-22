import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:new_coffee/core/constant/app_images.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';
import 'package:new_coffee/features/orders/data/model/order_item_model.dart';
import 'package:new_coffee/features/orders/data/model/order_status.dart';
import 'package:new_coffee/features/orders/presentation/views/widgets/order_details_view.dart';
import 'package:new_coffee/features/menu/presentation/views/widgets/product_image.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:toastification/toastification.dart';

import 'support/toastification_test_setup.dart';

void main() {
  late SupabaseClient client;

  setUp(() {
    AppLocale.instance.debugSet(AppLanguage.english);
    resetToastificationForTest();
    client = SupabaseClient(
      'https://orders.test',
      'test-key',
      httpClient: MockClient(
        (request) async => http.Response(
          '[]',
          200,
          headers: const {'content-type': 'application/json'},
          request: request,
        ),
      ),
    );
    SupabaseService.debugSetClient(client);
  });

  tearDown(() {
    SupabaseService.debugReset();
    client.dispose();
    resetToastificationForTest();
  });

  testWidgets('separates the issue action from the order card', (tester) async {
    tester.view.physicalSize = const Size(360, 800) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const order = OrderItemModel(
      id: 'line-1',
      orderId: 'order-1',
      orderNumber: 'ORD-1',
      product: ProductModel(
        id: 'coffee-1',
        nameEn: 'Coffee',
        nameAr: 'قهوة',
        price: 20,
        image: AppImages.product,
      ),
      status: OrderStatus.completed,
      unitPrice: 20,
      lineTotal: 20,
      grandTotal: 20,
    );

    await tester.pumpWidget(
      const ToastificationWrapper(
        child: MaterialApp(home: OrderDetailsView(order: order)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(S.issueNew), findsOneWidget);
    final imageRect = tester.getRect(find.byType(ProductImageView));
    final issueButtonRect = tester.getRect(
      find.widgetWithText(CustomBtn, S.issueNew),
    );
    expect(
      issueButtonRect.top - imageRect.bottom,
      greaterThanOrEqualTo(AppSpacing.md + AppSpacing.lg),
    );
  });
}
