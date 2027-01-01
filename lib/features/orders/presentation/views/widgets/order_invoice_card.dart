import 'package:new_coffee/core/feedback/app_toastification.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/checkout/data/model/order_model.dart';
import 'package:new_coffee/features/orders/data/repositories/order_repository.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';
import 'package:new_coffee/shared/widgets/price_label.dart';

typedef InvoiceDocumentOpener = Future<bool> Function(Uri uri);

/// Shows the state of a customer's issued invoice and opens its short-lived
/// signed document URL when the server provides one.
///
/// The receipt surrounding this card is independent of invoice issuance, so a
/// missing or pending invoice never hides the customer's order details.
class OrderInvoiceCard extends StatefulWidget {
  const OrderInvoiceCard({
    super.key,
    required this.orderId,
    required this.repository,
    this.currentOrder,
    this.openDocument,
    this.embedded = false,
  });

  final String orderId;
  final OrderInvoiceRepository repository;
  final OrderModel? currentOrder;
  final InvoiceDocumentOpener? openDocument;
  final bool embedded;

  @override
  State<OrderInvoiceCard> createState() => _OrderInvoiceCardState();
}

class _OrderInvoiceCardState extends State<OrderInvoiceCard> {
  late Future<OrderInvoice?> _invoiceFuture;

  @override
  void initState() {
    super.initState();
    _invoiceFuture = widget.repository.invoiceForOrder(widget.orderId);
  }

