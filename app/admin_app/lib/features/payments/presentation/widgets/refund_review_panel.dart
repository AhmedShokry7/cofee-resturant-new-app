import 'package:admin_app/core/feedback/admin_toastification.dart';
import 'package:material_ui/material_ui.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/services/supabase_service.dart';
import 'package:admin_app/shared/widgets/admin_dialog_chrome.dart';

const refundReviewEnabled = bool.fromEnvironment('MOYASAR_REFUND_REVIEW');
const refundAllocationUiEnabled = bool.fromEnvironment(
  'MOYASAR_REFUND_ALLOCATION',
  defaultValue: false,
);
String _label(String en, String ar) => AppLocale.instance.isArabic ? ar : en;
String get refundReviewTitle =>
    _label('Refund approvals', 'اعتمادات الاسترداد');

Future<void> editRefundAllocationPolicy(
  BuildContext context,
  String branch,
) async {
  final client = SupabaseService.client;
  try {
    final current = Map<String, dynamic>.from(
      await client.rpc(
        'admin_refund_allocation_policy',
        params: {'p_branch': branch},
      ) as Map,
    );
    if (!context.mounted) return;
    var enabled = current['enabled'] == true;
    var full = current['allow_full'] == true;
    var partial = current['allow_partial'] == true;
    var products = current['allow_product_level'] == true;
    var quantity = current['allow_quantity'] == true;
    var delivery = current['delivery_refundable'] == true;
    var bundle = current['bundle_mode']?.toString() ?? 'whole_bundle';
    var earned = current['loyalty_earned_treatment']?.toString() ?? 'retain';
    var redeemed =
        current['loyalty_redeemed_treatment']?.toString() ?? 'retain';
    var inventory =
        current['inventory_restoration']?.toString() ?? 'no_restock';
    var maximum = current['maximum_minor']?.toString() ?? '';
    var threshold = current['approval_minor']?.toString() ?? '';
    final form = GlobalKey<FormState>();
    final save = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: Text(_label('Item refund policy', 'سياسة استرداد المنتجات')),
          content: SizedBox(
            width: AppDimensions.dialogPanelWidth,
            child: SingleChildScrollView(
              child: Form(
                key: form,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _label(
                        'No allocation policy is active until an authorized owner configures and enables it. Existing payment safeguards still apply.',
                        'لا تُفعّل سياسة التوزيع حتى يضبطها ويعتمدها مسؤول مخوّل. تبقى ضمانات الدفع الحالية سارية.',
                      ),
                    ),
                    SwitchListTile(
                      title: Text(
                        _label('Enable this policy', 'تفعيل السياسة'),
                      ),
                      value: enabled,
                      onChanged: (v) => update(() => enabled = v),
                    ),
                    SwitchListTile(
                      title: Text(
                        _label('Full order refunds', 'استرداد الطلب كاملاً'),
                      ),
                      value: full,
                      onChanged: (v) => update(() => full = v),
                    ),
                    SwitchListTile(
                      title: Text(_label('Partial refunds', 'استرداد جزئي')),
                      value: partial,
                      onChanged: (v) => update(() => partial = v),
                    ),
                    SwitchListTile(
                      title: Text(
                        _label('Product allocation', 'توزيع حسب المنتج'),
                      ),
                      value: products,
                      onChanged: (v) => update(() => products = v),
                    ),
                    SwitchListTile(
                      title: Text(
                        _label('Quantity selection', 'اختيار الكمية'),
                      ),
                      value: quantity,
                      onChanged: (v) => update(() => quantity = v),
                    ),
                    SwitchListTile(
                      title: Text(
                        _label(
                          'Delivery fee refundable',
                          'رسوم التوصيل قابلة للاسترداد',
                        ),
                      ),
                      value: delivery,
                      onChanged: (v) => update(() => delivery = v),
                    ),
                    DropdownButtonFormField<String>(
                      initialValue: bundle,
                      decoration: InputDecoration(
                        labelText: _label('Bundle treatment', 'معالجة الباقة'),
                      ),
                      items: [
                        DropdownMenuItem(
                          value: 'whole_bundle',
                          child: Text(_label('Whole bundle', 'الباقة كاملة')),
                        ),
                      ],
                      onChanged: (v) => update(() => bundle = v ?? bundle),
                    ),
                    DropdownButtonFormField<String>(
                      initialValue: earned,
                      decoration: InputDecoration(
                        labelText: _label('Earned points', 'النقاط المكتسبة'),
                      ),
                      items: [
                        DropdownMenuItem(
                          value: 'retain',
                          child: Text(_label('Retain', 'الإبقاء عليها')),
                        ),
                        DropdownMenuItem(
                          value: 'reverse_proportionally',
                          child: Text(
                            _label('Reverse proportionally', 'عكسها بالتناسب'),
                          ),
                        ),
                      ],
                      onChanged: (v) => update(() => earned = v ?? earned),
                    ),
                    DropdownButtonFormField<String>(
                      initialValue: redeemed,
                      decoration: InputDecoration(
                        labelText: _label(
                          'Redeemed points',
                          'النقاط المستخدمة',
                        ),
                      ),
                      items: [
                        DropdownMenuItem(
                          value: 'retain',
                          child: Text(_label('Retain', 'الإبقاء عليها')),
                        ),
                        DropdownMenuItem(
                          value: 'restore_proportionally',
                          child: Text(
                            _label(
                              'Restore proportionally',
                              'إعادتها بالتناسب',
                            ),
                          ),
                        ),
                      ],
                      onChanged: (v) => update(() => redeemed = v ?? redeemed),
                    ),
                    DropdownButtonFormField<String>(
                      initialValue: inventory,
                      decoration: InputDecoration(
                        labelText: _label('Inventory', 'المخزون'),
                      ),
                      items: [
                        DropdownMenuItem(
                          value: 'no_restock',
                          child: Text(
                            _label('Do not restock', 'عدم إعادة التخزين'),
                          ),
                        ),
                        DropdownMenuItem(
                          value: 'after_return_confirmation',
                          child: Text(
                            _label(
                              'Restock after confirmed return',
                              'إعادة التخزين بعد تأكيد الاستلام',
                            ),
                          ),
                        ),
                      ],
                      onChanged: (v) =>
                          update(() => inventory = v ?? inventory),
                    ),
                    Text(
                      _label(
                        'Discounts and coupons follow the captured paid amounts; VAT uses the original tax snapshot.',
                        'تُحسب الخصومات والقسائم من المبالغ المدفوعة المسجلة، وتُستخدم بيانات الضريبة الأصلية.',
                      ),
                    ),
                    for (final field in [
                      (
                        title: _label(
                          'Maximum minor units (blank = no extra cap)',
                          'الحد بالوحدات الصغرى (فارغ = دون حد إضافي)',
                        ),
                        initial: maximum,
                        isMax: true,
                      ),
                      (
                        title: _label(
                          'Second approval threshold (minor units)',
                          'حد اعتماد المراجع الثاني (الوحدات الصغرى)',
                        ),
                        initial: threshold,
                        isMax: false,
                      ),
                    ])
                      TextFormField(
                        initialValue: field.initial,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(labelText: field.title),
                        onChanged: (value) => field.isMax
                            ? maximum = value.trim()
                            : threshold = value.trim(),
                        validator: (value) {
                          final raw = value?.trim() ?? '';
                          if (raw.isEmpty && field.isMax) return null;
                          final number = int.tryParse(raw);
                          return number == null || number < 0
                              ? _label(
                                  'Enter a non-negative integer',
                                  'أدخل رقماً صحيحاً غير سالب',
                                )
                              : null;
                        },
                      ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(d),
              child: Text(_label('Cancel', 'إلغاء')),
            ),
            FilledButton(
              onPressed: () {
                if (form.currentState!.validate()) Navigator.pop(d, true);
              },
              child: Text(
                _label('Save explicit policy', 'حفظ السياسة المحددة'),
              ),
            ),
          ],
        ),
      ),
    );
    if (save != true || !context.mounted) return;
    await client.rpc(
      'admin_refund_allocation_policy',
      params: {
        'p_branch': branch,
        'p_policy': {
          'version': current['version'] ?? 0,
          'enabled': enabled,
          'allow_full': full,
          'allow_partial': partial,
          'allow_product_level': products,
          'allow_quantity': quantity,
          'delivery_refundable': delivery,
          'bundle_mode': bundle,
          'discount_treatment': 'refund_actual_paid',
          'coupon_treatment': 'refund_as_paid',
          'vat_treatment': 'snapshot_exact',
          'loyalty_earned_treatment': earned,
          'loyalty_redeemed_treatment': redeemed,
          'inventory_restoration': inventory,
          'maximum_minor': int.tryParse(maximum),
          'approval_minor': int.tryParse(threshold),
          'required_reason': true,
        },
      },
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showAppToast(
        SnackBar(
          content: Text(
            _label('Item refund policy saved', 'تم حفظ سياسة استرداد المنتجات'),
          ),
        ),
      );
    }
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showAppToast(
        SnackBar(
          content: Text(
            _label(
              'Policy was not saved. Check permission and reload the current version.',
              'لم تُحفظ السياسة. تحقق من الصلاحية وأعد تحميل الإصدار الحالي.',
            ),
          ),
        ),
      );
    }
  }
}

