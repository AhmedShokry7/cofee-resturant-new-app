import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:admin_app/shared/widgets/app_icon.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/models/dining_table.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/core/utils/dining_format.dart';
import 'package:admin_app/core/utils/localized_digits.dart';
import 'package:admin_app/features/pos/domain/entities/pos_cart.dart';
import 'package:admin_app/features/pos/domain/entities/pos_customer.dart';
import 'package:admin_app/features/pos/presentation/manager/pos_state.dart';
import 'package:admin_app/features/pos/presentation/widgets/pos_format.dart';
import 'package:admin_app/shared/widgets/admin_avatar_image.dart';
import 'package:admin_app/shared/widgets/admin_empty_state.dart';
import 'package:admin_app/shared/widgets/admin_network_thumb.dart';
import 'package:admin_app/shared/widgets/currency_icon.dart';
import 'package:admin_app/shared/widgets/currency_input_row.dart';
import 'package:admin_app/shared/widgets/admin_status_badge.dart';
import 'package:admin_app/shared/widgets/admin_surface.dart';

class PosCartPanel extends StatefulWidget {
  const PosCartPanel({
    super.key,
    required this.state,
    required this.onIncrement,
    required this.onDecrement,
    required this.onRemove,
    required this.onClear,
    required this.onChooseCustomer,
    required this.onClearCustomer,
    required this.onChooseTable,
    required this.onClearTable,
    required this.onRefreshTables,
    required this.onNoteChanged,
    required this.onPaymentModeChanged,
    required this.onSplitCashChanged,
    required this.onSplitCardChanged,
    required this.onCheckout,
    this.onCashReceivedChanged,
    this.onHoldOrder,
    this.onResumeHeldOrder,
    this.onDiscardHeldOrder,
    this.checkoutError,
  });

  final PosState state;
  final ValueChanged<String> onIncrement;
  final ValueChanged<String> onDecrement;
  final ValueChanged<String> onRemove;
  final VoidCallback onClear;
  final VoidCallback onChooseCustomer;
  final VoidCallback onClearCustomer;
  final VoidCallback onChooseTable;
  final VoidCallback onClearTable;
  final VoidCallback onRefreshTables;
  final ValueChanged<String> onNoteChanged;
  final ValueChanged<PosPaymentMode> onPaymentModeChanged;
  final ValueChanged<double> onSplitCashChanged;
  final ValueChanged<double> onSplitCardChanged;
  final VoidCallback onCheckout;
  final ValueChanged<double>? onCashReceivedChanged;
  final VoidCallback? onHoldOrder;
  final ValueChanged<String>? onResumeHeldOrder;
  final ValueChanged<String>? onDiscardHeldOrder;

  /// The reason the last checkout attempt was rejected, shown above the button.
  final String? checkoutError;

  @override
  State<PosCartPanel> createState() => _PosCartPanelState();
}

class _PosCartPanelState extends State<PosCartPanel> {
  late final TextEditingController _note;
  late final TextEditingController _splitCash;
  late final TextEditingController _splitCard;
  late final TextEditingController _cashReceived;
  late final FocusNode _splitCashFocus;
  late final FocusNode _splitCardFocus;
  late final FocusNode _cashReceivedFocus;

  PosState get _state => widget.state;

  @override
  void initState() {
    super.initState();
    _note = TextEditingController(text: _state.orderNote);
    _splitCash = TextEditingController(
      text: posMoneyInput(_state.splitCashAmount),
    );
    _splitCard = TextEditingController(
      text: posMoneyInput(_state.splitCardAmount),
    );
    _cashReceived = TextEditingController(
      text: posMoneyInput(_state.cashReceivedAmount),
    );
    _splitCashFocus = FocusNode()..addListener(_onSplitFocusChanged);
    _splitCardFocus = FocusNode()..addListener(_onSplitFocusChanged);
    _cashReceivedFocus = FocusNode()..addListener(_onSplitFocusChanged);
  }

  @override
  void didUpdateWidget(covariant PosCartPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncText(_note, _state.orderNote);
    _syncSplitFields();
  }

  @override
  void dispose() {
    _note.dispose();
    _splitCash.dispose();
    _splitCard.dispose();
    _cashReceived.dispose();
    _splitCashFocus.dispose();
    _splitCardFocus.dispose();
    _cashReceivedFocus.dispose();
    super.dispose();
  }

  void _syncText(TextEditingController controller, String value) {
    if (controller.text == value) return;
    controller.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
  }

  /// A field the cashier is editing keeps its half-typed text; when focus
  /// leaves it the field adopts the canonical amount again.
  void _syncSplitFields() {
    _syncSplitAmount(_splitCash, _splitCashFocus, _state.splitCashAmount);
    _syncSplitAmount(_splitCard, _splitCardFocus, _state.splitCardAmount);
    _syncSplitAmount(
      _cashReceived,
      _cashReceivedFocus,
      _state.cashReceivedAmount,
    );
  }

  void _syncSplitAmount(
    TextEditingController controller,
    FocusNode focus,
    double value,
  ) {
    if (focus.hasFocus) return;
    final parsed = posParseAmount(controller.text) ?? 0;
    if (parsed == value) return;
    final text = posMoneyInput(value);
    if (controller.text == text) return;
    controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void _onSplitFocusChanged() {
    if (!mounted) return;
    setState(_syncSplitFields);
  }

  void _onSplitCashChanged(String raw) {
    widget.onSplitCashChanged(posParseAmount(raw) ?? 0);
  }

  void _onSplitCardChanged(String raw) {
    widget.onSplitCardChanged(posParseAmount(raw) ?? 0);
  }

  void _onCashReceivedChanged(String raw) {
    widget.onCashReceivedChanged?.call(posParseAmount(raw) ?? 0);
  }

  Future<void> _editOrderNote() async {
    if (_state.isPlacingOrder) return;
    final saved = await showDialog<String>(
      context: context,
      builder: (_) => _OrderNoteDialog(initialValue: _note.text),
    );
    if (saved != null && mounted) {
      _syncText(_note, saved);
      widget.onNoteChanged(saved);
      setState(() {});
    }
  }

  void _onQuickCashSelected(double amount) {
    _cashReceivedFocus.unfocus();
    final text = posMoneyInput(amount);
    _cashReceived.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    widget.onCashReceivedChanged?.call(amount);
  }

  Future<void> _openHeldOrdersDialog() async {
    if (!_state.hasHeldOrders || _state.isPlacingOrder) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => _HeldOrdersDialog(
        state: _state,
        onResume: (id) {
          Navigator.of(dialogContext).pop();
          widget.onResumeHeldOrder?.call(id);
        },
        onDiscard: (id) {
          widget.onDiscardHeldOrder?.call(id);
          Navigator.of(dialogContext).pop();
        },
      ),
    );
  }

