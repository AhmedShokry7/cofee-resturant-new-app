import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/core/theme/theme_class.dart';
import 'package:admin_app/features/pos/domain/entities/pos_cart.dart';
import 'package:admin_app/features/pos/domain/entities/pos_catalog.dart';
import 'package:admin_app/features/pos/presentation/manager/pos_cubit.dart';
import 'package:admin_app/features/pos/presentation/manager/pos_state.dart';
import 'package:admin_app/features/pos/presentation/widgets/pos_checkout_dialog.dart';

const _cash = PosPaymentMethod(
  id: 'payment-cash',
  code: 'cash',
  nameAr: 'نقدي',
  nameEn: 'Cash',
  sortOrder: 1,
);

const _card = PosPaymentMethod(
  id: 'payment-card',
  code: 'card',
  nameAr: 'شبكة',
  nameEn: 'Card',
  sortOrder: 2,
);

const _product = PosProduct(
  id: 'coffee-1',
  nameAr: 'قهوة',
  nameEn: 'Coffee',
  unitPrice: 70,
);

PosState _initialState({PosPaymentMode mode = PosPaymentMode.cash}) => PosState(
  status: PosStatus.ready,
  branchId: 'branch-1',
  paymentMethods: const <PosPaymentMethod>[_cash, _card],
  paymentMode: mode,
  currencyCode: 'SAR',
  cart: <PosCartLine>[PosCartLine(product: _product)],
);

