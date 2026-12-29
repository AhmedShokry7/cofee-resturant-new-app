import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:new_coffee/core/navigation/app_route_generator.dart';
import 'package:new_coffee/core/navigation/customer_page_route.dart';
import 'package:new_coffee/core/theme/motion_tokens.dart';
import 'package:new_coffee/features/main/presentation/views/main_page.dart';

void main() {
  test('static customer route uses the fast shared motion token', () {
    final route = AppRouteGenerator.onGenerateRoute(
      const RouteSettings(name: MainPage.routeName),
    );

    expect(route, isA<CustomerPageRoute<dynamic>>());
    final customerRoute = route! as CustomerPageRoute<dynamic>;
    expect(customerRoute.transitionDuration, MotionTokens.routeTransition);
    expect(
      customerRoute.reverseTransitionDuration,
      MotionTokens.routeTransition,
    );
  });

  test('reduced-motion route can complete without animation', () {
    final route = AppRouteGenerator.onGenerateRoute(
      const RouteSettings(name: MainPage.routeName),
      transitionDuration: Duration.zero,
    );

    expect(route, isA<CustomerPageRoute<dynamic>>());
    final customerRoute = route! as CustomerPageRoute<dynamic>;
    expect(customerRoute.transitionDuration, Duration.zero);
    expect(customerRoute.reverseTransitionDuration, Duration.zero);
  });
}
