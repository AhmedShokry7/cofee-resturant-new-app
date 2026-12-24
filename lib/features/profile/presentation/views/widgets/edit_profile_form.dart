import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/features/auth/data/model/auth_form_rules.dart';
import 'package:new_coffee/features/profile/presentation/manager/profile/profile_cubit.dart';
import 'package:new_coffee/shared/utils/optional_provider.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';
import 'package:new_coffee/shared/widgets/custom_text_form_field.dart';
import 'package:new_coffee/features/profile/presentation/views/widgets/account_deletion_tile.dart';
import 'package:new_coffee/features/profile/presentation/views/widgets/profile_avatar.dart';
import 'package:new_coffee/features/profile/presentation/views/widgets/profile_image_source_sheet.dart';

/// The five lines of the account form and the two writes under them.
///
/// The fields are plain widgets here: the screen that owns the controllers
/// decides when they are filled, and this file only decides how they read. Both
/// name rules and the phone rule come from [AuthFormRules], so the number the
/// customer is asked for is the number the account can actually store.
///
/// Above the fields sits the customer's photo, centered — the same avatar
/// control Settings uses (tap to change it, camera badge on the corner), so
/// the photo has one home and one behaviour wherever it appears.
class EditProfileForm extends StatelessWidget {
  const EditProfileForm({
    super.key,
    required this.formKey,
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.phone,
    required this.isSaving,
    required this.isChangingPassword,
    required this.onSave,
    required this.onChangePassword,
    required this.onAccountDeleted,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController firstName;
  final TextEditingController lastName;
  final TextEditingController email;
  final TextEditingController phone;
  final bool isSaving;
  final bool isChangingPassword;
  final VoidCallback onSave;
  final VoidCallback onChangePassword;
  final Future<void> Function() onAccountDeleted;

  @override
  Widget build(BuildContext context) {
    return Form(
      key: formKey,
      child: ListView(
        padding: AppLayout.pageBody,
        children: [
          const _ProfilePhotoHeader(),
          SizedBox(height: AppSpacing.lg),
          CustomTextFormField(
            controller: firstName,
            hint: S.firstNameHint,
            icon: AppIcons.user,
            keyboardType: TextInputType.name,
            textInputAction: TextInputAction.next,
            validator: AuthFormRules.name,
          ),
          CustomTextFormField(
            controller: lastName,
            hint: S.lastNameHint,
            icon: AppIcons.user,
            keyboardType: TextInputType.name,
            textInputAction: TextInputAction.next,
          ),
          CustomTextFormField(
            controller: email,
            hint: S.emailHint,
            icon: AppIcons.mail,
            keyboardType: TextInputType.emailAddress,
            readOnly: true,
            helper: S.emailNotEditableHere,
            textInputAction: TextInputAction.none,
          ),
          CustomTextFormField(
            controller: phone,
            hint: S.localPhoneExample,
            icon: AppIcons.smartphone,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.done,
            // The shape is checked on the way in because the provider refuses
            // anything else with a message the customer cannot act on.
            validator: AuthFormRules.phone,
          ),
          SizedBox(height: AppSpacing.lg),
          CustomBtn(text: S.save, isLoading: isSaving, onPressed: onSave),
          SizedBox(height: AppSpacing.md),
          CustomBtn(
            text: S.changePassword,
            variant: BtnVariant.outlined,
            isLoading: isChangingPassword,
            onPressed: onChangePassword,
          ),
          SizedBox(height: AppSpacing.md),
          AccountDeletionTile(onDeleted: onAccountDeleted),
        ],
      ),
    );
  }
}

/// The customer's photo at the top center of the form. Reads the app-scoped
/// [ProfileCubit] when one is provided (the real app always provides it);
/// isolated previews without one get the placeholder avatar and no picker,
/// rather than an error for a missing provider.
class _ProfilePhotoHeader extends StatelessWidget {
  const _ProfilePhotoHeader();

  @override
  Widget build(BuildContext context) {
    final cubit = context.maybeRead<ProfileCubit>();
    if (cubit == null) {
      return const Center(
        child: ProfileAvatar(state: ProfileState(), radius: AppSizes.px46),
      );
    }
    return BlocBuilder<ProfileCubit, ProfileState>(
      bloc: cubit,
      builder: (context, state) => Center(
        child: Semantics(
          button: true,
          label: S.profilePicture,
          child: Material(
            color: AppColor.transparent,
            child: InkWell(
              onTap: () => showProfileImagePicker(context),
              customBorder: const CircleBorder(),
              child: Stack(
                children: [
                  ProfileAvatar(state: state, radius: AppSizes.px46),
                  PositionedDirectional(
                    bottom: AppSizes.px2,
                    end: AppSizes.px2,
                    child: Container(
                      height: AppSizes.px28,
                      width: AppSizes.px28,
                      decoration: BoxDecoration(
                        color: AppColor.primaryColor,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColor.whiteColor,
                          width: AppSizes.px2,
                        ),
                      ),
                      child: Icon(
                        AppIcons.camera,
                        size: AppSizes.px14,
                        color: AppColor.whiteColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