Future<void> editRefundPolicy(BuildContext context, String branch) async {
  try {
    final client = SupabaseService.client;
    final rules = await client.rpc(
      'admin_refund_policy',
      params: {'p_branch': branch},
    ) as Map?;
    if (!context.mounted) return;
    bool full = rules?['allow_full'] == true,
        partial = rules?['allow_partial'] == true;
    String limit = rules?['maximum_minor']?.toString() ?? '';
    String threshold = rules?['approval_minor']?.toString() ?? '';
    final form = GlobalKey<FormState>();
    Widget amount(
      String title,
      String initial,
      ValueChanged<String> change,
      int min,
    ) => TextFormField(
      initialValue: initial,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(labelText: title),
      onChanged: (text) => change(text.trim()),
      validator: (text) {
        final raw = text?.trim() ?? '';
        if (raw.isEmpty) return null;
        final value = int.tryParse(raw);
        return !RegExp(r'^[0-9]+$').hasMatch(raw) ||
                value == null ||
                value < min ||
                value > 999999999999
            ? _label('Invalid halala amount', 'قيمة غير صالحة بالهللة')
            : null;
      },
    );
    final save = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: Text(_label('Branch refund policy', 'سياسة استرداد الفرع')),
          content: adminDialogFormContent(
            width: AppDimensions.dialogPanelWidth,
            child: SingleChildScrollView(
              child: Form(
                key: form,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _label(
                        'Changing this branch policy invalidates previous approvals.',
                        'تغيير سياسة هذا الفرع يلغي صلاحية الاعتمادات السابقة.',
                      ),
                    ),
                    SwitchListTile(
                      title: Text(_label('Full balance', 'كامل الرصيد')),
                      value: full,
                      onChanged: (v) => update(() => full = v),
                    ),
                    SwitchListTile(
                      title: Text(_label('Partial refund', 'استرداد جزئي')),
                      value: partial,
                      onChanged: (v) => update(() => partial = v),
                    ),
                    amount(
                      _label(
                        'Maximum per refund (halalas)',
                        'الحد لكل عملية بالهللة',
                      ),
                      limit,
                      (v) => limit = v,
                      1,
                    ),
                    amount(
                      _label(
                        'Approval from (halalas)',
                        'الاعتماد ابتداءً من (هللة)',
                      ),
                      threshold,
                      (v) => threshold = v,
                      0,
                    ),
                    Text(
                      _label(
                        'Blank maximum means remaining balance. Blank approval means no second reviewer. Zero requires approval for every amount.',
                        'ترك الحد فارغًا يعني الرصيد المتبقي. ترك الاعتماد فارغًا يعني عدم اشتراط مراجع ثانٍ. الصفر يفرض اعتماد كل مبلغ.',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(d),
              child: Text(_label('Cancel', 'إلغاء')),
            ),
            FilledButton(
              onPressed: () {
                if (form.currentState!.validate()) Navigator.pop(d, true);
              },
              child: Text(_label('Apply to branch', 'تطبيق على الفرع')),
            ),
          ],
        ),
      ),
    );
    if (save != true || !context.mounted) return;
    await client.rpc(
      'admin_refund_policy',
      params: {
        'p_branch': branch,
        'p_rules': {
          'version': rules?['version'] ?? 0,
          'allow_full': full,
          'allow_partial': partial,
          'maximum_minor': int.tryParse(limit),
          'approval_minor': int.tryParse(threshold),
        },
      },
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showAppToast(
        SnackBar(content: Text(_label('Policy saved', 'تم حفظ السياسة'))),
      );
    }
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showAppToast(
        SnackBar(
          content: Text(
            _label(
              'Check permissions and reload.',
              'تحقق من الصلاحيات وأعد التحميل.',
            ),
          ),
        ),
      );
    }
  }
}

