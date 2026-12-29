import 'package:admin_app/features/pos/domain/entities/pos_cart.dart';
import 'package:admin_app/features/pos/domain/entities/pos_order_result.dart';

/// The finalized sale the receipt dialog and the printout present.
class PosReceipt {
  const PosReceipt({
    required this.result,
    this.lines = const <PosCartLine>[],
    this.note = '',
    this.amountReceived = 0,
    this.changeAmount = 0,
  });

  final PosOrderResult result;
  final List<PosCartLine> lines;
  final String note;

  /// Cash handed over for a cash sale, or the full tender total for card and
  /// mixed sales. These are presentation details captured before cart reset.
  final double amountReceived;
  final double changeAmount;

  String get orderNumber => result.orderNumber;

  String get currencyCode => result.currencyCode;

  String get orderNote => note.trim();

  int get itemCount => lines.fold(0, (sum, line) => sum + line.quantity);
}
