import 'package:flutter/services.dart';

import 'pos_company_dialog.dart';

import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/utils/localized_digits.dart';
import 'package:admin_app/features/pos/domain/entities/pos_cart.dart';
import 'package:admin_app/features/pos/presentation/manager/pos_cubit.dart';
import 'package:admin_app/features/pos/presentation/manager/pos_state.dart';
import 'package:admin_app/features/pos/presentation/widgets/pos_checkout_surface.dart';
import 'package:admin_app/features/pos/presentation/widgets/pos_format.dart';
import 'package:admin_app/shared/widgets/admin_dialog_chrome.dart';

/// Coordinates keyboard entry and checkout callbacks for the cashier dialog.
/// The visual surface only reports intent; all validation and order creation
/// continue through [PosCubit].
class PosCheckoutDialog extends StatefulWidget {
  const PosCheckoutDialog({
    super.key,
    required this.state,
    required this.onClose,
    required this.onPaymentModeChanged,
    required this.onCashReceivedChanged,
    required this.onSplitCashChanged,
    required this.onCheckout,
    this.onBuyerChanged,
  });

  final PosState state;
  final ValueChanged<Map<String, dynamic>?>? onBuyerChanged;
  final VoidCallback? onClose;
  final ValueChanged<PosPaymentMode> onPaymentModeChanged;
  final ValueChanged<double> onCashReceivedChanged;
  final ValueChanged<double> onSplitCashChanged;
  final Future<PosCheckoutOutcome> Function() onCheckout;

  @override
  State<PosCheckoutDialog> createState() => _PosCheckoutDialogState();
}

class _PosCheckoutDialogState extends State<PosCheckoutDialog> {
  late final FocusNode _keyboardFocus;
  String _amountText = '';
  String? _error;
  Map<String, dynamic>? _buyer;

  PosState get _state => widget.state;

  double get _activeAmount => switch (_state.paymentMode) {
    PosPaymentMode.cash => _state.cashReceivedAmount,
    PosPaymentMode.card => 0,
    PosPaymentMode.split => _state.splitCashAmount,
  };

  @override
  void initState() {
    super.initState();
    _keyboardFocus = FocusNode(debugLabel: 'POS payment keypad');
    _amountText = posMoneyInput(_activeAmount);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_state.isPlacingOrder) _keyboardFocus.requestFocus();
    });
  }

  @override
  void didUpdateWidget(covariant PosCheckoutDialog oldWidget) {
    super.didUpdateWidget(oldWidget);
    final modeChanged = oldWidget.state.paymentMode != _state.paymentMode;
    final oldAmount = switch (oldWidget.state.paymentMode) {
      PosPaymentMode.cash => oldWidget.state.cashReceivedAmount,
      PosPaymentMode.card => 0,
      PosPaymentMode.split => oldWidget.state.splitCashAmount,
    };
    final amountChanged = _activeAmount != oldAmount;
    if (modeChanged || amountChanged) {
      final draft = posParseAmount(_amountText) ?? 0;
      if (modeChanged || posRound2(draft) != posRound2(_activeAmount)) {
        _amountText = posMoneyInput(_activeAmount);
      }
    }
    if (_state.isPlacingOrder) _keyboardFocus.unfocus();
  }

  @override
  void dispose() {
    _keyboardFocus.dispose();
    super.dispose();
  }

  void _setAmount(String value) {
    if (_state.paymentMode == PosPaymentMode.card) return;
    setState(() {
      _amountText = value;
      _error = null;
    });
    final amount = posRound2(posParseAmount(value) ?? 0);
    if (_state.paymentMode == PosPaymentMode.split) {
      widget.onSplitCashChanged(amount);
      widget.onCashReceivedChanged(amount);
    } else if (_state.paymentMode == PosPaymentMode.cash) {
      widget.onCashReceivedChanged(amount);
    }
  }

  void _appendDigit(String digit) {
    if (_state.paymentMode == PosPaymentMode.card) return;
    final normalized = normalizeDigits(digit);
    if (!RegExp(r'^\d$').hasMatch(normalized)) return;
    final beforeDecimal = _amountText.split('.').first;
    if (_amountText.contains('.') && _amountText.split('.').last.length >= 2) {
      return;
    }
    final next = _amountText.isEmpty || _amountText == '0'
        ? normalized
        : '$beforeDecimal${_amountText.contains('.') ? '.${_amountText.split('.').last}' : ''}$normalized';
    _setAmount(next);
  }

  void _appendDecimal() {
    if (_state.paymentMode == PosPaymentMode.card ||
        _amountText.contains('.')) {
      return;
    }
    _setAmount(_amountText.isEmpty ? '0.' : '$_amountText.');
  }

  void _backspace() {
    if (_amountText.isEmpty) return;
    _setAmount(_amountText.substring(0, _amountText.length - 1));
  }

  void _clearAmount() => _setAmount('');

  void _selectAmount(double amount) {
    _setAmount(normalizeDigits(posMoneyInput(amount)));
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      widget.onClose?.call();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      if (_state.canCheckout) widget.onCheckout();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.backspace) {
      _backspace();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.delete) {
      _clearAmount();
      return KeyEventResult.handled;
    }
    final character = event.character;
    if (character == '.' || character == ',') {
      _appendDecimal();
      return KeyEventResult.handled;
    }
    final normalized = normalizeDigits(character ?? key.keyLabel);
    if (RegExp(r'^\d$').hasMatch(normalized)) {
      _appendDigit(normalized);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Future<void> _submit() async {
    if (!_state.canCheckout) return;
    setState(() => _error = null);
    final outcome = await widget.onCheckout();
    if (!mounted || outcome == PosCheckoutOutcome.success) return;
    setState(() => _error = posCheckoutMessage(outcome));
    if (!_state.isPlacingOrder) _keyboardFocus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final fullScreen = width < AppDimensions.posCheckoutModalMinWidth;
    final content = Focus(
      focusNode: _keyboardFocus,
      onKeyEvent: _handleKey,
      child: PosCheckoutSurface(
        state: _state,
        amountText: localizeDigits(_amountText),
        error: _error,
        onClose: widget.onClose,
        companyName: _buyer?['name'] as String?,
        onCompany: widget.onBuyerChanged == null
            ? null
            : () async {
                final result = await showCompanyDialog(context, _buyer);
                if (!mounted || result == null) return;
                setState(() => _buyer = result.isEmpty ? null : result);
                widget.onBuyerChanged!(_buyer);
                _keyboardFocus.requestFocus();
              },
        onModeChanged: (mode) {
          setState(() => _error = null);
          widget.onPaymentModeChanged(mode);
        },
        onDigit: _appendDigit,
        onDecimal: _appendDecimal,
        onBackspace: _backspace,
        onClear: _clearAmount,
        onExact: () => _selectAmount(_state.cartTotal),
        onQuickAmount: _selectAmount,
        onSubmit: _submit,
      ),
    );
    if (fullScreen) return Dialog.fullscreen(child: content);
    return Dialog(
      backgroundColor: Theme.of(context).colorScheme.surface,
      insetPadding: adminDialogInsetPadding(context),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: AppDimensions.posCheckoutDialogWidth,
          maxHeight: MediaQuery.sizeOf(context).height * .92,
        ),
        child: SizedBox(
          width: AppDimensions.posCheckoutDialogWidth,
          child: content,
        ),
      ),
    );
  }
}
