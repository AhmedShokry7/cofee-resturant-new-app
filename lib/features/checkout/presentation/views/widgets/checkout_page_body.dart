import 'package:new_coffee/core/feedback/app_toastification.dart';
import 'package:new_coffee/shared/widgets/no_composing_underline_controller.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'dart:async';
import 'dart:math' as math;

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
      // Re-entering checkout (e.g. back from payment method) with unchanged
      // inputs must reuse the settled quote instead of forcing a fresh
      // server round-trip that flashes the bottom-bar spinner. Only a
      // previously failed quote retries on its own.
      _scheduleQuote(
        forceRetry:
            mounted && context.read<CheckoutCubit>().state.quoteError != null,
      );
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
  final _promoController = NoComposingUnderlineController();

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

/// Presentation-only clock picker over the server's pickup slots.
///
/// The slots themselves are unchanged: they still come from
/// `pickup_schedule_today`, still respect the branch's configured windows,
/// preparation time and remaining capacity, and still have to pass
/// [CheckoutCubit.setScheduledPickup], which refuses anything that is not a
/// loaded slot strictly after now. Moving the hands of the clock only picks
/// the first available slot at or after the chosen time; it never invents a
/// time the branch did not offer.
class _PickupSchedulePicker extends StatelessWidget {
  const _PickupSchedulePicker();

  Future<void> _pickFromClock(
    BuildContext context,
    CheckoutCubit cubit,
    List<DateTime> futureSlots,
    DateTime? selected,
  ) async {
    final anchor = selected ?? futureSlots.first;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(cubit.pickupDisplayTime(anchor)),
      helpText: S.pickupChooseTime,
      cancelText: MaterialLocalizations.of(context).cancelButtonLabel,
      confirmText: MaterialLocalizations.of(context).okButtonLabel,
    );
    if (picked == null || !context.mounted) return;
    // Snap the dial reading to the next real slot at or after it. A reading
    // earlier than now lands on the first future slot, so a past time can
    // never be handed to the cubit.
    int minutesOf(TimeOfDay time) => time.hour * 60 + time.minute;
    final match = futureSlots
        .where(
          (slot) =>
              minutesOf(
                TimeOfDay.fromDateTime(cubit.pickupDisplayTime(slot)),
              ) >=
              minutesOf(picked),
        )
        .firstOrNull;
    if (match == null) {
      ScaffoldMessenger.of(context)
          .showAppToast(SnackBar(content: Text(S.pickupNoSlotsAfterTime)));
      return;
    }
    cubit.setScheduledPickup(match);
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<CheckoutCubit, CheckoutState>(
    builder: (context, state) {
      if (state.fulfillment != FulfillmentType.pickup) {
        return const SizedBox.shrink();
      }
      final cubit = context.read<CheckoutCubit>();
      final showSlots = state.pickupScheduleSelected;
      // Slots already in the past are never offered, even if the loaded list
      // was fetched a while ago. Selection re-checks this in the cubit too.
      final now = cubit.pickupNow;
      final futureSlots = state.pickupSlots
          .where((slot) => slot.isAfter(now))
          .toList(growable: false);
      final selected = state.scheduledPickup;
      final selectedIsOffered =
          selected != null &&
          futureSlots.any((slot) => slot.isAtSameMomentAs(selected));
      final clockTime = selectedIsOffered
          ? cubit.pickupDisplayTime(selected)
          : futureSlots.isEmpty
          ? null
          : cubit.pickupDisplayTime(futureSlots.first);
      return Card(
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: EdgeInsets.all(AppSpacing.xs),
                    decoration: BoxDecoration(
                      color: AppColor.primaryColor.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      AppIcons.clock,
                      size: AppSizes.px20,
                      color: AppColor.primaryColor,
                    ),
                  ),
                  SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      S.pickupMethod,
                      style: AppFonts.semiBold16(context),
                    ),
                  ),
                  if (showSlots && state.pickupAvailableDays.isNotEmpty)
                    Text(
                      MaterialLocalizations.of(context)
                          .formatShortDate(state.pickupAvailableDays.single),
                      style: AppFonts.regular12(context)
                          .copyWith(color: AppColor.textSecondary),
                    ),
                ],
              ),
              SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: _PickupTimingOption(
                      label: S.pickupImmediate,
                      selected: !showSlots,
                      onTap: () => cubit.setScheduledPickup(null),
                    ),
                  ),
                  SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _PickupTimingOption(
                      label: S.pickupSchedule,
                      selected: showSlots,
                      onTap: () {
                        cubit.enablePickupScheduling();
                        cubit.loadPickupDays();
                      },
                    ),
                  ),
                ],
              ),
              if (showSlots) ...[
                SizedBox(height: AppSpacing.md),
                if (state.pickupDaysLoading || state.pickupSlotsLoading)
                  const LinearProgressIndicator()
                else if (state.pickupDaysLoadFailed ||
                    state.pickupSlotsLoadFailed) ...[
                  Text(S.pickupDaysLoadFailed),
                  CustomTextButton(
                    onPressed: cubit.loadPickupDays,
                    child: Text(S.retry),
                  ),
                ] else if (futureSlots.isEmpty)
                  Text(S.pickupNoSlots)
                else ...[
                  _PickupClockFace(
                    time: clockTime,
                    label: clockTime == null
                        ? S.pickupChooseTime
                        : TimeOfDay.fromDateTime(clockTime).format(context),
                    onTap: futureSlots.isEmpty
                        ? null
                        : () => _pickFromClock(
                            context,
                            cubit,
                            futureSlots,
                            selectedIsOffered ? selected : null,
                          ),
                  ),
                  SizedBox(height: AppSpacing.xs),
                  Text(
                    S.pickupClockHint,
                    style: AppFonts.regular12(context)
                        .copyWith(color: AppColor.textSecondary),
                  ),
                  SizedBox(height: AppSpacing.md),
                  SizedBox(
                    height: AppSizes.px40,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: futureSlots.length,
                      separatorBuilder: (_, _) =>
                          SizedBox(width: AppSpacing.xs),
                      itemBuilder: (context, index) {
                        final slot = futureSlots[index];
                        final isSelected =
                            selected?.isAtSameMomentAs(slot) ?? false;
                        return ChoiceChip(
                          label: Text(
                            TimeOfDay.fromDateTime(
                              cubit.pickupDisplayTime(slot),
                            ).format(context),
                            style: Theme.of(context).textTheme.labelLarge
                                ?.copyWith(
                                  color: isSelected
                                      ? AppColor.whiteColor
                                      : AppColor.textPrimary,
                                ),
                          ),
                          selected: isSelected,
                          checkmarkColor: AppColor.whiteColor,
                          onSelected: (_) => cubit.setScheduledPickup(slot),
                        );
                      },
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      );
    },
  );
}