  Future<void> _confirmClear() async {
    if (_state.cart.isEmpty || _state.isPlacingOrder) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(S.posClearCart),
        content: Text(S.posClearCartQuestion),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(S.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: AppColor.errorColor,
              minimumSize: const Size(0, 38),
            ),
            child: Text(S.posClearCart),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) widget.onClear();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: adminCardBorderColor(theme)),
        boxShadow: adminIsDark(theme)
            ? const []
            : const [
                BoxShadow(
                  color: AppColor.inkWashFaint,
                  blurRadius: 24,
                  offset: Offset(0, 5),
                ),
              ],
      ),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Leave the header and the line list room even when the keyboard
          // shrinks the sheet; the footer itself scrolls from here.
          final maxFooter = constraints.maxHeight.isFinite
              ? min(500.0, constraints.maxHeight * .72)
              : 500.0;
          final summary = _state.cartSummary;
          return Column(
            children: [
              _CartHeader(
                quantity: summary.quantity,
                heldCount: _state.heldOrdersCount,
                canClear: _state.cart.isNotEmpty && !_state.isPlacingOrder,
                customer: _state.customer,
                table: _state.selectedTable,
                tableTooltip: _state.tablesFailure != null
                    ? posTablesFailureMessage(_state.tablesFailure)
                    : _state.tables.isEmpty
                    ? S.posNoTables
                    : null,
                hasNote: _state.orderNote.trim().isNotEmpty,
                enabled: !_state.isPlacingOrder,
                onChooseCustomer: widget.onChooseCustomer,
                onClearCustomer: widget.onClearCustomer,
                onChooseTable: _state.tables.isEmpty
                    ? widget.onRefreshTables
                    : widget.onChooseTable,
                onClearTable: widget.onClearTable,
                onEditNote: _editOrderNote,
                onClear: _confirmClear,
                onOpenHeldOrders: _state.hasHeldOrders
                    ? _openHeldOrdersDialog
                    : null,
              ),
              Divider(height: 1, color: adminRowBorderColor(theme)),
              Expanded(
                child: _state.cart.isEmpty
                    ? (_state.hasHeldOrders
                          ? _HeldOrdersInlineList(
                              state: _state,
                              onResume: (id) =>
                                  widget.onResumeHeldOrder?.call(id),
                              onDiscard: (id) =>
                                  widget.onDiscardHeldOrder?.call(id),
                            )
                          : AdminEmptyState(
                              icon: AppIcons.shoppingBag01,
                              message: S.posCartEmptyTitle,
                              hint: S.posCartEmptyHint,
                            ))
                    : LayoutBuilder(
                        builder: (context, lineConstraints) {
                          final compact = lineConstraints.maxWidth >= 440;
                          const columns = 2;
                          Widget tileBuilder(BuildContext context, int index) {
                            final line = _state.cart[index];
                            final remaining = _state.remainingFor(line.product);
                            return _CartLineTile(
                              line: line,
                              busy: _state.isPlacingOrder,
                              canIncrease: remaining == null || remaining > 0,
                              compact: compact,
                              onIncrease: () => widget.onIncrement(line.key),
                              onDecrease: () => widget.onDecrement(line.key),
                              onRemove: () => widget.onRemove(line.key),
                            );
                          }

                          if (compact) {
                            return GridView.builder(
                              key: const PageStorageKey<String>(
                                'pos-cart-lines',
                              ),
                              padding: const EdgeInsets.all(AppSpacing.sm),
                              itemCount: _state.cart.length,
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: columns,
                                    mainAxisExtent: 104,
                                    crossAxisSpacing: AppSpacing.sm,
                                    mainAxisSpacing: AppSpacing.sm,
                                  ),
                              itemBuilder: tileBuilder,
                            );
                          }

                          return ListView.separated(
                            key: const PageStorageKey<String>('pos-cart-lines'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                              vertical: AppSpacing.sm,
                            ),
                            itemCount: _state.cart.length,
                            separatorBuilder: (_, _) => Divider(
                              height: 17,
                              color: adminRowBorderColor(theme),
                            ),
                            itemBuilder: tileBuilder,
                          );
                        },
                      ),
              ),
              Container(
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(color: adminRowBorderColor(theme)),
                  ),
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: maxFooter),
                  child: SingleChildScrollView(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      14,
                      12,
                      14,
                      14,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: AppSizes.px10),
                        _CartLabel(text: S.posPayment),
                        const SizedBox(height: AppSizes.px6),
                        _PaymentSelector(
                          state: _state,
                          cashController: _splitCash,
                          cardController: _splitCard,
                          cashReceivedController: _cashReceived,
                          cashFocus: _splitCashFocus,
                          cardFocus: _splitCardFocus,
                          cashReceivedFocus: _cashReceivedFocus,
                          enabled: !_state.isPlacingOrder,
                          onModeChanged: widget.onPaymentModeChanged,
                          onSplitCashChanged: _onSplitCashChanged,
                          onSplitCardChanged: _onSplitCardChanged,
                          onCashReceivedChanged: _onCashReceivedChanged,
                          onQuickCashSelected: _onQuickCashSelected,
                        ),
                        const SizedBox(height: AppSizes.px12),
                        _Totals(state: _state, summary: summary),
                        if (widget.checkoutError != null) ...[
                          const SizedBox(height: AppSizes.px10),
                          _CheckoutError(message: widget.checkoutError!),
                        ] else if (_state.checkoutBlocker != null &&
                            !_state.isCartEmpty) ...[
                          const SizedBox(height: AppSizes.px10),
                          _CheckoutHint(
                            message: posCheckoutBlockerMessage(
                              _state.checkoutBlocker!,
                            ),
                          ),
                        ],
                        const SizedBox(height: AppSizes.px10),
                        Row(
                          children: [
                            Expanded(
                              flex: 2,
                              child: _HoldOrderButton(
                                canHold: _state.canHoldOrder,
                                onHold: widget.onHoldOrder,
                              ),
                            ),
                            const SizedBox(width: AppSizes.px8),
                            Expanded(
                              flex: 3,
                              child: _CheckoutButton(
                                state: _state,
                                summary: summary,
                                onCheckout: widget.onCheckout,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

InputDecoration _posFieldDecoration(
  BuildContext context, {
  required String label,
  required String hint,
  Widget? suffixIcon,
  bool showLabel = true,
  bool fixedHeight = false,
}) {
  final theme = Theme.of(context);
  final border = adminControlBorderColor(theme);
  final radius = BorderRadius.circular(AppRadius.md);
  return InputDecoration(
    labelText: showLabel ? label : null,
    hintText: hint,
    suffixIcon: suffixIcon,
    counterText: '',
    isDense: true,
    labelStyle: TextStyle(
      color: adminMutedColor(theme),
      fontSize: AppFontSizes.size10_5,
    ),
    floatingLabelStyle: const TextStyle(
      color: AppColor.adminAccent,
      fontSize: AppFontSizes.size10_5,
      fontWeight: AppFontWeights.semiBold,
    ),
    hintStyle: TextStyle(
      color: adminMutedColor(theme),
      fontSize: AppFontSizes.size10_5,
    ),
    suffixStyle: TextStyle(
      color: adminMutedColor(theme),
      fontSize: AppFontSizes.size10,
    ),
    constraints: fixedHeight
        ? const BoxConstraints.tightFor(height: AppSizes.px48)
        : const BoxConstraints(minHeight: AppSizes.px48),
    contentPadding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.md,
      vertical: AppSpacing.md,
    ),
    border: OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(color: border),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(color: border),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: radius,
      borderSide: const BorderSide(color: AppColor.adminAccent),
    ),
    disabledBorder: OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(color: border.withValues(alpha: .5)),
    ),
  );
}

class _OrderNoteDialog extends StatefulWidget {
  const _OrderNoteDialog({required this.initialValue});

  final String initialValue;

  @override
  State<_OrderNoteDialog> createState() => _OrderNoteDialogState();
}

class _OrderNoteDialogState extends State<_OrderNoteDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialValue,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(S.posOrderNote),
    content: TextField(
      key: const Key('pos-order-note-dialog-field'),
      controller: _controller,
      maxLength: 500,
      maxLines: 3,
      minLines: 2,
      autofocus: true,
      textInputAction: TextInputAction.newline,
      decoration: _posFieldDecoration(
        context,
        label: S.posOrderNote,
        hint: S.posOrderNoteHint,
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(S.cancel),
      ),
      FilledButton(
        key: const Key('pos-order-note-save'),
        onPressed: () => Navigator.of(context).pop(_controller.text),
        child: Text(S.save),
      ),
    ],
  );
}

class _CartHeader extends StatelessWidget {
  const _CartHeader({
    required this.quantity,
    required this.heldCount,
    required this.canClear,
    required this.customer,
    required this.table,
    required this.tableTooltip,
    required this.hasNote,
    required this.enabled,
    required this.onChooseCustomer,
    required this.onClearCustomer,
    required this.onChooseTable,
    required this.onClearTable,
    required this.onEditNote,
    required this.onClear,
    this.onOpenHeldOrders,
  });