/// A null result means no provider call is permitted.
Future<String?> requestRefundReview(
  BuildContext context,
  String orderId,
  int? partialMinor,
  String operation,
) async {
  if (!refundReviewEnabled) return operation;
  String reason = '';
  final accepted = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text(refundReviewTitle),
      content: adminDialogFormContent(
        child: TextField(
          maxLength: 500,
          decoration: InputDecoration(
            labelText: _label('Reason (required)', 'السبب (مطلوب)'),
          ),
          onChanged: (value) => reason = value.trim(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog),
          child: Text(_label('Cancel', 'إلغاء')),
        ),
        FilledButton(
          onPressed: () {
            if (reason.isNotEmpty) Navigator.pop(dialog, true);
          },
          child: Text(_label('Continue', 'متابعة')),
        ),
      ],
    ),
  );
  if (accepted != true || !context.mounted) return null;
  final response = await SupabaseService.client.rpc(
    'admin_request_refund_review',
    params: {
      'p_order': orderId,
      'p_partial_minor': partialMinor,
      'p_reason': reason,
    },
  );
  if (!context.mounted) return null;
  if (response['decision'] == 'unconfigured') return operation;
  if (response['decision'] == 'pending') {
    ScaffoldMessenger.of(context).showAppToast(
      SnackBar(
        content: Text(
          _label(
            'Awaiting a second employee’s approval. Return to this order after approval.',
            'بانتظار اعتماد موظف آخر. عُد إلى الطلب بعد الاعتماد.',
          ),
        ),
      ),
    );
    return null;
  }
  if (!const {'automatic', 'approved'}.contains(response['decision'])) {
    return null;
  }
  return response['id'] as String;
}

