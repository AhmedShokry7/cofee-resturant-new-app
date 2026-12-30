import 'package:material_ui/material_ui.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/product_subscriptions/data/model/product_subscription.dart';
import 'package:new_coffee/features/product_subscriptions/data/repositories/product_subscription_repository.dart';
import 'package:new_coffee/shared/utils/formatters.dart';

class ProductSubscriptionEstimateCard extends StatefulWidget {
  const ProductSubscriptionEstimateCard({
    super.key,
    required this.subscription,
  });

  final ProductSubscription subscription;

  @override
  State<ProductSubscriptionEstimateCard> createState() =>
      _ProductSubscriptionEstimateCardState();
}

class _ProductSubscriptionEstimateCardState
    extends State<ProductSubscriptionEstimateCard> {
  late Future<Map<String, dynamic>> _estimate;

  @override
  void initState() {
    super.initState();
    _estimate = _load();
  }

  @override
  void didUpdateWidget(ProductSubscriptionEstimateCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.subscription.id != widget.subscription.id ||
        oldWidget.subscription.branchId != widget.subscription.branchId ||
        oldWidget.subscription.items != widget.subscription.items ||
        oldWidget.subscription.fulfillmentType !=
            widget.subscription.fulfillmentType ||
        oldWidget.subscription.deliveryAddressId !=
            widget.subscription.deliveryAddressId) {
      _estimate = _load();
    }
  }

  Future<Map<String, dynamic>> _load() async {
    final repository = ProductSubscriptionRepository();
    final catalog = await repository.catalog(widget.subscription.branchId);
    final byId = {
      for (final product in catalog) product['id'].toString(): product,
    };
    final unavailable = widget.subscription.items
        .where((item) => byId[item.productId]?['is_available'] != true)
        .toList(growable: false);
    if (unavailable.isNotEmpty) {
      return {'catalog': catalog, 'unavailable': unavailable};
    }
    try {
      final quote = await repository.quote(
        branchId: widget.subscription.branchId,
        items: widget.subscription.items
            .map(
              (item) => {
                'product_id': item.productId,
                'quantity': item.quantity,
                if (item.optionValueIds.isNotEmpty)
                  'selected_options': {'option_value_ids': item.optionValueIds},
              },
            )
            .toList(growable: false),
        fulfillmentType: widget.subscription.fulfillmentType,
        addressId: widget.subscription.deliveryAddressId,
      );
      return {'catalog': catalog, 'quote': quote};
    } catch (_) {
      return {'catalog': catalog, 'quote_error': true};
    }
  }

  double _amount(Map<String, dynamic> value, String key) =>
      (value[key] as num?)?.toDouble() ?? 0;

  Widget _line(String label, double amount, {bool strong = false}) {
    final style = strong
        ? Theme.of(context).textTheme.titleSmall
              ?.copyWith(fontWeight: AppFontWeights.bold)
        : Theme.of(context).textTheme.bodyMedium;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(Formatters.price(amount), style: style),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(AppIcons.wallet, color: AppColor.primaryColor),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    S.recurringEstimate,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            FutureBuilder<Map<String, dynamic>>(
              future: _estimate,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (!snapshot.hasData || snapshot.hasError) {
                  return Text(S.recurringPriceUnavailable);
                }
                final result = snapshot.data!;
                final unavailable = result['unavailable'];
                if (unavailable is List && unavailable.isNotEmpty) {
                  final items = unavailable
                      .whereType<ProductSubscriptionItem>();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final item in items)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                          child: Text(
                            '${_itemName(item)} · ${S.recurringProductUnavailable}',
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(color: AppColor.errorColor),
                          ),
                        ),
                      Text(S.recurringEstimateNote),
                    ],
                  );
                }
                final rawQuote = result['quote'];
                if (rawQuote is! Map) {
                  return Text(S.recurringPriceUnavailable);
                }
                final Map<String, dynamic> quote = Map<String, dynamic>.from(
                  rawQuote,
                );
                final rawLines = quote['items'];
                final quotedLines = rawLines is List
                    ? rawLines.whereType<Map>().toList()
                    : const <Map>[];
                final byId = {
                  for (final item in widget.subscription.items)
                    item.productId: item,
                };
                return Column(
                  children: [
                    for (final row in quotedLines)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.xxs,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${_itemName(byId[row['product_id']?.toString()])} × ${row['quantity']}',
                              ),
                            ),
                            Text(
                              Formatters.price(
                                (row['line_total'] as num?)?.toDouble() ?? 0,
                              ),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: AppSpacing.xs),
                    _line(S.recurringSubtotal, _amount(quote, 'subtotal')),
                    _line(S.recurringTax, _amount(quote, 'tax_total')),
                    if (_amount(quote, 'delivery_fee') > 0)
                      _line(S.delivery, _amount(quote, 'delivery_fee')),
                    const Divider(),
                    _line(
                      S.recurringEstimatedTotal,
                      _amount(quote, 'grand_total'),
                      strong: true,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        S.recurringEstimateNote,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  String _itemName(ProductSubscriptionItem? item) {
    if (item == null) return S.product;
    final arabic = AppLocale.instance.isArabic;
    return (arabic ? item.productNameAr : item.productNameEn) ??
        item.productNameAr ??
        item.productNameEn ??
        S.product;
  }
}
