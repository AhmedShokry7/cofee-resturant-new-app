import 'package:material_ui/material_ui.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';

class OrderRefundHistory extends StatefulWidget {
  const OrderRefundHistory({super.key, required this.orderId, this.load});
  final String orderId;
  final Future<List<Map<String, dynamic>>> Function(int offset)? load;

  @override
  State<OrderRefundHistory> createState() => _OrderRefundHistoryState();
}

class _OrderRefundHistoryState extends State<OrderRefundHistory> {
  List<Map<String, dynamic>>? _rows;
  bool _busy = false;
  bool _failed = false;
  int _offset = 0;

  Future<void> _read(int offset) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      final data = await (widget.load?.call(offset) ?? _fetch(offset)).timeout(
        const Duration(seconds: 12),
      );
      if (!mounted) return;
      setState(() {
        _offset = offset;
        _rows = data;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<List<Map<String, dynamic>>> _fetch(int offset) async {
    final client = SupabaseService.client;
    final owner = client.auth.currentUser?.id;
    if (owner == null) throw StateError('Sign in required');
    final result = await client.rpc(
      'customer_refund_history',
      params: {'p_order_id': widget.orderId, 'p_offset': offset},
    );
    if (client.auth.currentUser?.id != owner) {
      throw StateError('Account changed');
    }
    return List<Map<String, dynamic>>.from(result as List);
  }

  @override
  Widget build(BuildContext context) {
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    final rows = _rows;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CustomTextButton.icon(
          onPressed: _busy ? null : () => _read(0),
          icon: const Icon(Icons.receipt_long),
          label: Text(ar ? 'سجل الاسترداد' : 'Refund history'),
        ),
        if (_busy)
          const LinearProgressIndicator()
        else if (_failed)
          Text(
            ar
                ? 'تعذر تحميل السجل. حاول مجددًا.'
                : 'Could not load history. Try again.',
          )
        else if (rows != null) ...[
          if (rows.isEmpty)
            Text(ar ? 'لا توجد عمليات استرداد.' : 'No refunds recorded.'),
          for (final row in rows.take(20)) _receipt(context, row, ar),
          Wrap(
            children: [
              if (_offset > 0)
                CustomTextButton(
                  onPressed: () => _read(_offset - 20),
                  child: Text(ar ? 'السابق' : 'Previous'),
                ),
              if (rows.length > 20)
                CustomTextButton(
                  onPressed: () => _read(_offset + 20),
                  child: Text(ar ? 'التالي' : 'Next'),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _receipt(BuildContext context, Map<String, dynamic> row, bool ar) {
    final label = switch (row['status']) {
      'succeeded' => ar ? 'تم الاسترداد' : 'Refund confirmed',
      'failed' => ar ? 'تعذّر الاسترداد' : 'Refund failed',
      'pending' => ar ? 'طلب قيد المعالجة' : 'Request pending',
      _ => ar ? 'بانتظار التحقق' : 'Awaiting verification',
    };
    final at = DateTime.tryParse(
      (row['completed_at'] ?? row['requested_at']).toString(),
    );
    return ListTile(
      title: Text('$label · ${row['amount']} ${row['currency']}'),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (at != null)
            Text(
              MaterialLocalizations.of(context).formatMediumDate(at.toLocal()),
            ),
          SelectableText(
            '${row['reference']}',
            textDirection: TextDirection.ltr,
          ),
        ],
      ),
    );
  }
}
