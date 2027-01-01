import 'dart:async';

import 'package:new_coffee/shared/widgets/design_text.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr/qr.dart';
import 'package:file_saver/file_saver.dart';
import 'package:http/http.dart' as http;
import 'package:share_plus/share_plus.dart';

import 'package:new_coffee/core/constant/app_images.dart';
import 'package:new_coffee/core/feedback/app_toastification.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/checkout/data/model/order_model.dart';
import 'package:new_coffee/features/checkout/data/receipt_pdf_service.dart';
import 'package:new_coffee/features/checkout/presentation/manager/checkout/checkout_cubit.dart';
import 'package:new_coffee/features/checkout/presentation/views/widgets/animated_thermal_receipt.dart';
import 'package:new_coffee/features/home/presentation/manager/home/home_cubit.dart';
import 'package:new_coffee/features/main/presentation/views/main_page.dart';
import 'package:new_coffee/features/orders/data/repositories/order_repository.dart';
import 'package:new_coffee/shared/utils/formatters.dart';
import 'package:new_coffee/shared/widgets/empty_state.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';
import 'package:new_coffee/shared/widgets/price_label.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/shared/widgets/app_back_button.dart';

/// Ink on paper. A thermal strip is white in both app modes, so its text
/// keeps fixed paper ink colours instead of the flipping theme roles; only
/// accents (total, discounts) follow the mutable brand colour.
const _paperInk = AppColor.inkDefault;
const _paperMuted = AppColor.textSecondaryDefault;

class EReceiptPage extends StatelessWidget {
  const EReceiptPage({super.key});

  static const routeName = "eReceiptRoute";

  @override
  Widget build(BuildContext context) {
    final state = context.watch<CheckoutCubit>().state;
    final order = state.lastOrder;
    final ordersRepository = context.read<OrdersRepository>();
    final invoiceRepository = ordersRepository is OrderInvoiceRepository
        ? ordersRepository as OrderInvoiceRepository
        : null;
    // Checkout passes its verified payment result as the route argument.
    // Anything else (deep link, preview) leaves the status row off the paper
    // rather than guessing "paid".
    final routeArguments = ModalRoute.of(context)?.settings.arguments;
    final paymentConfirmed = routeArguments is bool ? routeArguments : null;

    return Scaffold(
      backgroundColor: AppColor.whiteColor,
      appBar: AppBar(
        leading: const AppBackButton(),
        title: DesignText(S.eReceipt, page: 'e_receipt', label: 'eReceipt'),
        actions: [
          if (order != null) ...[
            _ReceiptAppBarActions(
              order: order,
              invoiceRepository: invoiceRepository,
              paymentConfirmed: paymentConfirmed,
              paymentMethodLabel: state.selectedPaymentMethod?.label,
            ),
          ],
        ],
      ),
      body: order == null
          ? EmptyState(
              icon: AppIcons.receipt,
              title: S.noReceipt,
              subtitle: S.receiptHint,
            )
          : ListView(
              padding: AppLayout.pageBody,
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: AppColor.whiteColor,
                    borderRadius: BorderRadius.circular(AppRadius.r20),
                    border: Border.all(color: AppColor.borderDefault),
                    boxShadow: AppShadows.custom(
                      color: AppColor.blackDefault.withValues(alpha: 0.07),
                      blurRadius: AppSizes.px18,
                      offset: const Offset(0, AppSpacing.xs),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _InvoiceEnrichedReceipt(
                        order: order,
                        invoiceRepository: invoiceRepository,
                        paymentConfirmed: paymentConfirmed,
                        paymentMethodLabel: state.selectedPaymentMethod?.label,
                      ),
                    ],
                  ),
                ),
                SizedBox(height: AppSpacing.lg),
              ],
            ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.sm,
          ),
          child: CustomBtn(
            text: S.goToMain,
            leadingIcon: const Icon(AppIcons.home),
            height: AppSizes.px52,
            onPressed: () {
              unawaited(context.read<HomeCubit>().load(forceRefresh: true));
              Navigator.of(
                context,
              ).pushNamedAndRemoveUntil(MainPage.routeName, (route) => false);
            },
          ),
        ),
      ),
    );
  }
}

/// Reads the issued invoice (when the server has one) so the paper itself
/// can carry the invoice number, its status, the tax rows and a QR code —
/// but only ever what the authorized invoice lookup actually returned. While
/// this read is in flight or fails, the paper omits the invoice rows.
class _InvoiceEnrichedReceipt extends StatefulWidget {
  const _InvoiceEnrichedReceipt({
    required this.order,
    required this.invoiceRepository,
    required this.paymentConfirmed,
    required this.paymentMethodLabel,
  });

