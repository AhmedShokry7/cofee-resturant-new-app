import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/design_motion_scope.dart';
import 'package:new_coffee/core/theme/motion_tokens.dart';
import 'package:new_coffee/features/design/data/model/published_design.dart';
import 'package:new_coffee/features/checkout/presentation/views/payment_success_page.dart';
import 'package:new_coffee/features/loyalty/data/repositories/loyalty_repository.dart';
import 'package:new_coffee/features/loyalty/presentation/manager/loyalty/loyalty_cubit.dart';

class _UnusedLoyaltyRepository implements LoyaltyRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _app({
  required bool disableAnimations,
  bool confirmed = true,
  DesignMotionPreset motionPreset = DesignMotionPreset.standard,
}) {
  return BlocProvider(
    create: (_) => LoyaltyCubit(repository: _UnusedLoyaltyRepository()),
    child: MaterialApp(
      onGenerateRoute: (settings) => MaterialPageRoute<void>(
        settings: RouteSettings(name: settings.name, arguments: confirmed),
        builder: (_) => DesignMotionScope(
          preset: motionPreset,
          child: MediaQuery(
            data: MediaQueryData(disableAnimations: disableAnimations),
            child: const PaymentSuccessPage(),
          ),
        ),
      ),
      initialRoute: PaymentSuccessPage.routeName,
    ),
  );
}

void main() {
  testWidgets('confirmed payment mark settles into its final scale', (
    tester,
  ) async {
    await tester.pumpWidget(_app(disableAnimations: false));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final reveal = find.byKey(const ValueKey('payment-success-reveal'));
    expect(reveal, findsOneWidget);
    expect(find.text(S.paymentSuccess), findsOneWidget);
    final animation = tester.widget<TweenAnimationBuilder<double>>(reveal);
    expect(animation.duration, const Duration(milliseconds: 420));
    expect(animation.tween.begin, 0.82);
    final scale = find.byKey(const ValueKey('payment-success-scale'));

    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();

    expect(
      tester.widget<Transform>(scale).transform.getMaxScaleOnAxis(),
      closeTo(1, 0.001),
    );
  });

  testWidgets('reduced motion shows the confirmed mark immediately', (
    tester,
  ) async {
    await tester.pumpWidget(_app(disableAnimations: true));

    expect(find.byKey(const ValueKey('payment-success-reveal')), findsNothing);
    expect(find.byKey(const ValueKey('payment-success-mark')), findsOneWidget);
    expect(find.text(S.paymentSuccess), findsOneWidget);
  });

  testWidgets('published reduced motion is honored without the OS setting', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(disableAnimations: false, motionPreset: DesignMotionPreset.reduced),
    );

    expect(find.byKey(const ValueKey('payment-success-reveal')), findsNothing);
    expect(find.byKey(const ValueKey('payment-success-mark')), findsOneWidget);
  });

  testWidgets('expressive preset uses the expressive duration and curve', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        disableAnimations: false,
        motionPreset: DesignMotionPreset.expressive,
      ),
    );

    final reveal = tester.widget<TweenAnimationBuilder<double>>(
      find.byKey(const ValueKey('payment-success-reveal')),
    );
    expect(
      reveal.duration,
      MotionTokens.forPreset(
        MotionTokens.successReveal,
        DesignMotionPreset.expressive,
      ),
    );
    expect(reveal.curve, MotionTokens.overshootCurve);
  });

  testWidgets('awaiting payment does not play purchase success motion', (
    tester,
  ) async {
    await tester.pumpWidget(_app(disableAnimations: false, confirmed: false));

    expect(find.byKey(const ValueKey('payment-success-reveal')), findsNothing);
    expect(find.text(S.orderReceivedAwaitingPayment), findsOneWidget);
  });
}