/// A small analog clock face plus the time it currently points at. Tapping it
/// opens the platform clock dial; the face is decoration for the reading, so
/// the button semantics carry the label once.
class _PickupClockFace extends StatelessWidget {
  const _PickupClockFace({
    required this.time,
    required this.label,
    required this.onTap,
  });

  final DateTime? time;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final hasTime = time != null;
    return Semantics(
      button: true,
      label: '${S.pickupChooseTime}: $label',
      child: Material(
        color: AppColor.primarySoft,
        borderRadius: BorderRadius.circular(AppDimensions.controlRadius),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppDimensions.controlRadius),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              children: [
                SizedBox(
                  width: AppSizes.px64,
                  height: AppSizes.px64,
                  child: CustomPaint(
                    painter: _ClockFacePainter(
                      time: time,
                      ring: AppColor.primaryColor,
                      hand: AppColor.textPrimary,
                      tick: AppColor.textSecondary,
                    ),
                  ),
                ),
                SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ExcludeSemantics(
                        child: Text(
                          label,
                          style: AppFonts.semiBold20(context).copyWith(
                            color: hasTime
                                ? AppColor.textPrimary
                                : AppColor.textSecondary,
                          ),
                        ),
                      ),
                      ExcludeSemantics(
                        child: Text(
                          S.pickupChooseTime,
                          style: AppFonts.regular12(context)
                              .copyWith(color: AppColor.textSecondary),
                        ),
                      ),
                    ],
                  ),
                ),
                ExcludeSemantics(
                  child: Icon(
                    AppIcons.clock,
                    size: AppSizes.px20,
                    color: AppColor.primaryColor,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ClockFacePainter extends CustomPainter {
  const _ClockFacePainter({
    required this.time,
    required this.ring,
    required this.hand,
    required this.tick,
  });

  final DateTime? time;
  final Color ring;
  final Color hand;
  final Color tick;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide / 2;
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = ring;
    canvas.drawCircle(center, radius - 2, ringPaint);
    final tickPaint = Paint()
      ..strokeWidth = 1.5
      ..color = tick;
    for (var hour = 0; hour < 12; hour++) {
      final angle = (hour / 12) * 2 * math.pi - math.pi / 2;
      final outer = Offset(
        center.dx + math.cos(angle) * (radius - 5),
        center.dy + math.sin(angle) * (radius - 5),
      );
      final inner = Offset(
        center.dx + math.cos(angle) * (radius - (hour % 3 == 0 ? 11 : 8)),
        center.dy + math.sin(angle) * (radius - (hour % 3 == 0 ? 11 : 8)),
      );
      canvas.drawLine(inner, outer, tickPaint);
    }
    final shown = time ?? DateTime(2026, 1, 1, 12);
    final hourAngle =
        (((shown.hour % 12) + shown.minute / 60) / 12) * 2 * math.pi -
        math.pi / 2;
    final minuteAngle = (shown.minute / 60) * 2 * math.pi - math.pi / 2;
    final handPaint = Paint()
      ..strokeCap = StrokeCap.round
      ..color = hand;
    handPaint.strokeWidth = 3;
    canvas.drawLine(
      center,
      Offset(
        center.dx + math.cos(hourAngle) * (radius - 14),
        center.dy + math.sin(hourAngle) * (radius - 14),
      ),
      handPaint,
    );
    handPaint.strokeWidth = 2;
    canvas.drawLine(
      center,
      Offset(
        center.dx + math.cos(minuteAngle) * (radius - 9),
        center.dy + math.sin(minuteAngle) * (radius - 9),
      ),
      handPaint,
    );
    canvas.drawCircle(center, 3, Paint()..color = ring);
  }

  @override
  bool shouldRepaint(covariant _ClockFacePainter oldDelegate) =>
      oldDelegate.time != time;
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
              final cartCubit = context.read<CartCubit>();
              final cartLoading =
                  cart.isLoading ||
                  cartCubit.isRefreshingSnapshot ||
                  cartCubit.isBranchChanging;
              final quoteError = cartLoading ? null : checkout.quoteErrorCopy;
              final showRetry =
                  !cartLoading &&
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
          borderRadius: BorderRadius.circular(AppRadius.pill),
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