  final int quantity;
  final int heldCount;
  final bool canClear;
  final PosCustomer? customer;
  final DiningTable? table;
  final String? tableTooltip;
  final bool hasNote;
  final bool enabled;
  final VoidCallback onChooseCustomer;
  final VoidCallback onClearCustomer;
  final VoidCallback onChooseTable;
  final VoidCallback onClearTable;
  final VoidCallback onEditNote;
  final VoidCallback onClear;
  final VoidCallback? onOpenHeldOrders;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final language = AppLocale.instance.language;
    final selectedCustomer = customer;
    final selectedTable = table;
    final customerTooltip = selectedCustomer == null
        ? S.posCustomerChoose
        : '${S.posCustomer}: ${selectedCustomer.displayName(language)}';
    final resolvedTableTooltip =
        tableTooltip ??
        (selectedTable == null
            ? S.posChooseTable
            : '${S.posTable}: ${selectedTable.name}');
    final title = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppIcon(
          AppIcons.shoppingBag01,
          size: AppSizes.px18,
          color: adminMutedColor(theme),
        ),
        const SizedBox(width: AppSizes.px6),
        Flexible(
          child: Text(
            S.posCartTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: adminHeadingColor(theme),
              fontSize: AppFontSizes.size12_5,
              fontWeight: AppFontWeights.bold,
            ),
          ),
        ),
        const SizedBox(width: AppSizes.px6),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xs,
            vertical: AppSpacing.xxs,
          ),
          decoration: BoxDecoration(
            color: adminFlagBackground(
              theme,
              AppColor.adminAccent,
              AppColor.adminAccentSurface,
            ),
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
          child: Text(
            localizeDigits('$quantity'),
            style: TextStyle(
              color: adminFlagForeground(theme, AppColor.adminAccent),
              fontSize: AppFontSizes.size9,
              fontWeight: AppFontWeights.bold,
            ),
          ),
        ),
      ],
    );
    final actions = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _CartHeaderAction(
          keyName: 'pos-cart-header-customer',
          tooltip: customerTooltip,
          icon: AppIcons.user,
          label: selectedCustomer
              ?.displayName(language)
              .trim()
              .split(RegExp(r'\s+'))
              .first,
          active: selectedCustomer != null,
          enabled: enabled,
          onPressed: onChooseCustomer,
          onClear: selectedCustomer == null ? null : onClearCustomer,
          clearTooltip: S.posCustomerRemove,
        ),
        _CartHeaderAction(
          keyName: 'pos-cart-header-table',
          tooltip: resolvedTableTooltip,
          icon: AppIcons.table01,
          active: selectedTable != null,
          enabled: enabled,
          onPressed: onChooseTable,
          onClear: selectedTable == null ? null : onClearTable,
          clearTooltip: S.posClearTable,
        ),
        _CartHeaderAction(
          keyName: 'pos-cart-header-note',
          tooltip: S.posOrderNote,
          icon: AppIcons.note01,
          active: hasNote,
          enabled: enabled,
          onPressed: onEditNote,
        ),
        if (heldCount > 0) ...[
          const SizedBox(width: AppSizes.px4),
          Material(
            key: const Key('pos-held-orders-button'),
            color: adminFlagBackground(
              theme,
              AppColor.adminWarning,
              AppColor.adminWarningSurface,
            ),
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: InkWell(
              onTap: onOpenHeldOrders,
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.xs,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppIcon(
                      AppIcons.clock01,
                      size: AppSizes.px13,
                      color: adminFlagForeground(theme, AppColor.adminWarning),
                    ),
                    const SizedBox(width: AppSizes.px4),
                    Text(
                      localizeDigits(S.posHeldOrdersCount(heldCount)),
                      style: TextStyle(
                        color: adminFlagForeground(
                          theme,
                          AppColor.adminWarning,
                        ),
                        fontSize: AppFontSizes.size9,
                        fontWeight: AppFontWeights.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
        const SizedBox(width: AppSizes.px6),
        Tooltip(
          message: S.posClearCart,
          child: Material(
            color: canClear
                ? adminFlagBackground(
                    theme,
                    AppColor.errorColor,
                    AppColor.trendNegativeSurface,
                  )
                : adminTintedSurfaceColor(theme),
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: InkWell(
              key: const Key('pos-clear-cart-button'),
              onTap: canClear ? onClear : null,
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: SizedBox(
                width: AppSizes.px40,
                height: AppSizes.px40,
                child: Center(
                  child: AppIcon(
                    AppIcons.delete02,
                    size: AppSizes.px19,
                    color: canClear
                        ? adminFlagForeground(theme, AppColor.errorColor)
                        : adminMutedColor(theme).withValues(alpha: .4),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final inline = constraints.maxWidth >= 340;
        return Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 8, 10),
          child: inline
              ? Row(
                  children: [
                    Expanded(child: title),
                    const SizedBox(width: AppSizes.px12),
                    actions,
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    title,
                    const SizedBox(height: AppSizes.px4),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: actions,
                    ),
                  ],
                ),
        );
      },
    );
  }
}

class _CartHeaderAction extends StatelessWidget {
  const _CartHeaderAction({
    required this.keyName,
    required this.tooltip,
    required this.icon,
    this.label,
    required this.active,
    required this.enabled,
    required this.onPressed,
    this.onClear,
    this.clearTooltip,
  });

  final String keyName;
  final String tooltip;
  final IconData icon;
  final String? label;
  final bool active;
  final bool enabled;
  final VoidCallback onPressed;
  final VoidCallback? onClear;
  final String? clearTooltip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final foreground = active
        ? adminFlagForeground(theme, AppColor.adminAccent)
        : adminMutedColor(theme);
    final actionWidth = label == null
        ? 40.0
        : (48 + label!.length * 7).clamp(72, 128).toDouble();
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: AppSizes.px2),
      child: SizedBox(
        key: Key(keyName),
        width: actionWidth,
        height: AppSizes.px40,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            PositionedDirectional(
              start: 0,
              bottom: 0,
              child: Tooltip(
                message: tooltip,
                child: Material(
                  color: active
                      ? adminFlagBackground(
                          theme,
                          AppColor.adminAccent,
                          AppColor.adminAccentSurface,
                        )
                      : theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  child: InkWell(
                    onTap: enabled ? onPressed : null,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    child: SizedBox(
                      height: AppSizes.px40,
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: label == null ? 0 : AppSpacing.xs,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: AppSizes.px40,
                              child: Center(
                                child: AppIcon(
                                  icon,
                                  size: AppSizes.px18,
                                  color: foreground,
                                ),
                              ),
                            ),
                            if (label != null)
                              ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: AppSizes.px80,
                                ),
                                child: Text(
                                  label!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: foreground,
                                    fontSize: AppFontSizes.size9,
                                    fontWeight: AppFontWeights.semiBold,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (onClear != null)
              PositionedDirectional(
                top: -3,
                end: -1,
                child: Tooltip(
                  message: clearTooltip ?? S.posClearCart,
                  child: Material(
                    color: adminFlagBackground(
                      theme,
                      AppColor.errorColor,
                      AppColor.trendNegativeSurface,
                    ),
                    shape: const CircleBorder(),
                    child: InkWell(
                      onTap: enabled ? onClear : null,
                      customBorder: const CircleBorder(),
                      child: SizedBox(
                        width: AppSizes.px16,
                        height: AppSizes.px16,
                        child: Center(
                          child: AppIcon(
                            AppIcons.cancel01,
                            size: AppSizes.px10,
                            color: adminFlagForeground(
                              theme,
                              AppColor.errorColor,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CartLineTile extends StatelessWidget {
  const _CartLineTile({
    required this.line,
    required this.busy,
    required this.canIncrease,
    required this.compact,
    required this.onIncrease,
    required this.onDecrease,
    required this.onRemove,
  });

  final PosCartLine line;
  final bool busy;
  final bool canIncrease;
  final bool compact;
  final VoidCallback onIncrease;
  final VoidCallback onDecrease;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final language = AppLocale.instance.language;
    final options = line.optionsLabel(language);
    final titleRow = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            line.product.nameFor(language),
            maxLines: compact ? 1 : 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: adminHeadingColor(theme),
              fontSize: compact ? AppFontSizes.size10_5 : AppFontSizes.size11_5,
              fontWeight: AppFontWeights.bold,
              height: AppTextHeights.line1_35,
            ),
          ),
        ),
        const SizedBox(width: AppSizes.px4),
        _MoneyValue(
          amount: line.lineTotal,
          style: TextStyle(
            color: adminHeadingColor(theme),
            fontSize: compact ? AppFontSizes.size10 : AppFontSizes.size11_5,
            fontWeight: AppFontWeights.bold,
          ),
        ),
      ],
    );
    final quantityControls = Row(
      children: [
        _MiniStepper(
          quantity: line.quantity,
          canDecrease: line.quantity > 1 && !busy,
          canIncrease: canIncrease && !busy,
          onDecrease: onDecrease,
          onIncrease: onIncrease,
        ),
        const SizedBox(width: AppSizes.px4),
        Flexible(
          child: _MoneyValue(
            amount: line.unitPrice,
            style: TextStyle(
              color: adminMutedColor(theme),
              fontSize: AppFontSizes.size9_5,
            ),
          ),
        ),
        const Spacer(),
        Tooltip(
          message: S.posRemove,
          child: InkWell(
            onTap: busy ? null : onRemove,
            borderRadius: BorderRadius.circular(AppRadius.sm),
            child: Padding(
              padding: EdgeInsets.all(compact ? AppSpacing.xxs : AppSpacing.xs),
              child: AppIcon(
                AppIcons.delete01,
                size: compact ? 13 : 14,
                color: busy
                    ? adminMutedColor(theme).withValues(alpha: .4)
                    : adminMutedColor(theme),
              ),
            ),
          ),
        ),
      ],
    );

    if (!compact) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AdminNetworkThumb(
            imageUrl: line.product.imageUrl,
            size: AppSizes.px48,
          ),
          const SizedBox(width: AppSizes.px10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                titleRow,
                if (options.isNotEmpty) ...[
                  const SizedBox(height: AppSizes.px2),
                  Text(
                    options,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: adminMutedColor(theme),
                      fontSize: AppFontSizes.size9_5,
                      height: AppTextHeights.line1_4,
                    ),
                  ),
                ],
                if (line.note.trim().isNotEmpty) ...[
                  const SizedBox(height: AppSizes.px2),
                  Text(
                    line.note.trim(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: adminSubtleColor(theme),
                      fontSize: AppFontSizes.size9_5,
                      fontStyle: FontStyle.italic,
                      height: AppTextHeights.line1_4,
                    ),
                  ),
                ],
                const SizedBox(height: AppSizes.px8),
                quantityControls,
              ],
            ),
          ),
        ],
      );
    }

    return Container(
      key: Key('pos-cart-line-${line.key}'),
      padding: const EdgeInsets.all(AppSpacing.xs),
      decoration: BoxDecoration(
        color: adminTintedSurfaceColor(theme),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: adminControlBorderColor(theme)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AdminNetworkThumb(
                  imageUrl: line.product.imageUrl,
                  size: AppSizes.px48,
                ),
                const SizedBox(width: AppSizes.px4),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      titleRow,
                      if (options.isNotEmpty) ...[
                        const SizedBox(height: AppSizes.px2),
                        Text(
                          options,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: adminMutedColor(theme),
                            fontSize: AppFontSizes.size9,
                            height: AppTextHeights.line1_3,
                          ),
                        ),
                      ],
                      if (line.note.trim().isNotEmpty) ...[
                        const SizedBox(height: AppSizes.px2),
                        Text(
                          line.note.trim(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: adminSubtleColor(theme),
                            fontSize: AppFontSizes.size9,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          quantityControls,
        ],
      ),
    );
  }
}

class _MiniStepper extends StatelessWidget {
  const _MiniStepper({
    required this.quantity,
    required this.canDecrease,
    required this.canIncrease,
    required this.onDecrease,
    required this.onIncrease,
  });

  final int quantity;
  final bool canDecrease;
  final bool canIncrease;
  final VoidCallback onDecrease;
  final VoidCallback onIncrease;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      height: AppSizes.px27,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: adminControlBorderColor(theme)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _StepIcon(
            icon: AppIcons.remove01,
            tooltip: S.posDecreaseQuantity,
            onTap: canDecrease ? onDecrease : null,
          ),
          SizedBox(
            width: AppSizes.px26,
            child: Text(
              localizeDigits('$quantity'),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: adminHeadingColor(theme),
                fontSize: AppFontSizes.size10_5,
                fontWeight: AppFontWeights.bold,
              ),
            ),
          ),
          _StepIcon(
            icon: AppIcons.add01,
            tooltip: S.posIncreaseQuantity,
            onTap: canIncrease ? onIncrease : null,
          ),
        ],
      ),
    );
  }
}

class _StepIcon extends StatelessWidget {
  const _StepIcon({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: SizedBox(
          width: AppSizes.px28,
          height: AppSizes.px26,
          child: AppIcon(
            icon,
            size: AppSizes.px12,
            color: onTap == null
                ? adminMutedColor(theme).withValues(alpha: .4)
                : adminBodyColor(theme),
          ),
        ),
      ),
    );
  }
}

