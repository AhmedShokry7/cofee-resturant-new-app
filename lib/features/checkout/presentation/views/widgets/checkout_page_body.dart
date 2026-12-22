import 'package:new_coffee/core/feedback/app_toastification.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'dart:async';

import 'package:new_coffee/core/navigation/app_route_observer.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/motion_tokens.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/branch/presentation/views/widgets/branch_selector.dart';
import 'package:new_coffee/features/cart/presentation/manager/cart/cart_cubit.dart';
import 'package:new_coffee/features/checkout/presentation/manager/checkout/checkout_cubit.dart';
import 'package:new_coffee/features/checkout/presentation/views/widgets/delivery_fulfillment_section.dart';
import 'package:new_coffee/features/checkout/presentation/views/widgets/order_item_card.dart';
import 'package:new_coffee/features/checkout/presentation/views/widgets/shipping_address_section.dart';
import 'package:new_coffee/features/checkout/presentation/views/widgets/promo_code_field.dart';
import 'package:new_coffee/features/checkout/presentation/views/widgets/coupon_breakdown.dart';
import 'package:new_coffee/shared/widgets/labeled_value_row.dart';
import 'package:new_coffee/shared/utils/formatters.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/features/main/presentation/views/main_page.dart';
import 'package:new_coffee/shared/widgets/empty_state.dart';
import 'package:new_coffee/features/design/data/model/published_design.dart';
import 'package:new_coffee/features/design/presentation/manager/design/design_cubit.dart';
import 'package:new_coffee/shared/utils/optional_provider.dart';

class CheckoutPageBody extends StatefulWidget {
  const CheckoutPageBody({super.key});

  @override
  State<CheckoutPageBody> createState() => _CheckoutPageBodyState();
}

class _CheckoutPageBodyState extends State<CheckoutPageBody> {
  StreamSubscription<CartState>? _cartSubscription;
  StreamSubscription<CheckoutState>? _checkoutSubscription;
  bool _quoteScheduled = false;
  bool _routeWasCovered = false;
  String? _lastCheckoutQuoteInputs;

  bool get _isCurrentRoute => ModalRoute.of(context)?.isCurrent ?? true;

  String _quoteInputs(CheckoutState state) =>
      '${state.fulfillment.value}|'
      '${state.selectedDeliveryZone?.id ?? ''}|'
      '${state.selectedDeliveryZone?.deliveryFee ?? ''}|'
      '${state.selectedDeliveryZone?.minOrderAmount ?? ''}|'
      '${state.selectedDeliveryZone?.feeMethod.wireValue ?? ''}|'
      '${state.selectedDeliveryZone?.distanceKm ?? ''}|'
      '${state.selectedDeliveryZone?.freeDeliveryOver ?? ''}|'
      '${state.selectedAddress?.id ?? ''}|'
      '${state.selectedAddress?.latitude ?? ''}|'
      '${state.selectedAddress?.longitude ?? ''}|'
      '${state.appliedCoupon?.coupon.code ?? ''}|'
      '${state.demoModeAuthorized}';

  @override
  void initState() {
    super.initState();
    AppRouteObserver.instance.currentRouteName.addListener(_routeChanged);
  }