class RefundReviewPanel extends StatefulWidget {
  const RefundReviewPanel({super.key});
  @override
  State<RefundReviewPanel> createState() => _RefundReviewPanelState();
}

class _RefundReviewPanelState extends State<RefundReviewPanel> {
  int offset = 0;
  bool busy = false;
  late Future<List> page;
  @override
  void initState() {
    super.initState();
    page = read();
  }

  Future<List> read() async => await SupabaseService.client.rpc(
    'admin_refund_reviews',
    params: {'p_offset': offset},
  ) as List;
  void refresh(int start) => setState(() {
    offset = start;
    page = read();
  });
  Future<void> decide(Map row, bool approve) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final yes = await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
          title: Text(
            approve
                ? _label('Approve request?', 'اعتماد الطلب؟')
                : _label('Reject request?', 'رفض الطلب؟'),
          ),
          content: Text(
            '${row['order_number']} · ${row['amount_minor']} ${_label("halalas", "هللة")}\n${row['reason']}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(d),
              child: Text(_label('Back', 'رجوع')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(d, true),
              child: Text(_label('Confirm', 'تأكيد')),
            ),
          ],
        ),
      );
      if (yes != true || !mounted) return;
      await SupabaseService.client.rpc(
        'admin_decide_refund',
        params: {'p_review': row['id'], 'p_approve': approve},
      );
      if (mounted) refresh(0);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showAppToast(
          SnackBar(
            content: Text(
              _label(
                'Decision unavailable. Refresh before retrying.',
                'تعذّر تسجيل القرار. حدّث القائمة قبل المحاولة.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(refundReviewTitle),
      actions: [
        IconButton(
          tooltip: _label('Refresh', 'تحديث'),
          onPressed: busy ? null : () => refresh(0),
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: FutureBuilder<List>(
      future: page,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Text(
              _label('Could not load approvals', 'تعذّر تحميل الاعتمادات'),
            ),
          );
        }
        final rows = snapshot.data!;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              _label(
                'Approval does not move funds. The requester must confirm the same amount from the order.',
                'الاعتماد لا ينقل الأموال. يؤكد مقدم الطلب المبلغ نفسه من شاشة الطلب.',
              ),
            ),
            if (rows.isEmpty) Text(_label('No reviews', 'لا توجد طلبات')),
            for (final row in rows.take(50))
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${row['branch_code']} · ${row['order_number']} · SAR ${((row['amount_minor'] as int) / 100).toStringAsFixed(2)}',
                      ),
                      Text(row['reason'] as String),
                      Text(
                        '${row['requested_at']} · ${row['current_policy'] == true ? row['status'] ?? row['decision'] : _label("Previous policy", "سياسة سابقة")}',
                      ),
                      if (row['may_approve'] == true &&
                          row['mine'] == false &&
                          row['decision'] == 'pending' &&
                          row['current_policy'] == true)
                        Wrap(
                          children: [
                            FilledButton(
                              onPressed: busy ? null : () => decide(row, true),
                              child: Text(_label('Approve', 'اعتماد')),
                            ),
                            TextButton(
                              onPressed: busy ? null : () => decide(row, false),
                              child: Text(_label('Reject', 'رفض')),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            Wrap(
              children: [
                if (offset > 0)
                  TextButton(
                    onPressed: () => refresh(offset - 50),
                    child: Text(_label('Previous', 'السابق')),
                  ),
                if (rows.length > 50)
                  TextButton(
                    onPressed: () => refresh(offset + 50),
                    child: Text(_label('Next', 'التالي')),
                  ),
              ],
            ),
          ],
        );
      },
    ),
  );
}