// ignore: unused_element
class _CartLabel extends StatelessWidget {
  const _CartLabel({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      color: adminMutedColor(Theme.of(context)),
      fontSize: AppFontSizes.size9_5,
      fontWeight: AppFontWeights.semiBold,
    ),
  );
}

// ignore: unused_element
class _CustomerCard extends StatelessWidget {
  const _CustomerCard({
    required this.customer,
    required this.enabled,
    required this.compact,
    required this.onChoose,
    required this.onClear,
  });

  final PosCustomer? customer;
  final bool enabled;
  final bool compact;
  final VoidCallback onChoose;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final selected = customer;
    if (selected == null) {
      return _EmptyCustomerCard(
        enabled: enabled,
        compact: compact,
        onTap: onChoose,
      );
    }

    final theme = Theme.of(context);
    final language = AppLocale.instance.language;
    final name = selected.displayName(language);
    final contact = selected.contactLine;
    final foreground = adminFlagForeground(theme, AppColor.adminAccent);

    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(9, 8, 4, 8),
      decoration: BoxDecoration(
        color: adminFlagBackground(
          theme,
          AppColor.adminAccent,
          AppColor.adminAccentSurface,
        ),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColor.adminAccent.withValues(alpha: .28)),
      ),
      child: Row(
        children: [
          AdminAvatarImage(
            url: selected.avatarUrl,
            size: AppSizes.px32,
            borderRadius: BorderRadius.circular(AppRadius.md),
            fallbackText: _initialsFor(selected.fullName),
          ),
          const SizedBox(width: AppSizes.px8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: adminHeadingColor(theme),
                    fontSize: AppFontSizes.size11,
                    fontWeight: AppFontWeights.bold,
                    height: AppTextHeights.line1_4,
                  ),
                ),
                if (contact != null) ...[
                  const SizedBox(height: AppSizes.px1),
                  Text(
                    contact,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: adminMutedColor(theme),
                      fontSize: AppFontSizes.size9,
                      height: AppTextHeights.line1_4,
                    ),
                  ),
                ],
                const SizedBox(height: AppSizes.px4),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xxs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _CustomerTag(
                      label: selected.isRegistered
                          ? S.posCustomerRegistered
                          : S.posCustomerWalkIn,
                      color: selected.isRegistered
                          ? AppColor.trendPositive
                          : AppColor.adminInfo,
                      surface: selected.isRegistered
                          ? AppColor.trendPositiveSurface
                          : AppColor.adminInfoSurface,
                    ),
                    if (selected.isVip)
                      _CustomerTag(
                        label: S.posCustomerVip,
                        color: AppColor.adminWarning,
                        surface: AppColor.adminWarningSurface,
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSizes.px2),
          if (compact)
            IconButton(
              tooltip: S.posCustomerChange,
              onPressed: enabled ? onChoose : null,
              style: IconButton.styleFrom(
                fixedSize: const Size(24, 24),
                padding: EdgeInsets.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                foregroundColor: foreground,
              ),
              icon: const AppIcon(AppIcons.edit01, size: AppSizes.px13),
            )
          else
            TextButton(
              onPressed: enabled ? onChoose : null,
              style: TextButton.styleFrom(
                minimumSize: const Size(0, 28),
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                foregroundColor: foreground,
              ),
              child: Text(
                S.posCustomerChange,
                style: const TextStyle(
                  fontSize: AppFontSizes.size9,
                  fontWeight: AppFontWeights.semiBold,
                ),
              ),
            ),
          IconButton(
            tooltip: S.posCustomerRemove,
            onPressed: enabled ? onClear : null,
            style: IconButton.styleFrom(
              fixedSize: const Size(28, 28),
              padding: EdgeInsets.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            icon: AppIcon(
              AppIcons.delete01,
              size: AppSizes.px14,
              color: enabled
                  ? adminMutedColor(theme)
                  : adminMutedColor(theme).withValues(alpha: .4),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyCustomerCard extends StatelessWidget {
  const _EmptyCustomerCard({
    required this.enabled,
    required this.compact,
    required this.onTap,
  });

  final bool enabled;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Material(
      color: adminFlagBackground(
        theme,
        AppColor.adminAccent,
        AppColor.adminAccentSurface,
      ),
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.xs),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color: AppColor.adminAccent.withValues(alpha: .28),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: AppSizes.px28,
                height: AppSizes.px28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  shape: BoxShape.circle,
                ),
                child: AppIcon(
                  AppIcons.userAdd01,
                  size: AppSizes.px14,
                  color: adminFlagForeground(theme, AppColor.adminAccent),
                ),
              ),
              SizedBox(width: compact ? AppSizes.px4 : AppSizes.px8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      S.posCustomerChoose,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: adminHeadingColor(theme),
                        fontSize: AppFontSizes.size10,
                        fontWeight: AppFontWeights.bold,
                        height: AppTextHeights.line1_4,
                      ),
                    ),
                    const SizedBox(height: AppSizes.px1),
                    Text(
                      S.posCustomerNoneHint,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: adminMutedColor(theme),
                        fontSize: AppFontSizes.size8,
                        height: AppTextHeights.line1_4,
                      ),
                    ),
                  ],
                ),
              ),
              if (!compact) const SizedBox(width: AppSizes.px6),
              AppIcon(
                rtl ? AppIcons.arrowLeft01 : AppIcons.arrowRight01,
                size: AppSizes.px15,
                color: adminMutedColor(theme),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CustomerTag extends StatelessWidget {
  const _CustomerTag({
    required this.label,
    required this.color,
    required this.surface,
  });

  final String label;
  final Color color;
  final Color surface;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: adminFlagBackground(theme, color, surface),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: color.withValues(alpha: .22)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: adminFlagForeground(theme, color),
          fontSize: AppFontSizes.size7_5,
          fontWeight: AppFontWeights.bold,
          height: AppTextHeights.line1_4,
        ),
      ),
    );
  }
}