  void _routeChanged() {
    final isCurrentRoute = _isCurrentRoute;
    if (isCurrentRoute && _routeWasCovered) {
      _scheduleQuote(forceRetry: true);
    }
    _routeWasCovered = !isCurrentRoute;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_cartSubscription != null) return;
    final cart = context.read<CartCubit>();
    final checkout = context.read<CheckoutCubit>();
    _lastCheckoutQuoteInputs = _quoteInputs(checkout.state);
    _cartSubscription = cart.stream.listen((state) => _scheduleQuote());
    // Watch only quote inputs. Listening to the cubit's full state also
    // observed quoteLoading/quoteResult, feeding each quote response back into
    // another quote attempt while the cart was synchronizing.
    _checkoutSubscription = checkout.stream.listen((state) {
      final inputs = _quoteInputs(state);
      if (inputs == _lastCheckoutQuoteInputs) return;
      _lastCheckoutQuoteInputs = inputs;
      _scheduleQuote();
    });
    _scheduleQuote(forceRetry: checkout.state.quoteError != null);
  }

  void _scheduleQuote({bool forceRetry = false}) {
    if (_quoteScheduled || !mounted || !_isCurrentRoute) return;
    _quoteScheduled = true;
    scheduleMicrotask(() {
      _quoteScheduled = false;
      if (!mounted || !_isCurrentRoute) return;
      final checkout = context.read<CheckoutCubit>();
      checkout.refreshCheckoutQuote(
        context.read<CartCubit>().state.items,
        // Only opening/re-entering the route retries a failed quote by itself.
        // Cart error emissions can otherwise start an endless sync/quote loop;
        // the bottom Retry button remains the explicit recovery path.
        forceRetry: forceRetry,
      );
    });
  }

  @override
  void dispose() {
    _cartSubscription?.cancel();
    _checkoutSubscription?.cancel();
    AppRouteObserver.instance.currentRouteName.removeListener(_routeChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final modern =
        context.maybeRead<DesignCubit>()?.state.theme.presetForScreen(
          'checkout',
        ) ==
        DesignPreset.modern;
    return BlocBuilder<CartCubit, CartState>(
      builder: (context, cart) {
        if (cart.items.isEmpty) {
          if (cart.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (cart.error != null) {
            return EmptyState(
              icon: AppIcons.cart,
              title: cart.errorCopy!,
              actionLabel: S.retry,
              onAction: () => context.read<CartCubit>().load(),
            );
          }
          return EmptyState(
            icon: AppIcons.cart,
            title: S.cartEmpty,
            subtitle: S.cartEmptyHint,
            actionLabel: S.browseMenu,
            onAction: () => Navigator.of(context).pushNamedAndRemoveUntil(
              MainPage.routeName,
              (_) => false,
              arguments: 'categories',
            ),
          );
        }

        return BlocBuilder<CheckoutCubit, CheckoutState>(
          buildWhen: (previous, current) =>
              previous.demoModeAuthorized != current.demoModeAuthorized,
          builder: (context, checkout) => ListView(
            padding: AppLayout.pageBody,
            children: [
              if (checkout.demoModeAuthorized)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Text(
                      S.demoModeNotice,
                      style: AppFonts.medium14(context)
                          .copyWith(color: AppColor.primaryColor),
                    ),
                  ),
                ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      S.pickupBranch,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppFonts.semiBold16(context),
                    ),
                  ),
                  const BranchSelector(),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              const _PickupSchedulePicker(),
              SizedBox(height: AppSpacing.lg),
              const Divider(),
              SizedBox(height: AppSpacing.lg),
              const DeliveryFulfillmentSection(),
              const _DeliveryAddressSection(),
              SizedBox(height: AppSpacing.lg),
              Text(S.orderList, style: AppFonts.semiBold16(context)),
              SizedBox(height: AppSpacing.md),
              Column(
                children: cart.items
                    .map(
                      (item) => OrderItemCard(
                        product: item.product,
                        quantity: item.quantity,
                        note: item.note,
                        unitPrice: item.unitPrice,
                      ),
                    )
                    .toList(),
              ),
              SizedBox(height: AppSpacing.md),
              const _CouponSection(),
              SizedBox(height: AppSpacing.md),
              if (modern)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(
                              AppIcons.receipt,
                              color: AppColor.primaryColor,
                            ),
                            SizedBox(width: AppSpacing.sm),
                            Text(
                              S.checkoutOrderSummary,
                              style: AppFonts.semiBold16(context),
                            ),
                          ],
                        ),
                        SizedBox(height: AppSpacing.md),
                        const Divider(),
                        SizedBox(height: AppSpacing.sm),
                        const _OrderSummary(),
                      ],
                    ),
                  ),
                )
              else
                const _OrderSummary(),
            ],
          ),
        );
      },
    );
  }
}