  final OrderModel order;
  final OrderInvoiceRepository? invoiceRepository;
  final bool? paymentConfirmed;
  final String? paymentMethodLabel;

  @override
  State<_InvoiceEnrichedReceipt> createState() =>
      _InvoiceEnrichedReceiptState();
}

class _InvoiceEnrichedReceiptState extends State<_InvoiceEnrichedReceipt> {
  Future<OrderInvoice?>? _invoiceFuture;
  String? _invoiceOrderId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final repository = widget.invoiceRepository;
    final orderId = widget.order.orderId;
    if (repository == null || orderId.isEmpty) return;
    if (_invoiceFuture != null && _invoiceOrderId == orderId) return;
    _invoiceOrderId = orderId;
    _invoiceFuture = repository.invoiceForOrder(orderId);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<OrderInvoice?>(
      future: _invoiceFuture,
      builder: (context, snapshot) {
        final invoice = snapshot.data;
        return AnimatedThermalReceipt(
          // One printing per order: rebuilding with invoice data arriving
          // changes the paper's height in place, never replays the feed.
          key: ValueKey('thermal-${widget.order.orderId}-${widget.order.date}'),
          child: _ThermalReceiptPaper(
            order: widget.order,
            invoice: invoice,
            paymentConfirmed: widget.paymentConfirmed,
            paymentMethodLabel: widget.paymentMethodLabel,
          ),
        );
      },
    );
  }
}

class _ThermalReceiptPaper extends StatelessWidget {
  const _ThermalReceiptPaper({
    required this.order,
    required this.invoice,
    required this.paymentConfirmed,
    required this.paymentMethodLabel,
  });

  final OrderModel order;

  /// The issued invoice when the lookup returned one; null while pending,
  /// absent, or failed — in which case the paper claims no invoice at all.
  final OrderInvoice? invoice;
  final bool? paymentConfirmed;
  final String? paymentMethodLabel;

