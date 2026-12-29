import 'package:new_coffee/features/checkout/data/model/payment_method_model.dart';
import 'package:new_coffee/features/checkout/data/repositories/payment_method_repository.dart';

class TestPaymentMethodRepository implements PaymentMethodRepository {
  const TestPaymentMethodRepository();

  @override
  Future<List<PaymentMethodModel>> activeMethods() async => const [
    TestCardPaymentMethod(),
  ];
}

class TestCardPaymentMethod extends PaymentMethodModel {
  const TestCardPaymentMethod()
    : super(
        id: 'card-method',
        label: 'Credit or debit card',
        code: 'card',
        isOnline: true,
      );

  @override
  bool get isAvailableOnThisDevice => true;

  @override
  bool get canStartNewPayment => true;

  @override
  bool get isCardMethod => true;
}