/// A saved delivery address should only appear when delivery is the active
/// fulfillment choice. Showing it during branch pickup makes the zero delivery
/// fee look like a failed distance calculation.
class _DeliveryAddressSection extends StatelessWidget {
  const _DeliveryAddressSection();

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<CheckoutCubit, CheckoutState>(
        buildWhen: (previous, current) =>
            previous.fulfillment != current.fulfillment,
        builder: (context, state) {
          if (!state.fulfillment.isDelivery) return const SizedBox.shrink();
          return Column(
            children: [
              SizedBox(height: AppSpacing.lg),
              const Divider(),
              SizedBox(height: AppSpacing.lg),
              const ShippingAddressSection(),
              SizedBox(height: AppSpacing.lg),
              const Divider(),
            ],
          );
        },
      );
}

class _CouponSection extends StatefulWidget {
  const _CouponSection();

  @override
  State<_CouponSection> createState() => _CouponSectionState();
}

class _CouponSectionState extends State<_CouponSection> {
  final _promoController = TextEditingController();

  @override
  void dispose() {
    _promoController.dispose();
    super.dispose();
  }

  Future<void> _apply() async {
    FocusScope.of(context).unfocus();
    final checkout = context.read<CheckoutCubit>();
    if (checkout.state.isApplyingCoupon) return;
    final cart = context.read<CartCubit>();
    final applied = await checkout.applyCoupon(
      _promoController.text,
      items: cart.state.items,
    );
    if (!mounted) return;
    // A newer coupon request, cart edit or explicit removal can supersede this
    // operation. Those are cancellations, not failed coupon attempts.
    if (!applied && checkout.state.couponErrorCopy == null) {
      return;
    }
    final message = applied
        ? S.couponApplied
        : checkout.state.couponErrorCopy ??
              (_promoController.text.trim().isEmpty
                  ? S.invalidCouponCode
                  : S.couponCheckFailed);
    ScaffoldMessenger.of(context)
        .showAppToast(SnackBar(content: Text(message)));
    if (applied) _promoController.clear();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CheckoutCubit, CheckoutState>(
      builder: (context, state) {
        if (state.appliedCoupon == null) {
          return PromoCodeField(
            controller: _promoController,
            onApply: _apply,
            isApplying: state.isApplyingCoupon,
            error: state.couponErrorCopy,
            onClear: () => context.read<CheckoutCubit>().removeCoupon(),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _AppliedCouponRow(
              code: state.appliedCoupon!.coupon.code,
              scopeLabel: state.appliedCoupon!.coupon.isScoped
                  ? state.appliedCoupon!.coupon.scopeLabel
                  : '',
              onRemove: () => context.read<CheckoutCubit>().removeCoupon(),
            ),
            CouponBreakdown(coupon: state.appliedCoupon!),
          ],
        );
      },
    );
  }
}

class _AppliedCouponRow extends StatelessWidget {
  const _AppliedCouponRow({
    required this.code,
    required this.onRemove,
    this.scopeLabel = '',
  });

