import 'package:material_ui/material_ui.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/utils/localized_digits.dart';

Future<Map<String, dynamic>?> showCompanyDialog(
  BuildContext context,
  Map<String, dynamic>? initial,
) {
  final form = GlobalKey<FormState>();
  final values = <String, String>{};
  final address = initial?['address'] as Map?;
  Widget field(String key, String label, [int? digits]) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.md),
    child: TextFormField(
      key: Key('company-$key'),
      initialValue: (initial?[key] ?? address?[key]) as String?,
      keyboardType: digits == null ? TextInputType.text : TextInputType.number,
      textDirection: digits == null ? null : TextDirection.ltr,
      textInputAction: key == 'postalCode'
          ? TextInputAction.done
          : TextInputAction.next,
      maxLength: digits ?? 127,
      decoration: InputDecoration(
        labelText: label,
        counterText: '',
        errorMaxLines: 2,
      ),
      validator: (raw) {
        final value = normalizeDigits(raw?.trim() ?? '');
        if (value.isEmpty) return S.companyRequired;
        if (digits == 15 && !RegExp(r'^3[0-9]{13}3$').hasMatch(value)) {
          return S.companyInvalidVat;
        }
        if (digits != null &&
            (value.length != digits || !RegExp(r'^\d+$').hasMatch(value))) {
          return S.companyDigits(digits);
        }
        return null;
      },
      onSaved: (raw) => values[key] = digits == null
          ? raw!.trim()
          : normalizeDigits(raw!.trim()),
    ),
  );
  return showDialog<Map<String, dynamic>>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(S.companyInvoice),
      scrollable: true,
      content: SizedBox(
        width: AppDimensions.dialogPanelWidth,
        child: Form(
          key: form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              field('name', S.companyName),
              field('vatNumber', S.posSellerVatNumber, 15),
              Text(S.companyAddress, style: Theme.of(ctx).textTheme.titleSmall),
              const SizedBox(height: AppSpacing.md),
              field('street', S.companyStreet),
              field('district', S.companyDistrict),
              field('city', S.companyCity),
              field('buildingNumber', S.companyBuilding, 4),
              field('additionalNumber', S.companyExtra, 4),
              field('postalCode', S.companyPostal, 5),
            ],
          ),
        ),
      ),
      actions: [
        if (initial != null)
          TextButton(
            onPressed: () => Navigator.pop(ctx, <String, dynamic>{}),
            child: Text(S.companyRemove),
          ),
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(S.cancel)),
        FilledButton(
          key: const Key('company-save'),
          onPressed: () {
            if (!form.currentState!.validate()) return;
            form.currentState!.save();
            Navigator.pop(ctx, <String, dynamic>{
              'name': values.remove('name'),
              'vatNumber': values.remove('vatNumber'),
              'address': <String, dynamic>{...values, 'country': 'SA'},
            });
          },
          child: Text(S.save),
        ),
      ],
    ),
  );
}