  @override
  Widget build(BuildContext context) {
    // The price of the items before the promotion, so the receipt adds up.
    // Same arithmetic the previous receipt card used; nothing is recomputed
    // the server's way here.
    final itemsTotal = order.items.fold<double>(
      0,
      (sum, item) => sum + item.total,
    );
    final issued = invoice?.isIssued == true ? invoice : null;
    final officialQr = issued?.qrPayload;
    final qrData = officialQr ?? 'new-coffee-order:${order.id}';
    return Padding(
      padding: EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ExcludeSemantics(
            child: Center(
              child: Image.asset(
                AppImages.logo,
                height: AppSpacing.huge,
                fit: BoxFit.contain,
              ),
            ),
          ),
          SizedBox(height: AppSpacing.sm),
          Text(
            S.eReceipt,
            textAlign: TextAlign.center,
            style: AppFonts.semiBold18(context).copyWith(color: _paperInk),
          ),
          SizedBox(height: AppSpacing.xxs),
          Text(
            '#${S.compactOrderNumber(order.id)}',
            textAlign: TextAlign.center,
            textDirection: TextDirection.ltr,
            style: AppFonts.medium14(context).copyWith(
              color: _paperMuted,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          SizedBox(height: AppSpacing.xxs),
          Text(
            '${Formatters.date(order.date)}  ${_time(order.date)}',
            textAlign: TextAlign.center,
            textDirection: TextDirection.ltr,
            style: AppFonts.regular12(context).copyWith(
              color: _paperMuted,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          SizedBox(height: AppSpacing.md),
          const _DashedRule(),
          SizedBox(height: AppSpacing.sm),
          ...order.items.map(
            (item) => Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${item.quantity} × ${item.product.name}',
                          style: AppFonts.regular14(context)
                              .copyWith(color: _paperInk),
                        ),
                      ),
                      SizedBox(width: AppSpacing.sm),
                      PriceLabel(
                        amount: item.total,
                        style: AppFonts.medium14(context).copyWith(
                          color: _paperInk,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                        iconSize: 14,
                        iconColor: _paperInk,
                      ),
                    ],
                  ),
                  // Per-line coupon attribution, when the server could break
                  // the discount down. Only lines that actually got a share
                  // are shown, so a normal coupon costs no extra space.
                  if (order.discountLines.isNotEmpty) ...[
                    for (final line in order.discountLines)
                      if (line.productId == item.product.id &&
                          line.discount > 0)
                        Padding(
                          padding: EdgeInsetsDirectional.only(
                            top: AppSpacing.xxs,
                            start: AppSpacing.md,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                AppIcons.discount,
                                size: AppSpacing.md,
                                color: AppColor.primaryColor,
                              ),
                              SizedBox(width: AppSpacing.xs),
                              Expanded(
                                child: Text(
                                  S.lineDiscount,
                                  style: AppFonts.regular12(context)
                                      .copyWith(color: AppColor.primaryColor),
                                ),
                              ),
                              PriceLabel(
                                amount: line.discount,
                                prefix: '-',
                                style: AppFonts.regular12(context).copyWith(
                                  color: AppColor.primaryColor,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                                iconSize: 11,
                                iconColor: AppColor.primaryColor,
                              ),
                            ],
                          ),
                        ),
                  ],
                ],
              ),
            ),
          ),
          SizedBox(height: AppSpacing.sm),
          const _DashedRule(),
          SizedBox(height: AppSpacing.sm),
          if (order.productDiscount > 0) ...[
            // The price before the promotion and the promotion itself, so
            // the rows add up to the total the customer paid.
            _AmountRow(
              label: S.subtotal,
              amount: itemsTotal + order.productDiscount,
              ink: _paperInk,
            ),
            SizedBox(height: AppSpacing.xs),
            _AmountRow(
              label: S.productDiscount,
              amount: order.productDiscount,
              prefix: '-',
              ink: AppColor.primaryColor,
            ),
            SizedBox(height: AppSpacing.sm),
          ],
          if (order.deliveryFee > 0) ...[
            _AmountRow(
              label: S.deliveryFee,
              amount: order.deliveryFee,
              ink: _paperInk,
            ),
            SizedBox(height: AppSpacing.sm),
          ],
          if (issued != null && issued.taxableAmount != null) ...[
            _AmountRow(
              label: S.taxableAmount,
              amount: issued.taxableAmount!,
              ink: _paperMuted,
            ),
            SizedBox(height: AppSpacing.xs),
          ],
          if (issued != null && issued.vatAmount != null) ...[
            _AmountRow(
              label: S.vat,
              amount: issued.vatAmount!,
              ink: _paperMuted,
            ),
            SizedBox(height: AppSpacing.sm),
          ],
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                S.total,
                style: AppFonts.semiBold18(context).copyWith(color: _paperInk),
              ),
              PriceLabel(
                amount: order.total,
                style: AppFonts.semiBold18(context).copyWith(
                  color: AppColor.primaryColor,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
                iconSize: 18,
                iconColor: AppColor.primaryColor,
              ),
            ],
          ),
          if (order.pointsEarned > 0) ...[
            SizedBox(height: AppSpacing.xs),
            Text(
              S.loyaltyPointsEarned(order.pointsEarned),
              style: AppFonts.regular12(context)
                  .copyWith(color: AppColor.primaryColor),
            ),
          ],
          SizedBox(height: AppSpacing.md),
          const _DashedRule(),
          SizedBox(height: AppSpacing.sm),
          _MetaRow(
            label: S.fulfillmentMethod,
            value: order.isDelivery ? S.deliveryMethod : S.pickupMethod,
          ),
          if (order.isDelivery && order.deliveryZoneName != null)
            _MetaRow(label: S.deliveryZone, value: order.deliveryZoneName!),
          if (order.isDelivery && order.deliveryAddress != null)
            _MetaRow(label: S.shippingAddress, value: order.deliveryAddress!),
          if (paymentMethodLabel != null &&
              paymentMethodLabel!.trim().isNotEmpty)
            _MetaRow(label: S.paymentMethod, value: paymentMethodLabel!),
          if (paymentConfirmed != null)
            _MetaRow(
              label: S.paymentStatus,
              value: paymentConfirmed! ? S.paymentPaid : S.paymentAwaiting,
            ),
          if (issued != null) ...[
            _MetaRow(label: S.invoiceNumber, value: issued.invoiceNumber),
            _MetaRow(
              label: S.invoiceStatus,
              value: S.invoiceStateLabel(issued.status),
            ),
          ],
          SizedBox(height: AppSpacing.md),
          Text(
            S.thankYouPurchase,
            textAlign: TextAlign.center,
            style: AppFonts.regular12(context).copyWith(color: _paperMuted),
          ),
          SizedBox(height: AppSpacing.md),
          Center(
            child: CustomPaint(
              size: const Size.square(AppSizes.px100),
              painter: _InvoiceQrPainter(qrData),
              child: ExcludeSemantics(
                child: SizedBox.square(dimension: AppSizes.px100),
              ),
            ),
          ),
          SizedBox(height: AppSpacing.xs),
          Text(
            officialQr == null ? S.receiptQrCode : S.invoiceQrCode,
            textAlign: TextAlign.center,
            style: AppFonts.regular12(context).copyWith(color: _paperMuted),
          ),
          SizedBox(height: AppSpacing.sm),
        ],
      ),
    );
  }

  static String _time(DateTime value) {
    final local = value.toLocal();
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}