  final String code;
  final VoidCallback onRemove;
  final String scopeLabel;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppColor.primaryColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              code,
              style: AppFonts.medium14(context)
                  .copyWith(color: AppColor.primaryColor),
            ),
          ),
          GestureDetector(
            onTap: onRemove,
            child: Icon(
              AppIcons.close,
              size: AppSizes.px20,
              color: AppColor.primaryColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _PickupSchedulePicker extends StatefulWidget {
  const _PickupSchedulePicker();
  @override
  State<_PickupSchedulePicker> createState() => _PickupSchedulePickerState();
}

class _PickupSchedulePickerState extends State<_PickupSchedulePicker> {
  DateTime day = DateUtils.dateOnly(DateTime.now());
  bool showSlots = false;
  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<CheckoutCubit, CheckoutState>(
    builder: (context, state) {
      if (state.fulfillment != FulfillmentType.pickup) {
        return const SizedBox.shrink();
      }
      final cubit = context.read<CheckoutCubit>();
      return Card(
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(S.pickupMethod, style: AppFonts.semiBold16(context)),
              Row(
                children: [
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                      child: _PickupTimingOption(
                        label: S.pickupImmediate,
                        selected: !showSlots,
                        onTap: () {
                          setState(() => showSlots = false);
                          cubit.setScheduledPickup(null);
                        },
                      ),
                    ),
                  ),
                  SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                      child: _PickupTimingOption(
                        label: S.pickupSchedule,
                        selected: showSlots,
                        onTap: () async {
                          setState(() => showSlots = true);
                          cubit.enablePickupScheduling();
                          await cubit.loadPickupDays();
                          if (!context.mounted) return;
                          if (cubit.state.pickupAvailableDays.isNotEmpty) {
                            setState(
                              () => day = cubit.state.pickupAvailableDays.first,
                            );
                          }
                        },
                      ),
                    ),
                  ),
                ],
              ),
              if (showSlots) ...[
                if (state.pickupDaysLoading)
                  const LinearProgressIndicator()
                else if (state.pickupDaysLoadFailed) ...[
                  Text(S.pickupDaysLoadFailed),
                  CustomTextButton(
                    onPressed: cubit.loadPickupDays,
                    child: Text(S.retry),
                  ),
                ] else if (state.pickupAvailableDays.isEmpty)
                  Text(S.pickupNoDays)
                else
                  Wrap(
                    spacing: AppSpacing.xs,
                    children: [
                      for (final availableDay in state.pickupAvailableDays)
                        ChoiceChip(
                          label: Text(
                            MaterialLocalizations.of(context)
                                .formatShortDate(availableDay),
                          ),
                          selected: DateUtils.isSameDay(day, availableDay),
                          onSelected: (_) async {
                            setState(() => day = availableDay);
                            await cubit.loadPickupSlots(availableDay);
                          },
                        ),
                    ],
                  ),
                if (state.pickupSlotsLoading)
                  const LinearProgressIndicator()
                else if (state.pickupSlotsLoadFailed) ...[
                  Text(S.pickupDaysLoadFailed),
                  CustomTextButton(
                    onPressed: () => cubit.loadPickupSlots(day),
                    child: Text(S.retry),
                  ),
                ] else if (state.pickupSlots.isEmpty &&
                    state.pickupAvailableDays.isNotEmpty)
                  Text(S.pickupNoSlots)
                else
                  Wrap(
                    spacing: AppSpacing.xs,
                    children: [
                      for (final slot in state.pickupSlots)
                        ChoiceChip(
                          label: Text(
                            TimeOfDay.fromDateTime(slot).format(context),
                          ),
                          selected:
                              state.scheduledPickup?.isAtSameMomentAs(slot) ??
                              false,
                          onSelected: (_) => cubit.setScheduledPickup(slot),
                        ),
                    ],
                  ),
                if (!state.pickupSlotsLoadFailed &&
                    state.pickupAvailableDays.isNotEmpty &&
                    state.pickupSlots.isEmpty)
                  CustomTextButton(
                    onPressed: () => cubit.loadPickupSlots(day),
                    child: Text(S.retry),
                  ),
              ],
            ],
          ),
        ),
      );
    },
  );
}

