import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toastification/toastification.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/features/orders/data/repositories/order_repository.dart';
import 'package:new_coffee/features/orders/presentation/views/widgets/order_invoice_card.dart';

import 'support/toastification_test_setup.dart';

class _InvoiceRepository implements OrderInvoiceRepository {
  _InvoiceRepository(this.result);

  final Future<OrderInvoice?> result;
  int calls = 0;
  final intents = <String>[];
  final artifacts = <String>[];
  final adjustmentIntents = <String>[];
  final adjustmentArtifacts = <String>[];

  @override
  Future<OrderInvoice?> invoiceForOrder(
    String orderId, {
    String intent = 'view',
    String artifact = 'pdfa3_xml',
  }) {
    calls++;
    intents.add(intent);
    artifacts.add(artifact);
    return result;
  }

  @override
  Future<OrderInvoiceAdjustment?> invoiceAdjustmentDocument(
    OrderInvoiceAdjustment adjustment, {
    String intent = 'view',
    String artifact = 'pdfa3_xml',
  }) => _recordAdjustmentAction(adjustment, intent: intent, artifact: artifact);

  Future<OrderInvoiceAdjustment?> _recordAdjustmentAction(
    OrderInvoiceAdjustment adjustment, {
    required String intent,
    required String artifact,
  }) async {
    adjustmentIntents.add(intent);
    adjustmentArtifacts.add(artifact);
    return adjustment.withDocument(
      documentStatus: 'ready',
      documentUrl:
          'https://storage.example/signed/${adjustment.adjustmentNumber}.pdf',
      xmlDocumentUrl:
          'https://storage.example/signed/${adjustment.adjustmentNumber}.xml',
      deliveryHistory: [
        {'intent': intent, 'outcome': 'authorized'},
      ],
    );
  }
}

OrderInvoice _invoice({
  String status = 'issued',
  String invoiceNumber = 'INV-100',
  DateTime? issuedAt,
  String? documentUrl,
  String? xmlDocumentUrl,
  List<OrderInvoiceAdjustment> adjustments = const [],
  Map<String, dynamic> snapshot = const {},
}) => OrderInvoice(
  invoiceId: 'invoice-1',
  invoiceNumber: invoiceNumber,
  invoiceType: 'simplified',
  status: status,
  issuedAt: issuedAt ?? DateTime.utc(2026, 11, 24),
  currencyCode: 'SAR',
  snapshot: snapshot,
  documentUrl: documentUrl,
  xmlDocumentUrl: xmlDocumentUrl,
  adjustments: adjustments,
);

Widget _app(
  OrderInvoiceRepository repository, {
  Future<bool> Function(Uri)? open,
}) => ToastificationWrapper(
  child: MaterialApp(
    home: Scaffold(
      body: ListView(
        children: [
          const Text('Order receipt remains visible'),
          OrderInvoiceCard(
            orderId: 'order-1',
            repository: repository,
            openDocument: open,
          ),
        ],
      ),
    ),
  ),
);