// ignore: unused_element
class _DineInHeader extends StatelessWidget {
  const _DineInHeader();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Container(
          width: AppSizes.px24,
          height: AppSizes.px24,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: adminFlagBackground(
              theme,
              AppColor.adminAccent,
              AppColor.adminAccentSurface,
            ),
            shape: BoxShape.circle,
          ),
          child: AppIcon(
            AppIcons.store01,
            size: AppSizes.px13,
            color: adminFlagForeground(theme, AppColor.adminAccent),
          ),
        ),
        const SizedBox(width: AppSizes.px6),
        Expanded(
          child: Text(
            S.posDineIn,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: adminHeadingColor(theme),
              fontSize: AppFontSizes.size10,
              fontWeight: AppFontWeights.bold,
            ),
          ),
        ),
        const SizedBox(width: AppSizes.px4),
        Text(
          S.posOptionalBadge,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: adminMutedColor(theme),
            fontSize: AppFontSizes.size7_5,
            fontWeight: AppFontWeights.semiBold,
          ),
        ),
      ],
    );
  }
}

// ignore: unused_element
class _TableCard extends StatelessWidget {
  const _TableCard({
    required this.state,
    required this.enabled,
    required this.compact,
    required this.onChoose,
    required this.onClear,
    required this.onRefresh,
  });

  final PosState state;
  final bool enabled;
  final bool compact;
  final VoidCallback onChoose;
  final VoidCallback onClear;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final selected = state.selectedTable;
    if (selected != null) {
      return _SelectedTableCard(
        table: selected,
        enabled: enabled,
        compact: compact,
        onChange: onChoose,
        onClear: onClear,
      );
    }
    if (state.tablesFailure != null && state.tables.isEmpty) {
      return _TableNotice(
        icon: AppIcons.alert,
        message: posTablesFailureMessage(state.tablesFailure),
        hint: S.posNoTablesHint,
        actionLabel: S.retry,
        onAction: enabled ? onRefresh : null,
      );
    }
    if (state.isLoadingTables && state.tables.isEmpty) {
      return _TableNotice(
        icon: AppIcons.table01,
        message: S.posChooseTable,
        hint: S.posTableOptionalHint,
        busy: true,
      );
    }
    if (state.tables.isEmpty) {
      return _TableNotice(
        icon: AppIcons.table01,
        message: S.posNoTables,
        hint: S.posNoTablesHint,
        actionLabel: S.refresh,
        onAction: enabled ? onRefresh : null,
      );
    }
    return _EmptyTableCard(enabled: enabled, onTap: onChoose);
  }
}

class _SelectedTableCard extends StatelessWidget {
  const _SelectedTableCard({
    required this.table,
    required this.enabled,
    required this.compact,
    required this.onChange,
    required this.onClear,
  });