  @override
  void didUpdateWidget(covariant OrderInvoiceCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.orderId != widget.orderId ||
        oldWidget.repository != widget.repository) {
      _invoiceFuture = widget.repository.invoiceForOrder(widget.orderId);
    }
  }

  Future<bool> _open(Uri uri) => (widget.openDocument ?? _launchInvoice)(uri);

  Future<bool> _launchInvoice(Uri uri) =>
      launchUrl(uri, mode: LaunchMode.externalApplication);

  Future<void> _openAuthorizedDocument(
    String intent, {
    bool xml = false,
  }) async {
    OrderInvoice? invoice;
    try {
      invoice = await widget.repository.invoiceForOrder(
        widget.orderId,
        intent: intent,
        artifact: xml ? 'xml' : 'pdfa3_xml',
      );
    } catch (_) {
      // Authorization and archive errors use the same recoverable UI.
    }
    if (!mounted) return;
    final uri = xml
        ? invoice?.secureXmlDocumentUri
        : invoice?.secureDocumentUri;
    if (invoice != null) {
      setState(() {
        _invoiceFuture = Future.value(invoice);
      });
    }
    if (invoice == null || uri == null) {
      ScaffoldMessenger.of(context)
          .showAppToast(SnackBar(content: Text(S.invoiceDownloadFailed)));
      return;
    }
    var opened = false;
    try {
      opened = await _open(uri);
    } catch (_) {
      // Platform launch failures use the same recoverable UI as a refusal.
    }
    if (!mounted || opened) return;
    ScaffoldMessenger.of(context)
        .showAppToast(SnackBar(content: Text(S.invoiceDownloadFailed)));
  }

  Future<void> _shareAuthorizedInvoice() async {
    OrderInvoice? invoice;
    try {
      invoice = await widget.repository.invoiceForOrder(
        widget.orderId,
        intent: 'share',
        artifact: 'pdfa3_xml',
      );
    } catch (_) {
      // Keep the issued invoice visible when the archive is unavailable.
    }
    if (!mounted) return;
    final uri = invoice?.secureDocumentUri;
    if (invoice != null) {
      setState(() {
        _invoiceFuture = Future.value(invoice);
      });
    }
    if (invoice == null || uri == null) {
      ScaffoldMessenger.of(context)
          .showAppToast(SnackBar(content: Text(S.invoiceDownloadFailed)));
      return;
    }
    await SharePlus.instance.share(
      ShareParams(
        uri: uri,
        title: S.invoiceNumber,
        text: invoice.invoiceNumber,
      ),
    );
  }

  Future<void> _openAdjustmentDocument(
    OrderInvoice invoice,
    OrderInvoiceAdjustment adjustment, {
    required String intent,
    String artifact = 'pdfa3',
  }) async {
    OrderInvoiceAdjustment? refreshed;
    try {
      refreshed = await widget.repository.invoiceAdjustmentDocument(
        adjustment,
        intent: intent,
        artifact: artifact,
      );
    } catch (_) {
      // Archive and authorization failures stay local to this note action.
    }
    if (!mounted) return;
    if (refreshed != null) {
      final updated = [
        for (final item in invoice.adjustments)
          if (item.adjustmentId == refreshed.adjustmentId) refreshed else item,
      ];
      setState(() {
        _invoiceFuture = Future.value(invoice.withAdjustments(updated));
      });
    }
    final uri = artifact == 'xml'
        ? refreshed?.secureXmlDocumentUri
        : refreshed?.secureDocumentUri;
    if (uri == null) {
      ScaffoldMessenger.of(context)
          .showAppToast(SnackBar(content: Text(S.invoiceDownloadFailed)));
      return;
    }
    if (intent == 'share') {
      await SharePlus.instance.share(
        ShareParams(
          uri: uri,
          title: adjustment.adjustmentNumber,
          text: adjustment.adjustmentNumber,
        ),
      );
      return;
    }
    var opened = false;
    try {
      opened = await _open(uri);
    } catch (_) {
      // A platform viewer refusal is reported below.
    }
    if (!mounted || opened) return;
    ScaffoldMessenger.of(context)
        .showAppToast(SnackBar(content: Text(S.invoiceDownloadFailed)));
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<OrderInvoice?>(
      future: _invoiceFuture,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _InvoicePanel(
            message: S.invoiceLoadFailed,
            embedded: widget.embedded,
            action: CustomTextButton(
              onPressed: () => setState(() {
                _invoiceFuture = widget.repository.invoiceForOrder(
                  widget.orderId,
                );
              }),
              child: Text(S.retry),
            ),
          );
        }
        if (snapshot.connectionState != ConnectionState.done ||
            !snapshot.hasData ||
            snapshot.data == null) {
          return _InvoicePanel(
            message: S.invoicePending,
            embedded: widget.embedded,
          );
        }

        final invoice = snapshot.data!;
        if (!invoice.isIssued) {
          final failed = const {
            'failed',
            'rejected',
            'cancelled',
          }.contains(invoice.status.trim().toLowerCase());
          return _InvoicePanel(
            message: failed ? S.invoiceUnavailable : S.invoicePending,
            embedded: widget.embedded,
          );
        }

        final currentOrder = widget.currentOrder?.withInvoiceBreakdown(
          invoiceNumber: invoice.invoiceNumber,
          taxableAmount: invoice.taxableAmount,
          vatAmount: invoice.vatAmount,
          taxRate: invoice.taxRate,
          taxIncluded: invoice.taxIncluded,
        );
        final uri = invoice.secureDocumentUri;
        return _InvoicePanel(
          embedded: widget.embedded,
          title: S.invoiceNumber,
          value: currentOrder?.invoiceNumber ?? invoice.invoiceNumber,
          message: uri == null ? S.invoiceDocumentUnavailable : null,
          details: [
            Text('${S.invoiceStatus}: ${S.invoiceStateLabel(invoice.status)}'),
            Text(
              '${S.invoiceDocumentStatus}: ${S.invoiceStateLabel(invoice.documentStatus)}',
            ),
            if (invoice.issuedAt != null)
              Text(
                '${S.invoiceIssueDate}: ${invoice.issuedAt!.toLocal().toIso8601String().replaceFirst('T', ' ').substring(0, 16)}',
              ),
            if ((currentOrder?.taxableAmount ?? invoice.taxableAmount) != null)
              _InvoiceAmount(
                label: S.taxableAmount,
                amount: currentOrder?.taxableAmount ?? invoice.taxableAmount!,
              ),
            if ((currentOrder?.vatAmount ?? invoice.vatAmount) != null)
              _InvoiceAmount(
                label: S.vat,
                amount: currentOrder?.vatAmount ?? invoice.vatAmount!,
              ),
            if (invoice.deliveryHistory.isNotEmpty) ...[
              Text(S.invoiceDeliveryHistory),
              for (final event in invoice.deliveryHistory.take(3))
                Text(_deliveryEventLabel(event)),
            ],
            if (invoice.adjustments.isNotEmpty) ...[
              Text(S.invoiceAdjustments),
              for (final adjustment in invoice.adjustments) ...[
                Text(
                  '${_adjustmentLabel(adjustment.documentType)} · ${adjustment.adjustmentNumber} · ${adjustment.amount.toStringAsFixed(2)} ${adjustment.currencyCode}',
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    CustomTextButton(
                      onPressed: () => _openAdjustmentDocument(
                        invoice,
                        adjustment,
                        intent: 'view',
                      ),
                      child: Text(S.viewInvoiceDocument),
                    ),
                    CustomTextButton(
                      onPressed: () => _openAdjustmentDocument(
                        invoice,
                        adjustment,
                        intent: 'download',
                      ),
                      child: Text(S.downloadInvoice),
                    ),
                    CustomTextButton(
                      onPressed: () => _openAdjustmentDocument(
                        invoice,
                        adjustment,
                        intent: 'share',
                      ),
                      child: Text(S.shareReceipt),
                    ),
                    CustomTextButton(
                      onPressed: () => _openAdjustmentDocument(
                        invoice,
                        adjustment,
                        intent: 'print',
                      ),
                      child: Text(S.invoicePrint),
                    ),
                    CustomTextButton(
                      onPressed: () => _openAdjustmentDocument(
                        invoice,
                        adjustment,
                        intent: 'download',
                        artifact: 'xml',
                      ),
                      child: Text(S.invoiceDownloadXml),
                    ),
                  ],
                ),
                if (adjustment.deliveryHistory.isNotEmpty)
                  for (final event in adjustment.deliveryHistory.take(2))
                    Text(_deliveryEventLabel(event)),
              ],
            ],
          ],
          action: uri == null
              ? CustomTextButton(
                  onPressed: () => setState(() {
                    _invoiceFuture = widget.repository.invoiceForOrder(
                      widget.orderId,
                    );
                  }),
                  child: Text(S.retry),
                )
              : Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    CustomTextButton(
                      onPressed: () => _openAuthorizedDocument('view'),
                      child: Text(S.viewInvoiceDocument),
                    ),
                    CustomBtn(
                      text: S.downloadInvoice,
                      onPressed: () => _openAuthorizedDocument('download'),
                      variant: widget.embedded
                          ? BtnVariant.outlined
                          : BtnVariant.primary,
                    ),
                    CustomTextButton(
                      onPressed: () => _openAuthorizedDocument('print'),
                      child: Text(S.invoicePrint),
                    ),
                    CustomTextButton(
                      onPressed: _shareAuthorizedInvoice,
                      child: Text(S.shareReceipt),
                    ),
                    if (invoice.secureXmlDocumentUri != null)
                      CustomTextButton(
                        onPressed: () =>
                            _openAuthorizedDocument('download', xml: true),
                        child: Text(S.invoiceDownloadXml),
                      ),
                  ],
                ),
        );
      },
    );
  }

  String _deliveryEventLabel(Map<String, dynamic> event) {
    final intent = switch (event['intent']) {
      'download' => S.invoiceDeliveryDownload,
      'share' => S.invoiceDeliveryShare,
      'print' => S.invoiceDeliveryPrint,
      _ => S.invoiceDeliveryView,
    };
    final date = DateTime.tryParse('${event['created_at'] ?? ''}');
    final timestamp = date == null
        ? ''
        : date
              .toLocal()
              .toIso8601String()
              .replaceFirst('T', ' ')
              .substring(0, 16);
    return '$intent · ${S.invoiceDeliveryAuthorized}${timestamp.isEmpty ? '' : ' · $timestamp'}';
  }

  String _adjustmentLabel(String value) => switch (value.toLowerCase()) {
    'credit_note' || 'credit' => S.invoiceCreditNote,
    'debit_note' || 'debit' => S.invoiceDebitNote,
    _ => value,
  };
}

