import 'package:admin_app/core/feedback/admin_toastification.dart';
import 'package:material_ui/material_ui.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/services/supabase_service.dart';
import 'package:admin_app/core/services/excel_report_saver.dart';
import 'package:admin_app/features/payments/data/settlement_csv.dart';

String _s(String en, String ar) => AppLocale.instance.isArabic ? ar : en;
String get paymentReportTitle => _s('Payment overview', 'ملخص المدفوعات');

String formatMinor(int value) =>
    '${value < 0 ? '-' : ''}${value.abs() ~/ 100}.${(value.abs() % 100).toString().padLeft(2, '0')}';

// Compare each currency separately. The report also contains branch and
// method subtotals which would double count the same transactions.
void verifyPaymentExport(List summary, Iterable<Map> transactions) {
  final totals = <String, (int, int, int)>{};
  for (final row in transactions) {
    final currency = row['currency_code'] as String;
    final (count, gross, refunds) = totals[currency] ?? (0, 0, 0);
    final paid = const {'captured', 'refunded'}.contains(row['status']);
    totals[currency] = (
      count + 1,
      gross + (paid ? row['amount_minor'] as int : 0),
      refunds + (row['refunded_minor'] as int),
    );
  }
  for (final group in summary.where((g) => g['scope'] == 3)) {
    if (totals.remove(group['currency_code']) !=
        (
          group['transactions'],
          group['gross_minor'],
          group['refunded_minor'],
        )) {
      throw StateError('Payment totals changed during export');
    }
  }
  if (totals.isNotEmpty) throw StateError('Unexpected payment currency');
}

class PaymentReportPage extends StatefulWidget {
  const PaymentReportPage({super.key, this.fetch});
  final Future<Map> Function(Map<String, dynamic>)? fetch;
  @override
  State<PaymentReportPage> createState() => _PaymentReportPageState();
}

class _PaymentReportPageState extends State<PaymentReportPage> {
  final query = TextEditingController();
  DateTime first = DateUtils.dateOnly(DateTime.now());
  DateTime last = DateUtils.dateOnly(DateTime.now());
  String? status, branch, method;
  int offset = 0;
  bool busy = false;
  late Future<Map> page;
  late Map<String, dynamic> params;
  @override
  void initState() {
    super.initState();
    read(0);
  }

  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  Future<Map> fetch(Map<String, dynamic> args) async {
    if (widget.fetch != null) return widget.fetch!(args);
    return await SupabaseService.client.rpc(
      'admin_payment_report',
      params: args,
    ) as Map;
  }

  void read(int start) {
    offset = start;
    params = {
      'p_from': first.toUtc().toIso8601String(),
      'p_to': DateTime(
        last.year,
        last.month,
        last.day + 1,
      ).toUtc().toIso8601String(),
      'p_branch': branch,
      'p_status': status,
      'p_method': method,
      'p_search': start == 0 ? query.text.trim() : params['p_search'],
      'p_offset': start,
    };
    page = fetch(params);
  }

