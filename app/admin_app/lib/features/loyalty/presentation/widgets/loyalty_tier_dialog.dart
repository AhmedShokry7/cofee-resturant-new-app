import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/utils/localized_digits.dart';
import 'package:admin_app/features/loyalty/domain/entities/admin_loyalty_tier_threshold.dart';
import 'package:admin_app/features/loyalty/domain/repositories/loyalty_repository.dart';
import 'package:admin_app/shared/widgets/admin_error_banner.dart';
import 'package:admin_app/shared/widgets/custom_text_form_field.dart';

Future<LoyaltyTierSaveOutcome?> showLoyaltyTierDialog({
  required BuildContext context,
  required List<AdminLoyaltyTierThreshold> tiers,
  required Future<LoyaltyTierSaveOutcome> Function(
    List<AdminLoyaltyTierThreshold> tiers,
  )
  onSave,
}) => showDialog<LoyaltyTierSaveOutcome>(
  context: context,
  builder: (_) => _LoyaltyTierDialog(tiers: tiers, onSave: onSave),
);

class _LoyaltyTierDialog extends StatefulWidget {
  const _LoyaltyTierDialog({required this.tiers, required this.onSave});

  final List<AdminLoyaltyTierThreshold> tiers;
  final Future<LoyaltyTierSaveOutcome> Function(
    List<AdminLoyaltyTierThreshold> tiers,
  )
  onSave;

  @override
  State<_LoyaltyTierDialog> createState() => _LoyaltyTierDialogState();
}

class _LoyaltyTierDialogState extends State<_LoyaltyTierDialog> {
  final _formKey = GlobalKey<FormState>();
  final _controllers = <String, TextEditingController>{};
  bool _saving = false;
  bool _validate = false;
  String? _error;

  static const _tierOrder = ['bronze', 'silver', 'gold', 'platinum'];

  @override
  void initState() {
    super.initState();
    for (final tier in widget.tiers) {
      _controllers[tier.tier] = TextEditingController(
        text: tier.minimumLifetimePoints?.toString() ?? '',
      );
    }
    for (final tier in _tierOrder) {
      _controllers.putIfAbsent(tier, () => TextEditingController());
    }
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      title: Text(S.loyaltyTierSettingsTitle),
      content: SizedBox(
        width: AppDimensions.dialogFormWidth,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            autovalidateMode: _validate
                ? AutovalidateMode.onUserInteraction
                : AutovalidateMode.disabled,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  S.loyaltyTierSettingsDescription,
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.md),
                for (final tier in _tierOrder.skip(1))
                  CustomTextFormField(
                    key: ValueKey('loyalty-tier-$tier'),
                    controller: _controllers[tier],
                    label: _label(tier),
                    hint: S.loyaltyTierMinimumPointsHint,
                    keyboardType: TextInputType.number,
                    validator: (value) => _validateThreshold(tier, value),
                    bottomPadding: AppSpacing.sm,
                  ),
                if (_error != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  AdminErrorBanner(message: _error!, icon: AppIcons.alert),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: Text(S.cancel),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? S.loyaltyProgramSaving : S.loyaltyTierSave),
        ),
      ],
    );
  }

  String _label(String tier) => switch (tier) {
    'silver' => S.loyaltyTierSilver,
    'gold' => S.loyaltyTierGold,
    'platinum' => S.loyaltyTierPlatinum,
    _ => tier,
  };

  String? _validateThreshold(String tier, String? value) {
    final points = int.tryParse(normalizeDigits((value ?? '').trim()));
    if (points == null || points <= 0 || points > 1000000000) {
      return S.loyaltyTierInvalidThresholds;
    }
    final index = _tierOrder.indexOf(tier);
    if (index > 1) {
      final previous = int.tryParse(
        normalizeDigits(_controllers[_tierOrder[index - 1]]!.text.trim()),
      );
      if (previous != null && points <= previous) {
        return S.loyaltyTierThresholdValidation;
      }
    }
    final next = index + 1 < _tierOrder.length
        ? int.tryParse(
            normalizeDigits(_controllers[_tierOrder[index + 1]]!.text.trim()),
          )
        : null;
    if (next != null && points >= next) {
      return S.loyaltyTierThresholdValidation;
    }
    return null;
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _validate = true;
      _error = null;
    });
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final configured = <AdminLoyaltyTierThreshold>[
      const AdminLoyaltyTierThreshold(
        tier: 'bronze',
        sortOrder: 0,
        minimumLifetimePoints: 0,
      ),
      for (var index = 1; index < _tierOrder.length; index++)
        AdminLoyaltyTierThreshold(
          tier: _tierOrder[index],
          sortOrder: index,
          minimumLifetimePoints: int.parse(
            normalizeDigits(_controllers[_tierOrder[index]]!.text.trim()),
          ),
        ),
    ];

    setState(() => _saving = true);
    final outcome = await widget.onSave(configured);
    if (!mounted) return;
    setState(() => _saving = false);
    if (outcome == LoyaltyTierSaveOutcome.saved) {
      Navigator.of(context).pop(outcome);
    } else {
      setState(
        () => _error = outcome == LoyaltyTierSaveOutcome.invalidThresholds
            ? S.loyaltyTierInvalidThresholds
            : S.loyaltyTierSaveFailed,
      );
    }
  }
}