class _AmountRow extends StatelessWidget {
  const _AmountRow({
    required this.label,
    required this.amount,
    required this.ink,
    this.prefix = '',
  });

  final String label;
  final double amount;
  final String prefix;
  final Color ink;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Text(
        label,
        style: AppFonts.regular14(context).copyWith(color: _paperInk),
      ),
      PriceLabel(
        amount: amount,
        prefix: prefix,
        style: AppFonts.medium14(context).copyWith(
          color: ink,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
        iconSize: 14,
        iconColor: ink,
      ),
    ],
  );
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: AppSpacing.xs),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppFonts.regular12(context).copyWith(color: _paperMuted),
        ),
        SizedBox(width: AppSpacing.md),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: AppFonts.medium14(context).copyWith(color: _paperInk),
          ),
        ),
      ],
    ),
  );
}

/// The torn-paper separator: a dashed rule in faded ink.
class _DashedRule extends StatelessWidget {
  const _DashedRule();

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size.fromHeight(1),
    painter: _DashPainter(AppColor.blackDefault.withValues(alpha: 0.28)),
  );
}

class _DashPainter extends CustomPainter {
  const _DashPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (var x = 0.0; x < size.width; x += 7) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 4, 1), paint);
    }
  }

  @override
  bool shouldRepaint(_DashPainter oldDelegate) => oldDelegate.color != color;
}

/// QR for the issued invoice when the server supplied its official payload;
/// otherwise it encodes the printed order reference, never pretending to be a
/// tax verification code. Uses the already-bundled `qr` package.
class _InvoiceQrPainter extends CustomPainter {
  _InvoiceQrPainter(String data)
    : _image = QrImage(
        QrCode.fromData(data: data, errorCorrectLevel: QrErrorCorrectLevel.M),
      );

  final QrImage _image;

