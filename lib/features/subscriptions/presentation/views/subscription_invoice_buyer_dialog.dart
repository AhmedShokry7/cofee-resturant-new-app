import 'package:material_ui/material_ui.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';

/// Returns an individual choice, a validated company snapshot, or null when
/// the customer cancels. Form values remain in memory until the server accepts
/// the snapshot before a payment attempt is created.
Future<Map<String, dynamic>?> chooseSubscriptionInvoiceBuyer(
  BuildContext context,
) => showDialog<Map<String, dynamic>>(
  context: context,
  builder: (_) => const _SubscriptionInvoiceBuyerDialog(),
);

class _SubscriptionInvoiceBuyerDialog extends StatefulWidget {
  const _SubscriptionInvoiceBuyerDialog();

  @override
  State<_SubscriptionInvoiceBuyerDialog> createState() =>
      _SubscriptionInvoiceBuyerDialogState();
}

class _SubscriptionInvoiceBuyerDialogState
    extends State<_SubscriptionInvoiceBuyerDialog> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _vat = TextEditingController();
  final _street = TextEditingController();
  final _district = TextEditingController();
  final _city = TextEditingController();
  final _building = TextEditingController();
  final _additional = TextEditingController();
  final _postal = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _vat.dispose();
    _street.dispose();
    _district.dispose();
    _city.dispose();
    _building.dispose();
    _additional.dispose();
    _postal.dispose();
    super.dispose();
  }

  String? _required(String? value) => value == null || value.trim().isEmpty
      ? S.subscriptionBuyerRequired
      : null;

  String? _vatNumber(String? value) =>
      RegExp(r'^3[0-9]{13}3$').hasMatch(value?.trim() ?? '')
      ? null
      : S.subscriptionBuyerVatInvalid;

  String? _fourDigits(String? value) =>
      RegExp(r'^[0-9]{4}$').hasMatch(value?.trim() ?? '')
      ? null
      : S.subscriptionBuyerAddressInvalid;

  String? _postalCode(String? value) =>
      RegExp(r'^[0-9]{5}$').hasMatch(value?.trim() ?? '')
      ? null
      : S.subscriptionBuyerAddressInvalid;

  Widget _field(
    TextEditingController controller,
    String label, {
    String? Function(String?)? validator,
    TextInputType? keyboardType,
    int maxLength = 127,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
    child: TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLength: maxLength,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        counterText: '',
        border: const OutlineInputBorder(),
      ),
    ),
  );

  void _submitCompany() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.of(context).pop({
      'kind': 'business',
      'name': _name.text.trim(),
      'vatNumber': _vat.text.trim(),
      'address': {
        'street': _street.text.trim(),
        'district': _district.text.trim(),
        'city': _city.text.trim(),
        'buildingNumber': _building.text.trim(),
        'additionalNumber': _additional.text.trim(),
        'postalCode': _postal.text.trim(),
        'country': 'SA',
      },
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(S.subscriptionBuyerTitle, style: AppFonts.semiBold20(context)),
    content: SizedBox(
      width: AppSizes.px460,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(S.subscriptionBuyerDescription),
            const SizedBox(height: AppSpacing.md),
            CustomOutlinedButton(
              onPressed: () =>
                  Navigator.of(context).pop({'kind': 'individual'}),
              child: Text(S.subscriptionBuyerIndividual),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              S.subscriptionBuyerBusiness,
              style: AppFonts.semiBold16(context),
            ),
            const SizedBox(height: AppSpacing.sm),
            Form(
              key: _formKey,
              child: Column(
                children: [
                  _field(_name, S.subscriptionBuyerName, validator: _required),
                  _field(
                    _vat,
                    S.subscriptionBuyerVat,
                    validator: _vatNumber,
                    keyboardType: TextInputType.number,
                    maxLength: 15,
                  ),
                  _field(
                    _street,
                    S.subscriptionBuyerStreet,
                    validator: _required,
                  ),
                  _field(
                    _district,
                    S.subscriptionBuyerDistrict,
                    validator: _required,
                  ),
                  _field(_city, S.subscriptionBuyerCity, validator: _required),
                  _field(
                    _building,
                    S.subscriptionBuyerBuilding,
                    validator: _fourDigits,
                    keyboardType: TextInputType.number,
                    maxLength: 4,
                  ),
                  _field(
                    _additional,
                    S.subscriptionBuyerAdditional,
                    validator: _fourDigits,
                    keyboardType: TextInputType.number,
                    maxLength: 4,
                  ),
                  _field(
                    _postal,
                    S.subscriptionBuyerPostal,
                    validator: _postalCode,
                    keyboardType: TextInputType.number,
                    maxLength: 5,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
    actions: [
      CustomTextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(S.cancel),
      ),
      CustomFilledButton(
        onPressed: _submitCompany,
        child: Text(S.subscriptionBuyerContinue),
      ),
    ],
  );
}