  final DiningTable table;
  final bool enabled;
  final bool compact;
  final VoidCallback onChange;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final statusColor = diningTableStatusColor(table.status);
    final order = table.activeOrder;

    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(9, 8, 4, 8),
      decoration: BoxDecoration(
        color: adminFlagBackground(
          theme,
          AppColor.adminAccent,
          AppColor.adminAccentSurface,
        ),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColor.adminAccent.withValues(alpha: .28)),
      ),
      child: Row(
        children: [
          Container(
            width: AppSizes.px30,
            height: AppSizes.px30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: adminFlagBackground(
                theme,
                statusColor,
                diningTableStatusSurface(table.status),
              ),
              shape: BoxShape.circle,
            ),
            child: AppIcon(
              diningTableStatusIcon(table.status),
              size: AppSizes.px15,
              color: adminFlagForeground(theme, statusColor),
            ),
          ),
          const SizedBox(width: AppSizes.px4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        table.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: adminHeadingColor(theme),
                          fontSize: AppFontSizes.size10,
                          fontWeight: AppFontWeights.bold,
                          height: AppTextHeights.line1_4,
                        ),
                      ),
                    ),
                    if (!compact) ...[
                      const SizedBox(width: AppSizes.px2),
                      Flexible(
                        child: AdminStatusBadge(
                          label: diningTableStatusLabel(table.status),
                          color: statusColor,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: AppSizes.px1),
                Text(
                  '${diningAreaLabel(table.area)} • '
                  '${S.tableCapacity(table.capacity)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: adminMutedColor(theme),
                    fontSize: AppFontSizes.size9,
                    height: AppTextHeights.line1_4,
                  ),
                ),
                if (order != null) ...[
                  const SizedBox(height: AppSizes.px2),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          '${S.posTableOrderOpen(order.orderNumber)} • '
                          '${posAmount(order.grandTotal)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: adminSubtleColor(theme),
                            fontSize: AppFontSizes.size8_5,
                            height: AppTextHeights.line1_4,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSizes.px4),
                      CurrencyIcon(
                        size: AppSizes.px10,
                        color: adminSubtleColor(theme),
                      ),
                    ],
                  ),
                ] else ...[
                  const SizedBox(height: AppSizes.px1),
                  Text(
                    S.posTableSelectedHint,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: adminMutedColor(theme),
                      fontSize: AppFontSizes.size8_5,
                      height: AppTextHeights.line1_4,
                    ),
                  ),
                ],
                if (compact) ...[
                  const SizedBox(height: AppSizes.px2),
                  AdminStatusBadge(
                    label: diningTableStatusLabel(table.status),
                    color: statusColor,
                  ),
                ],
              ],
            ),
          ),
          if (compact)
            IconButton(
              tooltip: S.posChangeTable,
              onPressed: enabled ? onChange : null,
              style: IconButton.styleFrom(
                fixedSize: const Size(24, 24),
                padding: EdgeInsets.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                foregroundColor: adminFlagForeground(
                  theme,
                  AppColor.adminAccent,
                ),
              ),
              icon: const AppIcon(AppIcons.edit01, size: AppSizes.px13),
            )
          else
            TextButton(
              onPressed: enabled ? onChange : null,
              style: TextButton.styleFrom(
                minimumSize: const Size(0, 24),
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                foregroundColor: adminFlagForeground(
                  theme,
                  AppColor.adminAccent,
                ),
              ),
              child: Text(
                S.posChangeTable,
                style: const TextStyle(
                  fontSize: AppFontSizes.size9,
                  fontWeight: AppFontWeights.semiBold,
                ),
              ),
            ),
          IconButton(
            tooltip: S.posClearTable,
            onPressed: enabled ? onClear : null,
            style: IconButton.styleFrom(
              fixedSize: const Size(24, 24),
              padding: EdgeInsets.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            icon: AppIcon(
              AppIcons.delete01,
              size: AppSizes.px14,
              color: enabled
                  ? adminMutedColor(theme)
                  : adminMutedColor(theme).withValues(alpha: .4),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyTableCard extends StatelessWidget {
  const _EmptyTableCard({required this.enabled, required this.onTap});

  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Material(
      color: adminFlagBackground(
        theme,
        AppColor.adminAccent,
        AppColor.adminAccentSurface,
      ),
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        key: const Key('pos-choose-table'),
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.xs),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color: AppColor.adminAccent.withValues(alpha: .28),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: AppSizes.px28,
                height: AppSizes.px28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  shape: BoxShape.circle,
                ),
                child: AppIcon(
                  AppIcons.table01,
                  size: AppSizes.px14,
                  color: adminFlagForeground(theme, AppColor.adminAccent),
                ),
              ),
              const SizedBox(width: AppSizes.px8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      S.posChooseTable,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: adminHeadingColor(theme),
                        fontSize: AppFontSizes.size10,
                        fontWeight: AppFontWeights.bold,
                        height: AppTextHeights.line1_4,
                      ),
                    ),
                    const SizedBox(height: AppSizes.px1),
                    Text(
                      S.posTableOptionalHint,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: adminMutedColor(theme),
                        fontSize: AppFontSizes.size8,
                        height: AppTextHeights.line1_4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSizes.px6),
              AppIcon(
                rtl ? AppIcons.arrowLeft01 : AppIcons.arrowRight01,
                size: AppSizes.px15,
                color: adminMutedColor(theme),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TableNotice extends StatelessWidget {
  const _TableNotice({
    required this.icon,
    required this.message,
    required this.hint,
    this.actionLabel,
    this.onAction,
    this.busy = false,
  });

  final IconData icon;
  final String message;
  final String hint;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: adminTintedSurfaceColor(theme),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: adminControlBorderColor(theme)),
      ),
      child: Row(
        children: [
          AppIcon(icon, size: AppSizes.px16, color: adminMutedColor(theme)),
          const SizedBox(width: AppSizes.px8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  message,
                  style: TextStyle(
                    color: adminHeadingColor(theme),
                    fontSize: AppFontSizes.size10_5,
                    fontWeight: AppFontWeights.bold,
                    height: AppTextHeights.line1_4,
                  ),
                ),
                const SizedBox(height: AppSizes.px1),
                Text(
                  hint,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: adminMutedColor(theme),
                    fontSize: AppFontSizes.size8_5,
                    height: AppTextHeights.line1_4,
                  ),
                ),
              ],
            ),
          ),
          if (busy) ...[
            const SizedBox(width: AppSizes.px8),
            const SizedBox(
              width: AppSizes.px14,
              height: AppSizes.px14,
              child: CircularProgressIndicator(strokeWidth: AppSizes.px2),
            ),
          ] else if (onAction != null && actionLabel != null) ...[
            const SizedBox(width: AppSizes.px6),
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                minimumSize: const Size(0, 28),
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                actionLabel!,
                style: const TextStyle(
                  fontSize: AppFontSizes.size9,
                  fontWeight: AppFontWeights.semiBold,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PaymentSelector extends StatelessWidget {
  const _PaymentSelector({
    required this.state,
    required this.cashController,
    required this.cardController,
    required this.cashReceivedController,
    required this.cashFocus,
    required this.cardFocus,
    required this.cashReceivedFocus,
    required this.enabled,
    required this.onModeChanged,
    required this.onSplitCashChanged,
    required this.onSplitCardChanged,
    required this.onCashReceivedChanged,
    required this.onQuickCashSelected,
  });

  final PosState state;
  final TextEditingController cashController;
  final TextEditingController cardController;
  final TextEditingController cashReceivedController;
  final FocusNode cashFocus;
  final FocusNode cardFocus;
  final FocusNode cashReceivedFocus;
  final bool enabled;
  final ValueChanged<PosPaymentMode> onModeChanged;
  final ValueChanged<String> onSplitCashChanged;
  final ValueChanged<String> onSplitCardChanged;
  final ValueChanged<String> onCashReceivedChanged;
  final ValueChanged<double> onQuickCashSelected;

  static const _quickDenominations = <double>[50, 100, 200, 500];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (state.paymentMethods.isEmpty) {
      return Text(
        S.posPaymentRequired,
        style: const TextStyle(
          color: AppColor.errorColor,
          fontSize: AppFontSizes.size9_5,
        ),
      );
    }

    final error = _splitError();
    final usesCash =
        state.paymentMode == PosPaymentMode.cash ||
        state.paymentMode == PosPaymentMode.split;
    final cashChangeLabel = state.cashRemainingDue > 0
        ? S.posCashRemainingLabel
        : S.posCashChangeLabel;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: [
            if (state.cashMethod != null)
              _PaymentChip(
                label: S.posPayCash,
                icon: AppIcons.coins01,
                selected: state.paymentMode == PosPaymentMode.cash,
                onTap: enabled
                    ? () => onModeChanged(PosPaymentMode.cash)
                    : null,
              ),
            if (state.cardMethod != null)
              _PaymentChip(
                label: S.posPayCard,
                icon: AppIcons.creditCard,
                selected: state.paymentMode == PosPaymentMode.card,
                onTap: enabled
                    ? () => onModeChanged(PosPaymentMode.card)
                    : null,
              ),
            if (state.canSplitPayment)
              _PaymentChip(
                label: S.posPaySplit,
                icon: AppIcons.invoice01,
                selected: state.paymentMode == PosPaymentMode.split,
                onTap: enabled
                    ? () => onModeChanged(PosPaymentMode.split)
                    : null,
              ),
          ],
        ),
        if (state.paymentMode == PosPaymentMode.split) ...[
          const SizedBox(height: AppSizes.px10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: CurrencyInputRow(
                  iconSize: 12,
                  child: TextField(
                    key: const Key('pos-split-cash'),
                    controller: cashController,
                    focusNode: cashFocus,
                    enabled: enabled,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: onSplitCashChanged,
                    style: TextStyle(
                      color: adminBodyColor(theme),
                      fontSize: AppFontSizes.size11,
                    ),
                    decoration: _posFieldDecoration(
                      context,
                      label: S.posSplitCashLabel,
                      hint: '0',
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSizes.px8),
              Expanded(
                child: CurrencyInputRow(
                  iconSize: 12,
                  child: TextField(
                    key: const Key('pos-split-card'),
                    controller: cardController,
                    focusNode: cardFocus,
                    enabled: enabled,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: onSplitCardChanged,
                    style: TextStyle(
                      color: adminBodyColor(theme),
                      fontSize: AppFontSizes.size11,
                    ),
                    decoration: _posFieldDecoration(
                      context,
                      label: S.posSplitCardLabel,
                      hint: '0',
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSizes.px6),
          Text(
            error ?? S.posSplitHint,
            style: TextStyle(
              color: error == null
                  ? adminSubtleColor(theme)
                  : AppColor.errorColor,
              fontSize: AppFontSizes.size8_5,
              height: AppTextHeights.line1_45,
            ),
          ),
        ],
        if (usesCash) ...[
          const SizedBox(height: AppSizes.px10),
          Row(
            children: [
              Expanded(
                child: _PaymentFieldLabel(label: S.posCashReceivedLabel),
              ),
              const SizedBox(width: AppSizes.px8),
              Expanded(child: _PaymentFieldLabel(label: cashChangeLabel)),
            ],
          ),
          const SizedBox(height: AppSizes.px4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: SizedBox(
                  height: AppSizes.px48,
                  child: TextField(
                    key: const Key('pos-cash-received'),
                    controller: cashReceivedController,
                    focusNode: cashReceivedFocus,
                    enabled: enabled,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: onCashReceivedChanged,
                    style: TextStyle(
                      color: adminBodyColor(theme),
                      fontSize: AppFontSizes.size11,
                    ),
                    decoration: _posFieldDecoration(
                      context,
                      label: S.posCashReceivedLabel,
                      hint: '0',
                      showLabel: false,
                      fixedHeight: true,
                      suffixIcon: Padding(
                        padding: const EdgeInsetsDirectional.only(
                          start: AppSpacing.sm,
                          end: AppSpacing.md,
                        ),
                        child: CurrencyIcon(
                          size: AppSizes.px14,
                          color: adminMutedColor(theme),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSizes.px8),
              Expanded(child: _CashChangeBox(state: state)),
            ],
          ),
          const SizedBox(height: AppSizes.px6),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              for (final amount in _quickDenominations)
                _QuickCashChip(
                  amount: amount,
                  selected: state.cashReceivedAmount == amount,
                  enabled: enabled,
                  onTap: () => onQuickCashSelected(amount),
                ),
            ],
          ),
        ],
      ],
    );
  }

  String? _splitError() {
    if (!state.canSplitPayment) return S.posSplitUnavailable;
    if (state.cartTotal <= 0) return null;
    if (state.splitCashAmount <= 0) return S.posSplitAmountRequired;
    if (state.splitCardAmount <= 0) return S.posSplitCardRequired;
    return null;
  }
}

String _initialsFor(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .take(2);
  final buffer = StringBuffer();
  for (final part in parts) {
    buffer.write(part.substring(0, 1));
  }
  return buffer.toString().toUpperCase();
}

class _PaymentFieldLabel extends StatelessWidget {
  const _PaymentFieldLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Text(
    label,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(
      color: adminMutedColor(Theme.of(context)),
      fontSize: AppFontSizes.size9_5,
      fontWeight: AppFontWeights.semiBold,
    ),
  );
}

class _PaymentChip extends StatelessWidget {
  const _PaymentChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final foreground = selected
        ? adminFlagForeground(theme, AppColor.adminAccent)
        : adminBodyColor(theme);
    return Material(
      color: selected
          ? adminFlagBackground(
              theme,
              AppColor.adminAccent,
              AppColor.adminAccentSurface,
            )
          : theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xs,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color: selected
                  ? AppColor.adminAccent.withValues(alpha: .45)
                  : adminControlBorderColor(theme),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppIcon(icon, size: AppSizes.px13, color: foreground),
              const SizedBox(width: AppSizes.px6),
              Text(
                label,
                style: TextStyle(
                  color: foreground,
                  fontSize: AppFontSizes.size9_5,
                  fontWeight: selected
                      ? AppFontWeights.bold
                      : AppFontWeights.medium,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CheckoutError extends StatelessWidget {
  const _CheckoutError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppColor.errorColor.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColor.errorColor.withValues(alpha: .22)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AppIcon(
            AppIcons.alert,
            size: AppSizes.px14,
            color: AppColor.errorColor,
          ),
          const SizedBox(width: AppSizes.px6),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: AppColor.errorColor,
                fontSize: AppFontSizes.size9_5,
                height: AppTextHeights.line1_5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Totals extends StatelessWidget {
  const _Totals({required this.state, required this.summary});

  final PosState state;
  final PosCartSummary summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        if (summary.hasDiscount) ...[
          _TotalRow(label: S.posBeforeDiscount, money: summary.beforeDiscount),
          const SizedBox(height: AppSizes.px4),
          _TotalRow(
            label: S.posDiscount,
            money: summary.discount,
            negative: true,
            valueColor: AppColor.trendPositive,
          ),
          const SizedBox(height: AppSizes.px4),
          _TotalRow(label: S.posAfterDiscount, money: summary.subtotal),
        ] else
          _TotalRow(label: S.posSubtotal, money: summary.subtotal),
        if (summary.tax > 0) ...[
          const SizedBox(height: AppSizes.px4),
          _TotalRow(label: S.posTax, money: summary.tax),
        ] else if (summary.vat > 0) ...[
          const SizedBox(height: AppSizes.px4),
          _TotalRow(label: S.posVatIncluded, money: summary.vat),
        ],
        if (state.taxIncluded && state.taxRate > 0) ...[
          const SizedBox(height: AppSizes.px4),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              S.posTaxIncludedNote,
              style: TextStyle(
                color: adminSubtleColor(theme),
                fontSize: AppFontSizes.size8_5,
              ),
            ),
          ),
        ],
        const SizedBox(height: AppSizes.px8),
        Divider(height: 1, color: adminRowBorderColor(theme)),
        const SizedBox(height: AppSizes.px8),
        Row(
          children: [
            Text(
              S.posTotal,
              style: TextStyle(
                color: adminHeadingColor(theme),
                fontSize: AppFontSizes.size12,
                fontWeight: AppFontWeights.bold,
              ),
            ),
            const Spacer(),
            _MoneyValue(
              amount: summary.total,
              style: TextStyle(
                color: adminFlagForeground(theme, AppColor.adminAccent),
                fontSize: AppFontSizes.size17,
                fontWeight: AppFontWeights.bold,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _TotalRow extends StatelessWidget {
  const _TotalRow({
    required this.label,
    required this.money,
    this.negative = false,
    this.valueColor,
  });

  final String label;
  final double money;

  /// سطر الخصم: إشارة الطرح تسبق الرقم، والعلامة تبقى الملاصقة له.
  final bool negative;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: adminMutedColor(theme),
              fontSize: AppFontSizes.size10,
            ),
          ),
        ),
        const SizedBox(width: AppSizes.px8),
        _MoneyValue(
          amount: money,
          negative: negative,
          style: TextStyle(
            color: valueColor ?? adminBodyColor(theme),
            fontSize: AppFontSizes.size10,
            fontWeight: AppFontWeights.semiBold,
          ),
        ),
      ],
    );
  }
}

/// رقم مبلغ بلا كلمة عملة، وعلامة الريال ملاصقة له من جهة القراءة.
class _MoneyValue extends StatelessWidget {
  const _MoneyValue({
    required this.amount,
    required this.style,
    this.negative = false,
  });

  final double amount;
  final TextStyle style;
  final bool negative;

  @override
  Widget build(BuildContext context) {
    final fontSize = style.fontSize ?? AppFontSizes.size12;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            '${negative ? '- ' : ''}${posAmount(amount)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        ),
        const SizedBox(width: AppSizes.px4),
        CurrencyIcon(
          size: (fontSize + 1).clamp(10.0, 20.0),
          color:
              style.color ??
              DefaultTextStyle.of(context).style.color ??
              AppColor.greyColor,
        ),
      ],
    );
  }
}

class _CheckoutHint extends StatelessWidget {
  const _CheckoutHint({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppIcon(
          AppIcons.informationCircle,
          size: AppSizes.px13,
          color: adminFlagForeground(theme, AppColor.adminWarning),
        ),
        const SizedBox(width: AppSizes.px6),
        Expanded(
          child: Text(
            message,
            style: TextStyle(
              color: adminFlagForeground(theme, AppColor.adminWarning),
              fontSize: AppFontSizes.size9,
              height: AppTextHeights.line1_45,
            ),
          ),
        ),
      ],
    );
  }
}

class _CheckoutButton extends StatelessWidget {
  const _CheckoutButton({
    required this.state,
    required this.summary,
    required this.onCheckout,
  });

  final PosState state;
  final PosCartSummary summary;
  final VoidCallback onCheckout;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: AppSizes.px44,
      child: FilledButton(
        key: const Key('pos-checkout'),
        onPressed: state.isPlacingOrder ? null : onCheckout,
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        ),
        child: state.isPlacingOrder
            ? Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(
                    width: AppSizes.px16,
                    height: AppSizes.px16,
                    child: CircularProgressIndicator(
                      strokeWidth: AppSizes.px2,
                      color: AppColor.whiteColor,
                    ),
                  ),
                  const SizedBox(width: AppSizes.px8),
                  Text(
                    S.posPlacingOrder,
                    style: const TextStyle(
                      fontSize: AppFontSizes.size11,
                      fontWeight: AppFontWeights.semiBold,
                    ),
                  ),
                ],
              )
            : Row(
                children: [
                  const AppIcon(
                    AppIcons.tick02,
                    size: AppSizes.px16,
                    color: AppColor.whiteColor,
                  ),
                  const SizedBox(width: AppSizes.px8),
                  Flexible(
                    child: Text(
                      S.posPlaceOrder,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: AppFontSizes.size11_5,
                        fontWeight: AppFontWeights.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSizes.px8),
                  _MoneyValue(
                    amount: summary.total,
                    style: const TextStyle(
                      fontSize: AppFontSizes.size11_5,
                      fontWeight: AppFontWeights.bold,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _CashChangeBox extends StatelessWidget {
  const _CashChangeBox({required this.state});

  final PosState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasChange = state.cashChangeDue > 0;
    final hasRemaining = state.cashRemainingDue > 0;
    final amount = hasRemaining ? state.cashRemainingDue : state.cashChangeDue;

    final Color accent;
    final Color surface;
    if (hasChange) {
      accent = AppColor.trendPositive;
      surface = AppColor.trendPositiveSurface;
    } else if (hasRemaining) {
      accent = AppColor.adminWarning;
      surface = AppColor.adminWarningSurface;
    } else {
      accent = AppColor.adminAccent;
      surface = AppColor.adminAccentSurface;
    }

    return Container(
      key: const Key('pos-cash-change-box'),
      height: AppSizes.px40,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      decoration: BoxDecoration(
        color: hasChange || hasRemaining
            ? adminFlagBackground(theme, accent, surface)
            : adminTintedSurfaceColor(theme),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: hasChange || hasRemaining
              ? accent.withValues(alpha: .35)
              : adminControlBorderColor(theme),
        ),
      ),
      child: Row(
        children: [
          const Spacer(),
          Flexible(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    posAmount(amount),
                    key: const Key('pos-cash-change-value'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      color: hasChange || hasRemaining
                          ? adminFlagForeground(theme, accent)
                          : adminHeadingColor(theme),
                      fontSize: AppFontSizes.size12_5,
                      fontWeight: AppFontWeights.bold,
                      height: AppTextHeights.line1_35,
                    ),
                  ),
                ),
                const SizedBox(width: AppSizes.px6),
                CurrencyIcon(
                  size: AppSizes.px14,
                  color: hasChange || hasRemaining
                      ? adminFlagForeground(theme, accent)
                      : adminHeadingColor(theme),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickCashChip extends StatelessWidget {
  const _QuickCashChip({
    required this.amount,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final double amount;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = posMoneyInput(amount);
    final foreground = selected
        ? adminFlagForeground(theme, AppColor.adminAccent)
        : adminBodyColor(theme);
    return Material(
      key: Key('pos-quick-cash-${amount.toInt()}'),
      color: selected
          ? adminFlagBackground(
              theme,
              AppColor.adminAccent,
              AppColor.adminAccentSurface,
            )
          : theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xxs,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.sm),
            border: Border.all(
              color: selected
                  ? AppColor.adminAccent.withValues(alpha: .45)
                  : adminControlBorderColor(theme),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: foreground,
              fontSize: AppFontSizes.size8_5,
              fontWeight: selected
                  ? AppFontWeights.bold
                  : AppFontWeights.semiBold,
            ),
          ),
        ),
      ),
    );
  }
}

class _HoldOrderButton extends StatelessWidget {
  const _HoldOrderButton({required this.canHold, required this.onHold});

  final bool canHold;
  final VoidCallback? onHold;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final enabled = canHold && onHold != null;
    final foreground = enabled
        ? adminHeadingColor(theme)
        : adminMutedColor(theme).withValues(alpha: .5);

    return SizedBox(
      width: double.infinity,
      height: AppSizes.px44,
      child: OutlinedButton(
        key: const Key('pos-hold-order'),
        onPressed: enabled ? onHold : null,
        style: OutlinedButton.styleFrom(
          foregroundColor: foreground,
          side: BorderSide(
            color: enabled
                ? adminControlBorderColor(theme)
                : adminControlBorderColor(theme).withValues(alpha: .45),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AppIcon(AppIcons.pause, size: AppSizes.px15, color: foreground),
            const SizedBox(width: AppSizes.px6),
            Flexible(
              child: Text(
                S.posHoldOrder,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: foreground,
                  fontSize: AppFontSizes.size10_5,
                  fontWeight: AppFontWeights.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeldOrdersInlineList extends StatelessWidget {
  const _HeldOrdersInlineList({
    required this.state,
    required this.onResume,
    required this.onDiscard,
  });

  final PosState state;
  final ValueChanged<String> onResume;
  final ValueChanged<String> onDiscard;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 14, 4),
          child: Row(
            children: [
              AppIcon(
                AppIcons.clock01,
                size: AppSizes.px14,
                color: adminFlagForeground(theme, AppColor.adminWarning),
              ),
              const SizedBox(width: AppSizes.px6),
              Expanded(
                child: Text(
                  S.posHeldOrders,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: adminHeadingColor(theme),
                    fontSize: AppFontSizes.size10_5,
                    fontWeight: AppFontWeights.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.xs,
            ),
            itemCount: state.heldOrders.length,
            separatorBuilder: (_, _) => const SizedBox(height: AppSizes.px8),
            itemBuilder: (context, index) {
              final held = state.heldOrders[index];
              return _HeldOrderTile(
                held: held,
                state: state,
                onResume: () => onResume(held.id),
                onDiscard: () => onDiscard(held.id),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _HeldOrdersDialog extends StatelessWidget {
  const _HeldOrdersDialog({
    required this.state,
    required this.onResume,
    required this.onDiscard,
  });

  final PosState state;
  final ValueChanged<String> onResume;
  final ValueChanged<String> onDiscard;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      titlePadding: const EdgeInsetsDirectional.fromSTEB(18, 16, 12, 8),
      contentPadding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      title: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  S.posHeldOrders,
                  style: TextStyle(
                    color: adminHeadingColor(theme),
                    fontSize: AppFontSizes.size14,
                    fontWeight: AppFontWeights.bold,
                  ),
                ),
                const SizedBox(height: AppSizes.px2),
                Text(
                  S.posHeldOrdersSubtitle,
                  style: TextStyle(
                    color: adminMutedColor(theme),
                    fontSize: AppFontSizes.size9_5,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: S.close,
            onPressed: () => Navigator.of(context).pop(),
            icon: AppIcon(
              AppIcons.cancel01,
              size: AppSizes.px16,
              color: adminMutedColor(theme),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: AppDimensions.dialogFormWidth,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: AppSizes.px380),
          child: state.heldOrders.isEmpty
              ? Center(child: Text(S.posNoHeldOrders))
              : ListView.separated(
                  shrinkWrap: true,
                  itemCount: state.heldOrders.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSizes.px8),
                  itemBuilder: (context, index) {
                    final held = state.heldOrders[index];
                    return _HeldOrderTile(
                      held: held,
                      state: state,
                      onResume: () => onResume(held.id),
                      onDiscard: () => onDiscard(held.id),
                    );
                  },
                ),
        ),
      ),
    );
  }
}

class _HeldOrderTile extends StatelessWidget {
  const _HeldOrderTile({
    required this.held,
    required this.state,
    required this.onResume,
    required this.onDiscard,
  });

  final PosHeldOrder held;
  final PosState state;
  final VoidCallback onResume;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final language = AppLocale.instance.language;
    final summary = held.summary(
      taxRate: state.taxRate,
      taxIncluded: state.taxIncluded,
    );
    final itemsPreview = held.cart
        .map(
          (line) =>
              '${localizeDigits('${line.quantity}')}× ${line.product.nameFor(language)}',
        )
        .join(' ، ');
    final meta = <String>[
      posClock(held.heldAt),
      if (held.customer != null) held.customer!.displayName(language),
      if (held.tableName != null && held.tableName!.trim().isNotEmpty)
        held.tableName!,
    ].join(' • ');

    return Container(
      key: Key('pos-held-order-${held.number}'),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: adminTintedSurfaceColor(theme),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: adminCardBorderColor(theme)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  localizeDigits(S.posHeldOrderLabel(held.number)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: adminHeadingColor(theme),
                    fontSize: AppFontSizes.size10_5,
                    fontWeight: AppFontWeights.bold,
                  ),
                ),
              ),
              const SizedBox(width: AppSizes.px8),
              Text(
                posAmount(summary.total),
                style: TextStyle(
                  color: adminFlagForeground(theme, AppColor.adminAccent),
                  fontSize: AppFontSizes.size10_5,
                  fontWeight: AppFontWeights.bold,
                ),
              ),
              const SizedBox(width: AppSizes.px4),
              CurrencyIcon(
                size: AppSizes.px9,
                color: adminFlagForeground(theme, AppColor.adminAccent),
              ),
            ],
          ),
          if (meta.isNotEmpty) ...[
            const SizedBox(height: AppSizes.px2),
            Text(
              meta,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: adminMutedColor(theme),
                fontSize: AppFontSizes.size8_5,
              ),
            ),
          ],
          const SizedBox(height: AppSizes.px4),
          Text(
            itemsPreview,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: adminBodyColor(theme),
              fontSize: AppFontSizes.size9_5,
              height: AppTextHeights.line1_35,
            ),
          ),
          const SizedBox(height: AppSizes.px8),
          Row(
            children: [
              Expanded(
                child: FilledButton.tonal(
                  key: Key('pos-resume-held-${held.number}'),
                  onPressed: onResume,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 30),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                    ),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const AppIcon(AppIcons.play, size: AppSizes.px13),
                      const SizedBox(width: AppSizes.px4),
                      Flexible(
                        child: Text(
                          S.posResumeOrder,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: AppFontSizes.size9_5,
                            fontWeight: AppFontWeights.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: AppSizes.px6),
              IconButton(
                key: Key('pos-discard-held-${held.number}'),
                tooltip: S.posDiscardHeldOrder,
                onPressed: onDiscard,
                style: IconButton.styleFrom(
                  fixedSize: const Size(30, 30),
                  padding: EdgeInsets.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: AppIcon(
                  AppIcons.delete01,
                  size: AppSizes.px14,
                  color: adminMutedColor(theme),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
