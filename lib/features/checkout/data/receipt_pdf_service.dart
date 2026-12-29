import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/features/checkout/data/model/order_model.dart';
import 'package:new_coffee/features/orders/data/repositories/order_repository.dart';
import 'package:new_coffee/shared/utils/formatters.dart';

class ReceiptPdfCopy {
  const ReceiptPdfCopy({required this.bytes, required this.isOfficialInvoice});

  final Uint8List bytes;
  final bool isOfficialInvoice;
}

/// Uses the provider's exact, customer-authorized invoice PDF when one is
/// ready. Otherwise creates a local order-receipt copy, clearly distinct from
/// an official invoice and carrying an order-reference QR.
class ReceiptPdfService {
  const ReceiptPdfService();

  Future<ReceiptPdfCopy> createCopy({
    required OrderModel order,
    required OrderInvoice? invoice,
    required String? paymentMethod,
    required bool? paymentConfirmed,
  }) async {
    final documentUri = invoice?.secureDocumentUri;
    if (documentUri != null) {
      final response = await http
          .get(documentUri)
          .timeout(const Duration(seconds: 25));
      final bytes = response.bodyBytes;
      if (response.statusCode != 200 || !_isPdf(bytes)) {
        throw const FormatException('The invoice document could not be read.');
      }
      return ReceiptPdfCopy(bytes: bytes, isOfficialInvoice: true);
    }

    return ReceiptPdfCopy(
      bytes: await _buildReceipt(
        order: order,
        invoice: invoice,
        paymentMethod: paymentMethod,
        paymentConfirmed: paymentConfirmed,
      ),
      isOfficialInvoice: false,
    );
  }

  bool _isPdf(Uint8List bytes) =>
      bytes.length >= 5 &&
      ascii.decode(bytes.take(5).toList(), allowInvalid: true) == '%PDF-';

  Future<Uint8List> _buildReceipt({
    required OrderModel order,
    required OrderInvoice? invoice,
    required String? paymentMethod,
    required bool? paymentConfirmed,
  }) async {
    final regular = pw.Font.ttf(
      await rootBundle.load('assets/fonts/IBMPlexSansArabic-Regular.ttf'),
    );
    final semibold = pw.Font.ttf(
      await rootBundle.load('assets/fonts/IBMPlexSansArabic-SemiBold.ttf'),
    );
    final direction = AppLocale.instance.isArabic
        ? pw.TextDirection.rtl
        : pw.TextDirection.ltr;
    final officialQr = invoice?.qrPayload;
    final qrData = officialQr ?? 'new-coffee-order:${order.id}';
    final itemsTotal = order.items.fold<double>(
      0,
      (sum, item) => sum + item.total,
    );
    final document = pw.Document(
      theme: pw.ThemeData.withFont(base: regular, bold: semibold),
    );
    final primary = PdfColor.fromHex('#007F69');

    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(
          AppSpacing.xxl,
          AppSpacing.xxxl,
          AppSpacing.xxl,
          AppSpacing.xxl,
        ),
        build: (context) => [
          pw.Directionality(
            textDirection: direction,
            child: pw.Header(level: 0, text: S.eReceipt),
          ),
          pw.SizedBox(height: AppSpacing.sm),
          _text(S.orderNumber(order.id), direction),
          _text(Formatters.date(order.date), pw.TextDirection.ltr),
          if (invoice?.secureDocumentUri == null)
            _text(S.receiptCopyNotice, direction),
          pw.SizedBox(height: AppSpacing.lg),
          pw.Divider(color: PdfColors.grey400),
          pw.SizedBox(height: AppSpacing.sm),
          for (final item in order.items)
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: AppSpacing.px5),
              child: pw.Directionality(
                textDirection: direction,
                child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Expanded(
                      child: _text(
                        '${item.quantity} × ${item.product.name}',
                        direction,
                      ),
                    ),
                    pw.SizedBox(width: AppSpacing.md),
                    _text(Formatters.price(item.total), pw.TextDirection.ltr),
                  ],
                ),
              ),
            ),
          pw.SizedBox(height: AppSpacing.sm),
          pw.Divider(color: PdfColors.grey400),
          if (order.productDiscount > 0) ...[
            _amount(S.subtotal, itemsTotal + order.productDiscount, direction),
            _amount(S.productDiscount, -order.productDiscount, direction),
          ],
          if (order.deliveryFee > 0)
            _amount(S.deliveryFee, order.deliveryFee, direction),
          if (invoice?.isIssued == true && invoice?.taxableAmount != null)
            _amount(S.taxableAmount, invoice!.taxableAmount!, direction),
          if (invoice?.isIssued == true && invoice?.vatAmount != null)
            _amount(S.vat, invoice!.vatAmount!, direction),
          pw.SizedBox(height: AppSpacing.sm),
          pw.Container(height: 1.5, color: primary),
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(vertical: AppSpacing.px10),
            child: pw.Directionality(
              textDirection: direction,
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  _text(S.total, direction),
                  _text(Formatters.price(order.total), pw.TextDirection.ltr),
                ],
              ),
            ),
          ),
          pw.SizedBox(height: AppSpacing.px10),
          _detail(
            S.fulfillmentMethod,
            order.isDelivery ? S.deliveryMethod : S.pickupMethod,
            direction,
          ),
          if (paymentMethod != null && paymentMethod.trim().isNotEmpty)
            _detail(S.paymentMethod, paymentMethod, direction),
          if (paymentConfirmed != null)
            _detail(
              S.paymentStatus,
              paymentConfirmed ? S.paymentPaid : S.paymentAwaiting,
              direction,
            ),
          if (invoice?.isIssued == true)
            _detail(S.invoiceNumber, invoice!.invoiceNumber, direction),
          pw.SizedBox(height: AppSpacing.xl),
          pw.Center(
            child: pw.BarcodeWidget(
              barcode: pw.Barcode.qrCode(),
              data: qrData,
              width: 116,
              height: 116,
            ),
          ),
          pw.SizedBox(height: AppSpacing.sm),
          pw.Center(
            child: _text(
              officialQr == null ? S.receiptQrCode : S.invoiceQrCode,
              direction,
            ),
          ),
        ],
      ),
    );
    return document.save();
  }

  pw.Widget _text(String value, pw.TextDirection direction) =>
      pw.Text(value, textDirection: direction);

  pw.Widget _amount(String label, double amount, pw.TextDirection direction) =>
      pw.Padding(
        padding: const pw.EdgeInsets.only(top: AppSpacing.px5),
        child: pw.Directionality(
          textDirection: direction,
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              _text(label, direction),
              _text(Formatters.price(amount), pw.TextDirection.ltr),
            ],
          ),
        ),
      );

  pw.Widget _detail(String label, String value, pw.TextDirection direction) =>
      pw.Padding(
        padding: const pw.EdgeInsets.only(top: AppSpacing.px5),
        child: pw.Directionality(
          textDirection: direction,
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              _text(label, direction),
              pw.SizedBox(width: AppSpacing.md),
              pw.Expanded(
                child: pw.Text(
                  value,
                  textAlign: direction == pw.TextDirection.rtl
                      ? pw.TextAlign.left
                      : pw.TextAlign.right,
                  textDirection: direction,
                ),
              ),
            ],
          ),
        ),
      );
}