class _InvoicePanel extends StatelessWidget {
  const _InvoicePanel({
    this.title,
    this.value,
    this.message,
    this.details = const [],
    this.action,
    this.embedded = false,
  });

  final String? title;
  final String? value;
  final String? message;
  final List<Widget> details;
  final Widget? action;
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: embedded ? EdgeInsets.zero : EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: embedded ? AppColor.transparent : AppColor.cardSurface,
        borderRadius: BorderRadius.circular(AppRadius.r16),
        border: embedded ? null : Border.all(color: AppColor.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null && value != null) ...[
            Text(title!, style: AppFonts.regular12(context)),
            SizedBox(height: AppSpacing.xs),
            Text(value!, style: AppFonts.semiBold16(context)),
            SizedBox(height: AppSpacing.sm),
          ],
          for (final detail in details) detail,
          if (message != null)
            Text(
              message!,
              style: AppFonts.regular14(context)
                  .copyWith(color: AppColor.greyColor),
            ),
          if (action != null) ...[
            if (details.isNotEmpty || message != null)
              SizedBox(height: AppSpacing.sm),
            action!,
          ],
        ],
      ),
    );
  }
}

class _InvoiceAmount extends StatelessWidget {
  const _InvoiceAmount({required this.label, required this.amount});

  final String label;
  final double amount;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: AppSpacing.xs),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: AppFonts.regular14(context)),
        PriceLabel(
          amount: amount,
          style: AppFonts.medium14(context),
          iconSize: 14,
        ),
      ],
    ),
  );
}