class _OrderSummary extends StatelessWidget {
  const _OrderSummary();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CartCubit, CartState>(
      builder: (context, cart) {
        return BlocBuilder<CheckoutCubit, CheckoutState>(
          builder: (context, checkout) {
            final cubit = context.read<CheckoutCubit>();
            final summary = cubit.summary(cart.total, cart.items);
            final total = summary.total;
            final quoteCurrent = cubit.hasCurrentQuote(cart.items);
            final freeThreshold =
                checkout.selectedDeliveryZone?.freeDeliveryOver;
            final deliveryIsFreeByThreshold =
                checkout.fulfillment.isDelivery &&
                summary.deliveryFee == 0 &&
                freeThreshold != null &&
                summary.subtotal >= freeThreshold;
            if (!quoteCurrent || !summary.isAuthoritative) {
              final quoteError = checkout.quoteErrorCopy;
              final showRetry =
                  checkout.quoteError != null &&
                  checkout.quoteErrorReason == null &&
                  !checkout.quoteLoading;
              final deliveryFeeKnown =
                  !checkout.fulfillment.isDelivery ||
                  (!checkout.deliveryZonesLoading &&
                      !checkout.isResolvingZone &&
                      checkout.selectedDeliveryZone != null);
              return Column(
                children: [
                  if (summary.productDiscount > 0) ...[
                    LabeledValueRow(
                      label: S.subtotal,
                      priceValue: summary.subtotal + summary.productDiscount,
                    ),
                    LabeledValueRow(
                      label: S.productDiscount,
                      priceValue: summary.productDiscount,
                      pricePrefix: '-',
                      emphasized: true,
                    ),
                  ],
                  if (summary.discount > 0)
                    LabeledValueRow(
                      label: S.discount,
                      priceValue: summary.discount,
                      pricePrefix: '-',
                      emphasized: true,
                    ),
                  if (checkout.fulfillment.isDelivery)
                    LabeledValueRow(
                      label: S.deliveryFee,
                      value: deliveryFeeKnown
                          ? ''
                          : S.deliveryCheckingAvailability,
                      priceValue: deliveryFeeKnown ? summary.deliveryFee : null,
                    ),
                  LabeledValueRow(
                    label: S.checkoutEstimatedTotal,
                    priceValue: total,
                    emphasized: true,
                    big: true,
                  ),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: Padding(
                      padding: EdgeInsets.only(top: AppSpacing.xs),
                      child: Text(
                        quoteError ?? S.checkoutPriceEstimatePending,
                        style: AppFonts.regular12(context)
                            .copyWith(color: AppColor.greyColor),
                      ),
                    ),
                  ),
                  if (showRetry)
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: CustomTextButton.icon(
                        onPressed: () => cubit.refreshCheckoutQuote(
                          cart.items,
                          forceRetry: true,
                        ),
                        icon: const Icon(AppIcons.refresh),
                        label: Text(S.retry),
                      ),
                    ),
                ],
              );
            }
            return Column(
              children: [
                // The price before the product discount, so the two rows below
                // it add up to the subtotal the customer is charged.
                if (summary.productDiscount > 0) ...[
                  LabeledValueRow(
                    label: S.subtotal,
                    priceValue: summary.subtotal + summary.productDiscount,
                  ),
                  LabeledValueRow(
                    label: S.productDiscount,
                    priceValue: summary.productDiscount,
                    pricePrefix: '-',
                    emphasized: true,
                  ),
                ],
                if (summary.discount > 0)
                  LabeledValueRow(
                    label: S.discount,
                    priceValue: summary.discount,
                    pricePrefix: '-',
                    emphasized: true,
                  ),
                if (checkout.fulfillment.isDelivery) ...[
                  LabeledValueRow(
                    label: S.deliveryFee,
                    priceValue: summary.deliveryFee,
                  ),
                  if (deliveryIsFreeByThreshold)
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: Padding(
                        padding: EdgeInsets.only(bottom: AppSpacing.xs),
                        child: Text(
                          S.deliveryFreeOverThreshold(
                            Formatters.price(freeThreshold),
                          ),
                          style: AppFonts.regular12(context)
                              .copyWith(color: AppColor.textSecondary),
                        ),
                      ),
                    ),
                ],
                if (summary.tax > 0)
                  LabeledValueRow(label: S.vat, priceValue: summary.tax),
                LabeledValueRow(
                  label: S.total,
                  priceValue: total,
                  emphasized: true,
                  big: true,
                ),
                if (summary.tax == 0)
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: Padding(
                      padding: EdgeInsets.only(top: AppSpacing.xs),
                      child: Text(
                        S.vatIncluded,
                        style: AppFonts.regular12(context)
                            .copyWith(color: AppColor.greyColor),
                      ),
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }
}

class _PickupTimingOption extends StatelessWidget {
  const _PickupTimingOption({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: label,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: MotionTokens.stateChange,
        constraints: const BoxConstraints(minHeight: AppSizes.px40),
        padding: EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: selected ? AppColor.primaryColor : AppColor.lightGreyColor,
          borderRadius: BorderRadius.circular(AppRadius.r8),
          border: Border.all(
            color: selected ? AppColor.primaryColor : AppColor.borderColor,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (selected) ...[
              Icon(
                AppIcons.checkmark,
                size: AppSizes.px14,
                color: AppColor.whiteColor,
              ),
              SizedBox(width: AppSpacing.xs),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: AppFonts.semiBold12(context).copyWith(
                  color: selected ? AppColor.whiteColor : AppColor.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
