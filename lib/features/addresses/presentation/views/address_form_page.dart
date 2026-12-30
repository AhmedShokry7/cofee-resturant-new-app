import 'package:material_ui/material_ui.dart';
import 'package:new_coffee/shared/widgets/design_text.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/features/addresses/presentation/manager/addresses/addresses_cubit.dart';
import 'package:new_coffee/features/addresses/presentation/views/widgets/address_form_body.dart';
import 'package:new_coffee/features/addresses/data/model/address_model.dart';
import 'package:new_coffee/features/addresses/presentation/views/address_form_route_args.dart';
import 'package:new_coffee/shared/widgets/auth_guard.dart';
import 'package:new_coffee/shared/widgets/app_back_button.dart';

/// Add or edit one saved address.
///
/// Writes through [AddressesCubit] so the repository — and behind it the
/// owner-only RLS policies — stays the only path to the data.
class AddressFormPage extends StatelessWidget {
  const AddressFormPage({super.key});

  static const routeName = 'addressFormRoute';

  @override
  Widget build(BuildContext context) {
    final argument = ModalRoute.of(context)?.settings.arguments;
    final existing = switch (argument) {
      AddressModel address => address,
      AddressFormRouteArgs args => args.address,
      _ => null,
    };
    final tileProvider = argument is AddressFormRouteArgs
        ? argument.tileProvider
        : null;
    return AuthGuard(
      child: Scaffold(
        appBar: AppBar(
          leading: const AppBackButton(),
          title: DesignText(
            existing == null ? S.enterLocation : S.editAddress,
            page: 'address_form',
            label: existing == null ? 'enterLocation' : 'editAddress',
          ),
        ),
        body: AddressFormBody(
          address: existing,
          tileProvider: tileProvider,
          onSave: (draft) async {
            final cubit = context.read<AddressesCubit>();
            // An empty id means the server has never seen this address, so it
            // is the one that assigns it.
            return draft.id.isEmpty
                ? cubit.addAddress(
                    label: draft.label,
                    details: draft.details,
                    latitude: draft.latitude,
                    longitude: draft.longitude,
                  )
                : cubit.updateAddress(draft);
          },
        ),
      ),
    );
  }
}