  @override
  void paint(Canvas canvas, Size size) {
    final moduleSize = size.width / (_image.moduleCount + 8);
    final quietZone = moduleSize * 4;
    final paint = Paint()..color = AppColor.blackDefault;
    for (var row = 0; row < _image.moduleCount; row++) {
      for (var column = 0; column < _image.moduleCount; column++) {
        if (_image.isDark(row, column)) {
          canvas.drawRect(
            Rect.fromLTWH(
              quietZone + column * moduleSize,
              quietZone + row * moduleSize,
              moduleSize,
              moduleSize,
            ),
            paint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _InvoiceQrPainter oldDelegate) =>
      oldDelegate._image != _image;
}

/// Copies a plain-text rendering of the same receipt to the clipboard —
/// the sharing route this app already supports (no share sheet plugin is
/// bundled), following the coupon-code copy pattern, refusal included.
class _ReceiptAppBarActions extends StatefulWidget {
  const _ReceiptAppBarActions({
    required this.order,
    required this.invoiceRepository,
    required this.paymentConfirmed,
    required this.paymentMethodLabel,
  });

  final OrderModel order;
  final OrderInvoiceRepository? invoiceRepository;
  final bool? paymentConfirmed;
  final String? paymentMethodLabel;

  @override
  State<_ReceiptAppBarActions> createState() => _ReceiptAppBarActionsState();
}

class _ReceiptAppBarActionsState extends State<_ReceiptAppBarActions> {
  final _pdfService = const ReceiptPdfService();
  bool _isBusy = false;

  Future<ReceiptPdfCopy> _createCopy() async {
    OrderInvoice? invoice;
    final repository = widget.invoiceRepository;
    if (repository != null && widget.order.orderId.isNotEmpty) {
      // A local receipt is still available when invoice lookup is temporarily
      // offline. It is labelled as a receipt and its QR contains only the
      // printed order reference.
      try {
        invoice = await repository.invoiceForOrder(widget.order.orderId);
      } catch (_) {
        invoice = null;
      }
    }
    return _pdfService.createCopy(
      order: widget.order,
      invoice: invoice,
      paymentMethod: widget.paymentMethodLabel,
      paymentConfirmed: widget.paymentConfirmed,
    );
  }

  String _fileName(bool isOfficialInvoice) {
    final id = widget.order.id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    return '${isOfficialInvoice ? 'invoice' : 'receipt'}_$id.pdf';
  }

  Future<void> _download() async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      final invoice = await _requestOfficialInvoice('download');
      if (invoice?.isIssued == true) {
        final uri = invoice!.secureDocumentUri;
        if (uri == null) throw StateError('secure_invoice_document_missing');
        final response = await http
            .get(uri)
            .timeout(const Duration(seconds: 30));
        if (response.statusCode != 200 || response.bodyBytes.isEmpty) {
          throw StateError('secure_invoice_download_failed');
        }
        if (!mounted) return;
        final savedPath = await FileSaver.instance.saveAs(
          name: _fileName(true).replaceFirst(RegExp(r'\.pdf$'), ''),
          bytes: response.bodyBytes,
          fileExtension: 'pdf',
          mimeType: MimeType.pdf,
          dialogTitle: S.downloadInvoice,
        );
        if (!mounted || savedPath == null) return;
        ScaffoldMessenger.of(context)
            .showAppToast(SnackBar(content: Text(S.invoicePdfSaved)));
        return;
      }
      final copy = await _createCopy();
      if (!mounted) return;
      final fileName = _fileName(copy.isOfficialInvoice);
      final savedPath = await FileSaver.instance.saveAs(
        name: fileName.replaceFirst(RegExp(r'\.pdf$'), ''),
        bytes: copy.bytes,
        fileExtension: 'pdf',
        mimeType: MimeType.pdf,
        dialogTitle: S.downloadInvoice,
      );
      if (!mounted || savedPath == null) return;
      ScaffoldMessenger.of(context).showAppToast(
        SnackBar(
          content: Text(
            copy.isOfficialInvoice ? S.invoicePdfSaved : S.receiptPdfSaved,
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showAppToast(SnackBar(content: Text(S.receiptPdfSaveFailed)));
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      CustomIconButton(
        tooltip: S.shareReceipt,
        onPressed: _isBusy ? null : () => unawaited(_share()),
        icon: const Icon(AppIcons.share),
        color: AppColor.primaryColor,
      ),
      CustomIconButton(
        tooltip: S.downloadInvoice,
        onPressed: _isBusy ? null : () => unawaited(_download()),
        icon: _isBusy
            ? SizedBox(
                width: AppSizes.px20,
                height: AppSizes.px20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColor.primaryColor,
                ),
              )
            : const Icon(AppIcons.download),
        color: AppColor.primaryColor,
      ),
    ],
  );

  Future<OrderInvoice?> _requestOfficialInvoice(String intent) async {
    final repository = widget.invoiceRepository;
    if (repository == null || widget.order.orderId.isEmpty) return null;
    try {
      return await repository.invoiceForOrder(
        widget.order.orderId,
        intent: intent,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _share() async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      final invoice = await _requestOfficialInvoice('share');
      if (invoice?.isIssued == true) {
        final uri = invoice!.secureDocumentUri;
        if (uri == null) throw StateError('secure_invoice_document_missing');
        if (!mounted) return;
        final renderBox = context.findRenderObject() as RenderBox?;
        final origin = renderBox == null
            ? null
            : renderBox.localToGlobal(Offset.zero) & renderBox.size;
        await SharePlus.instance.share(
          ShareParams(
            title: S.shareReceipt,
            text: S.orderNumber(widget.order.id),
            uri: uri,
            sharePositionOrigin: origin,
          ),
        );
        return;
      }
      final copy = await _createCopy();
      if (!mounted) return;
      final renderBox = context.findRenderObject() as RenderBox?;
      final origin = renderBox == null
          ? null
          : renderBox.localToGlobal(Offset.zero) & renderBox.size;
      await SharePlus.instance.share(
        ShareParams(
          title: S.shareReceipt,
          text: S.orderNumber(widget.order.id),
          files: [XFile.fromData(copy.bytes, mimeType: 'application/pdf')],
          fileNameOverrides: [_fileName(copy.isOfficialInvoice)],
          sharePositionOrigin: origin,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showAppToast(SnackBar(content: Text(S.receiptPdfShareFailed)));
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }
}