void main() {
  setUp(resetToastificationForTest);
  tearDown(resetToastificationForTest);
  testWidgets('shows a recoverable message when the document launcher throws', (
    tester,
  ) async {
    final repository = _InvoiceRepository(
      Future.value(
        _invoice(documentUrl: 'https://storage.example/signed/invoice.pdf'),
      ),
    );
    await tester.pumpWidget(
      _app(
        repository,
        open: (_) async {
          throw StateError('Launcher unavailable');
        },
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.downloadInvoice));
    await tester.pumpAndSettle();
    expect(find.text(S.invoiceDownloadFailed), findsOneWidget);
    expect(repository.intents, ['view', 'download']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('prints through an authorized short-lived document URL', (
    tester,
  ) async {
    final repository = _InvoiceRepository(
      Future.value(
        _invoice(documentUrl: 'https://storage.example/signed/invoice.pdf'),
      ),
    );
    Uri? opened;
    await tester.pumpWidget(
      _app(
        repository,
        open: (uri) async {
          opened = uri;
          return true;
        },
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.invoicePrint));
    await tester.pumpAndSettle();
    expect(opened?.path, '/signed/invoice.pdf');
    expect(repository.intents, ['view', 'print']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('downloads signed XML with a separate audited action', (
    tester,
  ) async {
    final repository = _InvoiceRepository(
      Future.value(
        _invoice(
          documentUrl: 'https://storage.example/signed/invoice.pdf',
          xmlDocumentUrl: 'https://storage.example/signed/invoice.xml',
        ),
      ),
    );
    Uri? opened;
    await tester.pumpWidget(
      _app(
        repository,
        open: (uri) async {
          opened = uri;
          return true;
        },
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.invoiceDownloadXml));
    await tester.pumpAndSettle();
    expect(opened?.path, '/signed/invoice.xml');
    expect(repository.intents, ['view', 'download']);
    expect(repository.artifacts, ['pdfa3_xml', 'xml']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('delivers a cleared credit note through its owner-scoped URL', (
    tester,
  ) async {
    final adjustment = OrderInvoiceAdjustment(
      adjustmentId: 'adjustment-1',
      adjustmentNumber: 'CN-100',
      documentType: 'credit_note',
      status: 'reported',
      amount: 11.5,
      currencyCode: 'SAR',
      documentStatus: 'pending',
      issuedAt: DateTime.utc(2026, 11, 24),
    );
    final repository = _InvoiceRepository(
      Future.value(
        _invoice(
          documentUrl: 'https://storage.example/signed/INV-100.pdf',
          adjustments: [adjustment],
        ),
      ),
    );
    Uri? opened;
    await tester.pumpWidget(
      _app(
        repository,
        open: (uri) async {
          opened = uri;
          return true;
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('CN-100'), findsOneWidget);
    await tester.tap(find.text(S.invoiceDownloadXml));
    await tester.pumpAndSettle();
    expect(opened?.path, '/signed/CN-100.xml');
    expect(repository.adjustmentIntents, ['download']);
    expect(repository.adjustmentArtifacts, ['xml']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('keeps the order receipt while no invoice exists', (
    tester,
  ) async {
    final repository = _InvoiceRepository(Future.value(null));
    await tester.pumpWidget(_app(repository));
    await tester.pumpAndSettle();

    expect(find.text('Order receipt remains visible'), findsOneWidget);
    expect(find.text(S.invoicePending), findsOneWidget);
    expect(find.text(S.downloadInvoice), findsNothing);
    expect(repository.calls, 1);
  });

  testWidgets('does not label pending or failed invoices as issued', (
    tester,
  ) async {
    for (final status in ['pending', 'failed']) {
      final repository = _InvoiceRepository(
        Future.value(_invoice(status: status, documentUrl: 'https://x.test/a')),
      );
      await tester.pumpWidget(_app(repository));
      await tester.pumpAndSettle();

      expect(find.text('INV-100'), findsNothing);
      expect(find.text(S.downloadInvoice), findsNothing);
      expect(
        find.text(status == 'failed' ? S.invoiceUnavailable : S.invoicePending),
        findsOneWidget,
      );
    }
  });

  testWidgets('shows issued invoice tax breakdown and opens only signed URL', (
    tester,
  ) async {
    final repository = _InvoiceRepository(
      Future.value(
        _invoice(
          snapshot: const {'taxable_total': 100, 'vat_total': 15},
          documentUrl: 'https://storage.example/signed/invoice.pdf?token=short',
        ),
      ),
    );
    Uri? opened;
    await tester.pumpWidget(
      _app(
        repository,
        open: (uri) async {
          opened = uri;
          return true;
        },
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('INV-100'), findsOneWidget);
    expect(find.text(S.taxableAmount), findsOneWidget);
    expect(find.text(S.vat), findsOneWidget);
    expect(find.text('100'), findsOneWidget);
    expect(find.text('15'), findsOneWidget);
    await tester.tap(find.text(S.downloadInvoice));
    await tester.pumpAndSettle();
    expect(opened?.scheme, 'https');
    expect(opened?.queryParameters['token'], 'short');
  });

  testWidgets(
    'issued invoice without a secure document has no download action',
    (tester) async {
      final repository = _InvoiceRepository(
        Future.value(
          _invoice(documentUrl: 'http://storage.example/public/invoice.pdf'),
        ),
      );
      await tester.pumpWidget(_app(repository));
      await tester.pumpAndSettle();

      expect(find.text('INV-100'), findsOneWidget);
      expect(find.text(S.invoiceDocumentUnavailable), findsOneWidget);
      expect(find.text(S.downloadInvoice), findsNothing);
    },
  );
}