void _setViewport(WidgetTester tester, double width, double height) {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _mount(
  WidgetTester tester, {
  PosState? initial,
  Future<PosCheckoutOutcome> Function()? onCheckout,
  VoidCallback? onClose,
}) async {
  var state = initial ?? _initialState();
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeClass.light(),
      builder: (context, child) => Directionality(
        textDirection: AppLocale.instance.language.isArabic
            ? TextDirection.rtl
            : TextDirection.ltr,
        child: child!,
      ),
      home: Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) => PosCheckoutDialog(
            state: state,
            onClose: onClose ?? () {},
            onPaymentModeChanged: (mode) => setState(() {
              state = state.copyWith(
                paymentMode: mode,
                splitCash: 0,
                cashReceived: mode == PosPaymentMode.card
                    ? 0
                    : state.cashReceived,
              );
            }),
            onCashReceivedChanged: (value) => setState(() {
              state = state.copyWith(cashReceived: value);
            }),
            onSplitCashChanged: (value) => setState(() {
              state = state.copyWith(splitCash: value);
            }),
            onCheckout: onCheckout ?? () async => PosCheckoutOutcome.success,
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  setUp(() => AppLocale.instance.debugSet(AppLanguage.english));
  tearDown(() => AppLocale.instance.debugSet(AppLanguage.english));

  testWidgets('cash keypad blocks short tender and calculates change', (
    tester,
  ) async {
    _setViewport(tester, 1024, 900);
    var state = _initialState();
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeClass.light(),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => Builder(
              builder: (context) {
                return PosCheckoutDialog(
                  state: state,
                  onClose: () {},
                  onPaymentModeChanged: (mode) => setState(() {
                    state = state.copyWith(paymentMode: mode);
                  }),
                  onCashReceivedChanged: (value) => setState(() {
                    state = state.copyWith(cashReceived: value);
                  }),
                  onSplitCashChanged: (value) => setState(() {
                    state = state.copyWith(splitCash: value);
                  }),
                  onCheckout: () async => PosCheckoutOutcome.success,
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(state.cartTotal, 70);
    expect(
      tester
          .widget<FilledButton>(
            find.byKey(const Key('pos-checkout-confirm-payment')),
          )
          .onPressed,
      isNull,
    );

    await tester.tap(find.byKey(const Key('pos-denomination-50')));
    await tester.pump();
    expect(state.cashRemainingDue, 20);
    expect(state.cashChangeDue, 0);
    expect(
      tester
          .widget<FilledButton>(
            find.byKey(const Key('pos-checkout-confirm-payment')),
          )
          .onPressed,
      isNull,
    );

    await tester.tap(find.byKey(const Key('pos-denomination-100')));
    await tester.pump();
    expect(state.cashRemainingDue, 0);
    expect(state.cashChangeDue, 30);
    expect(
      tester
          .widget<FilledButton>(
            find.byKey(const Key('pos-checkout-confirm-payment')),
          )
          .onPressed,
      isNotNull,
    );

    await tester.tap(find.byKey(const Key('pos-exact-amount')));
    await tester.pump();
    expect(state.cashReceivedAmount, 70);
    expect(state.cashChangeDue, 0);
    expect(
      tester
          .widget<Text>(find.byKey(const Key('pos-checkout-amount-display')))
          .data,
      '70',
    );
  });

  testWidgets('cash keypad stays LTR with distinct zero and large shortcuts', (
    tester,
  ) async {
    AppLocale.instance.debugSet(AppLanguage.arabic);
    _setViewport(tester, 1024, 768);
    await _mount(tester);

    final seven = tester.getRect(find.byKey(const Key('pos-keypad-7')));
    final eight = tester.getRect(find.byKey(const Key('pos-keypad-8')));
    final nine = tester.getRect(find.byKey(const Key('pos-keypad-9')));
    expect(seven.center.dx, lessThan(eight.center.dx));
    expect(eight.center.dx, lessThan(nine.center.dx));
    expect(
      tester
          .widget<Text>(
            find.descendant(
              of: find.byKey(const Key('pos-keypad-0')),
              matching: find.byType(Text),
            ),
          )
          .data,
      '0',
    );
    expect(
      tester
          .widget<Text>(
            find.descendant(
              of: find.byKey(const Key('pos-keypad-decimal')),
              matching: find.byType(Text),
            ),
          )
          .data,
      '.',
    );

    final denomination = find.byKey(const Key('pos-denomination-50'));
    expect(tester.getSize(denomination).height, greaterThanOrEqualTo(56));
    expect(tester.getSize(denomination).width, greaterThanOrEqualTo(64));
    final exact = find.byKey(const Key('pos-exact-amount'));
    expect(tester.getSize(exact).width, greaterThanOrEqualTo(104));
    expect(tester.takeException(), isNull);
  });

  testWidgets('received cash and customer remainder are clearly labeled', (
    tester,
  ) async {
    _setViewport(tester, 1024, 900);
    await _mount(tester, initial: _initialState().copyWith(cashReceived: 80));

    expect(find.text(S.posCashReceivedLabel), findsNWidgets(2));
    expect(find.text(S.posCashChangeLabel), findsOneWidget);

    final receivedLabel = tester.widget<Text>(
      find.text(S.posCashReceivedLabel).first,
    );
    final changeLabel = tester.widget<Text>(find.text(S.posCashChangeLabel));
    expect(receivedLabel.style!.fontSize, AppFontSizes.size11_5);
    expect(changeLabel.style!.fontSize, AppFontSizes.size11_5);
    expect(tester.takeException(), isNull);
  });

  testWidgets('decimal entry, clear and physical keyboard work', (
    tester,
  ) async {
    _setViewport(tester, 1024, 900);
    await _mount(tester);

    final one = find.byKey(const Key('pos-keypad-1'));
    await tester.ensureVisible(one);
    await tester.tap(one);
    final decimal = find.byKey(const Key('pos-keypad-decimal'));
    await tester.ensureVisible(decimal);
    await tester.tap(decimal);
    final five = find.byKey(const Key('pos-keypad-5'));
    await tester.ensureVisible(five);
    await tester.tap(five);
    await tester.pump();
    expect(
      tester
          .widget<Text>(find.byKey(const Key('pos-checkout-amount-display')))
          .data,
      '1.5',
    );

    final backspace = find.byKey(const Key('pos-keypad-backspace'));
    await tester.ensureVisible(backspace);
    await tester.tap(backspace);
    await tester.pump();
    expect(
      tester
          .widget<Text>(find.byKey(const Key('pos-checkout-amount-display')))
          .data,
      '1.',
    );
    final clear = find.byKey(const Key('pos-keypad-clear'));
    await tester.ensureVisible(clear);
    await tester.tap(clear);
    await tester.pump();
    expect(
      tester
          .widget<Text>(find.byKey(const Key('pos-checkout-amount-display')))
          .data,
      '0',
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.digit8);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit0);
    await tester.pump();
    expect(
      tester
          .widget<Text>(find.byKey(const Key('pos-checkout-amount-display')))
          .data,
      '80',
    );
  });

  testWidgets('split allocation assigns the remainder to the card tender', (
    tester,
  ) async {
    _setViewport(tester, 1024, 900);
    var state = _initialState();
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeClass.light(),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return PosCheckoutDialog(
                state: state,
                onClose: () {},
                onPaymentModeChanged: (mode) => setState(() {
                  state = state.copyWith(paymentMode: mode, splitCash: 0);
                }),
                onCashReceivedChanged: (value) => setState(() {
                  state = state.copyWith(cashReceived: value);
                }),
                onSplitCashChanged: (value) => setState(() {
                  state = state.copyWith(splitCash: value);
                }),
                onCheckout: () async => PosCheckoutOutcome.success,
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();

    final split = find.text(S.posPaySplit);
    await tester.ensureVisible(split);
    await tester.tap(split);
    await tester.pump();
    final two = find.byKey(const Key('pos-keypad-2'));
    await tester.ensureVisible(two);
    await tester.tap(two);
    final zero = find.byKey(const Key('pos-keypad-0'));
    await tester.ensureVisible(zero);
    await tester.tap(zero);
    await tester.pump();

    expect(state.paymentMode, PosPaymentMode.split);
    expect(state.splitCashAmount, 20);
    expect(state.splitCardAmount, 50);
    expect(state.paymentReady, isTrue);
  });

  testWidgets('failed confirmation keeps the amount and the order intact', (
    tester,
  ) async {
    _setViewport(tester, 1024, 900);
    var attempts = 0;
    await _mount(
      tester,
      initial: _initialState().copyWith(cashReceived: 100),
      onCheckout: () async {
        attempts += 1;
        return PosCheckoutOutcome.failed;
      },
    );

    final confirm = find.byKey(const Key('pos-checkout-confirm-payment'));
    await tester.ensureVisible(confirm);
    await tester.tap(confirm);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));

    expect(attempts, 1);
    expect(find.text(S.posCheckoutFailed), findsOneWidget);
    expect(
      tester
          .widget<Text>(find.byKey(const Key('pos-checkout-amount-display')))
          .data,
      '100',
    );
    expect(_initialState().cart, isNotEmpty);
  });
}
