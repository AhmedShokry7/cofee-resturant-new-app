import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:new_coffee/features/cart/data/repositories/local_cart_repository.dart';
import 'package:new_coffee/features/cart/presentation/manager/cart/cart_cubit.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';
import 'package:new_coffee/shared/widgets/animated_add_to_cart_button.dart';
import 'package:new_coffee/shared/widgets/cart_animation.dart';

import 'support/mock_product_repository.dart';

CartCubit _cart() => CartCubit(
  cartRepository: LocalCartRepository(),
  catalogRepository: MockProductRepository(),
);

Future<ui.Image> _testImage() async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    const Rect.fromLTWH(0, 0, 100, 100),
    Paint()..color = const Color(0xffb7733e),
  );
  return recorder.endRecording().toImage(100, 100);
}

class _Harness extends StatefulWidget {
  const _Harness({
    required this.cart,
    required this.product,
    required this.image,
    required this.acceptAdd,
  });

  final CartCubit cart;
  final ProductModel product;
  final ui.Image image;
  final bool acceptAdd;

  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness> with TickerProviderStateMixin {
  late final CartAnimationController _controller = CartAnimationController(
    vsync: this,
  );
  final CartAnimationAnchor _anchor = CartAnimationAnchor();

  int get activeFlightCount => _controller.activeFlightCount;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CartAnimationScope(
    controller: _controller,
    child: MaterialApp(
      home: Scaffold(
        body: Stack(
          children: [
            Positioned(
              left: 24,
              top: 24,
              child: SizedBox(
                width: 88,
                height: 88,
                child: _anchor.wrap(RawImage(image: widget.image)),
              ),
            ),
            Positioned(
              left: 24,
              top: 132,
              child: AnimatedAddToCartIconButton(
                onAdd: () async {
                  if (widget.acceptAdd) widget.cart.add(widget.product);
                },
                animationAnchor: _anchor,
                additionSpec: CartAdditionSpec.product(
                  getCart: () => widget.cart,
                  product: widget.product,
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: CartAnimationTarget(
          controller: _controller,
          child: const Icon(Icons.shopping_cart),
        ),
      ),
    ),
  );
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('accepted add flies the rendered product image to the cart', (
    tester,
  ) async {
    final cart = _cart();
    addTearDown(cart.close);
    final product = (await MockProductRepository().getProducts()).first;
    final image = await _testImage();
    addTearDown(image.dispose);

    await tester.pumpWidget(
      _Harness(cart: cart, product: product, image: image, acceptAdd: true),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(AnimatedAddToCartIconButton));
    await tester.pump();
    // The captured image arrives asynchronously from RenderRepaintBoundary.
    for (
      var i = 0;
      i < 8 && tester.widgetList<RawImage>(find.byType(RawImage)).length < 2;
      i++
    ) {
      await tester.pump(const Duration(milliseconds: 20));
    }

    expect(cart.state.count, 1);
    expect(tester.widgetList<RawImage>(find.byType(RawImage)).length, 2);

    await tester.pumpAndSettle();
    expect(tester.widgetList<RawImage>(find.byType(RawImage)).length, 1);
  });

  testWidgets('rejected add does not create a flight or success state', (
    tester,
  ) async {
    final cart = _cart();
    addTearDown(cart.close);
    final product = (await MockProductRepository().getProducts()).first;
    final image = await _testImage();
    addTearDown(image.dispose);

    await tester.pumpWidget(
      _Harness(cart: cart, product: product, image: image, acceptAdd: false),
    );
    await tester.pumpAndSettle();
    final state = tester.state<_HarnessState>(find.byType(_Harness));

    await tester.tap(find.byType(AnimatedAddToCartIconButton));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(cart.state.count, 0);
    expect(state.activeFlightCount, 0);
    expect(tester.widgetList<RawImage>(find.byType(RawImage)).length, 1);
    expect(find.byType(SnackBar), findsNothing);
  });
}