  Future<void> range() async {
    final dates = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
      initialDateRange: DateTimeRange(start: first, end: last),
    );
    if (!mounted || dates == null) return;
    setState(() {
      first = dates.start;
      last = dates.end;
      read(0);
    });
  }

  Future<void> export(Map data, bool csv) async {
    if (busy) return;
    final filter = params;
    setState(() => busy = true);
    try {
      final rows = <List<String>>[
        [
          'id',
          'order',
          'provider_reference',
          'created_at',
          'branch',
          'method',
          'status',
          'currency',
          'amount_minor',
          'refunded_minor',
        ],
      ];
      final seen = <String>{};
      final transactions = <Map>[];
      for (int i = 0; i < 100; i++) {
        final response = i == 0 && filter['p_offset'] == 0
            ? data
            : await fetch({...filter, 'p_offset': i * 50});
        if (!mounted) return;
        final list = response['rows'] as List;
        for (final row in list.take(50)) {
          if (!seen.add(row['id'] as String)) {
            throw StateError('Report changed');
          }
          transactions.add(row as Map);
          rows.add([
            for (final key in [
              'id',
              'order_number',
              'provider_reference',
              'created_at',
              'branch_code',
              'method',
              'status',
              'currency_code',
              'amount_minor',
              'refunded_minor',
            ])
              row[key]?.toString() ?? '',
          ]);
        }
        if (list.length <= 50) break;
        if (i == 99) throw StateError('Narrow date range');
      }
      verifyPaymentExport(data['summary'] as List, transactions);
      if (csv) {
        await SettlementCsv.save(rows, paymentReportTitle);
      } else {
        await ExcelReportSaver.save(
          rows: rows,
          dialogTitle: paymentReportTitle,
          baseName: 'payments',
          sheetName: 'Payments',
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showAppToast(
          SnackBar(
            content: Text(
              _s(
                'Refresh or narrow the date range before exporting.',
                'حدّث التقرير أو قلّص الفترة قبل التصدير.',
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
  Widget build(BuildContext context) {
    final dates = MaterialLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(paymentReportTitle),
        actions: [
          IconButton(
            tooltip: _s('Payment alerts', 'تنبيهات المدفوعات'),
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () => _showEvents(context),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            _s(
              'Transactions created in the selected period. Refunds are cumulative. Net excludes fees and is not a bank deposit.',
              'حسب تاريخ إنشاء العملية، مع الاستردادات التراكمية. الصافي قبل الرسوم ولا يمثل إيداعًا بنكيًا.',
            ),
          ),
          TextField(
            controller: query,
            maxLength: 100,
            onSubmitted: (_) => setState(() => read(0)),
            decoration: InputDecoration(
              labelText: _s(
                'Order, customer or reference',
                'الطلب أو العميل أو المرجع',
              ),
              suffixIcon: IconButton(
                icon: const Icon(Icons.search),
                onPressed: () => setState(() => read(0)),
              ),
            ),
          ),
          Wrap(
            spacing: 8,
            children: [
              TextButton(
                onPressed: range,
                child: Text(
                  '${dates.formatShortDate(first)} – ${dates.formatShortDate(last)}',
                ),
              ),
              for (final days in [1, 7, 30])
                ActionChip(
                  label: Text('$days ${_s("days", "يوم")}'),
                  onPressed: () => setState(() {
                    last = DateUtils.dateOnly(DateTime.now());
                    first = DateTime(
                      last.year,
                      last.month,
                      last.day - days + 1,
                    );
                    read(0);
                  }),
                ),
              DropdownButton<String>(
                value: status ?? '',
                items: [
                  for (final s in [
                    '',
                    'captured',
                    'refunded',
                    'failed',
                    'pending',
                    'authorized',
                    'voided',
                  ])
                    DropdownMenuItem(
                      value: s,
                      child: Text(
                        s.isEmpty ? _s('All statuses', 'كل الحالات') : s,
                      ),
                    ),
                ],
                onChanged: (s) => setState(() {
                  status = s == '' ? null : s;
                  read(0);
                }),
              ),
              if (branch != null || method != null)
                TextButton(
                  onPressed: () => setState(() {
                    branch = null;
                    method = null;
                    read(0);
                  }),
                  child: Text(
                    _s('Clear branch and method', 'إلغاء تصفية الفرع والطريقة'),
                  ),
                ),
            ],
          ),
          FutureBuilder<Map>(
            future: page,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const LinearProgressIndicator();
              }
              if (snapshot.hasError) {
                return TextButton(
                  onPressed: () => setState(() => read(offset)),
                  child: Text(_s('Retry', 'إعادة المحاولة')),
                );
              }
              final data = snapshot.data!;
              final list = data['rows'] as List;
              final groups = data['summary'] as List;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (groups.isEmpty)
                    Text(_s('No transactions', 'لا توجد عمليات')),
                  for (final group in groups.where((g) => g['scope'] == 3))
                    summary(group),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final g in groups.where((g) => g['scope'] != 3))
                        ActionChip(
                          label: Text(
                            "${g['branch_code'] ?? g['method']} · ${g['currency_code']} ${formatMinor(g['gross_minor'])}",
                          ),
                          onPressed: () => setState(() {
                            if (g['method'] != null) {
                              method = g['method'];
                            } else {
                              branch = g['branch_id'];
                            }
                            read(0);
                          }),
                        ),
                    ],
                  ),
                  Wrap(
                    children: [
                      for (final csv in [true, false])
                        TextButton(
                          onPressed: busy || list.isEmpty
                              ? null
                              : () => export(data, csv),
                          child: Text(csv ? 'CSV' : 'Excel'),
                        ),
                      if (offset > 0)
                        TextButton(
                          onPressed: () => setState(() => read(offset - 50)),
                          child: Text(_s('Previous', 'السابق')),
                        ),
                      if (list.length > 50)
                        TextButton(
                          onPressed: () => setState(() => read(offset + 50)),
                          child: Text(_s('Next', 'التالي')),
                        ),
                    ],
                  ),
                  for (final row in list.take(50))
                    ExpansionTile(
                      key: ValueKey(row['id']),
                      title: Text(
                        "${row['order_number']} · ${row['currency_code']} ${formatMinor(row['amount_minor'])}",
                      ),
                      subtitle: Text(
                        "${row['branch_code']} · ${row['method']} · ${row['status']}",
                      ),
                      children: [
                        SelectableText(
                          [
                            row['provider_reference'] ?? row['id'],
                            for (final key in [
                              'created_at',
                              'paid_at',
                              'refunded_at',
                            ])
                              if (row[key] != null) '$key · ${row[key]}',
                            "${_s('Refunded', 'مسترد')} · ${formatMinor(row['refunded_minor'])}",
                          ].join('\n'),
                        ),
                        if (row['order_id'] != null)
                          TextButton(
                            onPressed: () =>
                                _showEvents(context, row['order_id'] as String),
                            child: Text(
                              _s('Order timeline', 'سجل عمليات الطلب'),
                            ),
                          ),
                      ],
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget summary(Map g) {
    final gross = g['gross_minor'] as int;
    final refunds = g['refunded_minor'] as int;
    final rate = 100 * g['successful'] / g['transactions'];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "${g['currency_code']} · ${_s('Net', 'الصافي')} ${formatMinor(gross - refunds)}",
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Text(
              "${_s('Gross', 'الإجمالي')} ${formatMinor(gross)} · ${_s('Refunds', 'المسترد')} ${formatMinor(refunds)}",
            ),
            Text(
              "${_s('Successful', 'ناجحة')} ${g['successful']}/${g['transactions']} (${rate.toStringAsFixed(1)}%) · ${_s('Failed', 'فاشلة')} ${g['failed']} · ${_s('Pending', 'معلقة')} ${g['pending']}",
            ),
            if (g['unresolved_refunds'] > 0)
              Text(
                "${_s('Unconfirmed refunds', 'استردادات غير مؤكدة')} ${g['unresolved_refunds']}",
              ),
          ],
        ),
      ),
    );
  }
}

Future<void> _showEvents(BuildContext context, [String? order]) =>
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => PaymentEventsPage(order: order)),
    );

class PaymentEventsPage extends StatefulWidget {
  const PaymentEventsPage({super.key, this.order, this.fetch});
  final String? order;
  final Future<List> Function(int?)? fetch;

  @override
  State<PaymentEventsPage> createState() => _PaymentEventsPageState();
}

class _PaymentEventsPageState extends State<PaymentEventsPage> {
  final cursors = <int?>[null];
  late Future<List> events = read();

  Future<List> read() async {
    final before = cursors.last;
    if (widget.fetch != null) return widget.fetch!(before);
    return await SupabaseService.client.rpc(
      widget.order == null
          ? 'admin_moyasar_alerts'
          : 'admin_moyasar_order_events',
      params: {
        'p_before': before,
        if (widget.order != null) 'p_order': widget.order,
      },
    ) as List;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        widget.order == null
            ? _s('Payment alerts', 'تنبيهات المدفوعات')
            : _s('Order timeline', 'سجل عمليات الطلب'),
      ),
    ),
    body: FutureBuilder<List>(
      future: events,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: TextButton(
              onPressed: () => setState(() {
                events = read();
              }),
              child: Text(
                _s('Could not load. Retry', 'تعذّر التحميل. أعد المحاولة'),
              ),
            ),
          );
        }
        final rows = snapshot.requireData;
        return ListView(
          children: [
            if (rows.isEmpty)
              ListTile(
                title: Text(_s('No recorded events', 'لا توجد أحداث مسجلة')),
              ),
            for (final row in rows.take(50))
              ListTile(
                title: Text(
                  [
                    if (row['branch_code'] != null) row['branch_code'],
                    if (row['order_number'] != null) row['order_number'],
                    _eventLabel(row['source_name'] as String),
                    _eventLabel(row['state'] as String),
                  ].join(' · '),
                ),
                subtitle: Text(
                  [
                    DateTime.parse(row['recorded_at'] as String)
                        .toLocal()
                        .toString()
                        .split('.')
                        .first,
                    if (row['amount_minor'] != null)
                      "${row['currency_code']} ${formatMinor(row['amount_minor'])}",
                  ].join(' · '),
                ),
              ),
            Wrap(
              children: [
                if (cursors.length > 1)
                  TextButton(
                    onPressed: () => setState(() {
                      cursors.removeLast();
                      events = read();
                    }),
                    child: Text(_s('Previous', 'السابق')),
                  ),
                if (rows.length > 50)
                  TextButton(
                    onPressed: () => setState(() {
                      cursors.add(rows[49]['id'] as int);
                      events = read();
                    }),
                    child: Text(_s('Next', 'التالي')),
                  ),
              ],
            ),
          ],
        );
      },
    ),
  );
}

String _eventLabel(String code) {
  const labels = {
    'payment': 'الدفع',
    'refund': 'الاسترداد',
    'review': 'الاعتماد',
    'issue': 'يتطلب مراجعة',
    'checkout': 'تنفيذ الطلب',
    'settlement': 'التسوية',
    'pending': 'قيد المعالجة',
    'captured': 'تم التحصيل',
    'unverified': 'غير مؤكد',
    'succeeded': 'نجحت العملية',
    'failed': 'تعذرت العملية',
    'unknown': 'بانتظار التحقق',
    'approved': 'معتمد',
    'rejected': 'مرفوض',
    'automatic': 'اعتماد تلقائي',
    'finalized': 'مكتمل',
    'refunded': 'تم الاسترداد',
    'refunding': 'جارٍ الاسترداد',
    'retry_exhausted': 'استنفدت محاولات التحقق',
  };
  return _s(code.replaceAll('_', ' '), labels[code] ?? code);
}
