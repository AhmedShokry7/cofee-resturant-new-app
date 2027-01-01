import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/auth/data/model/auth_form_rules.dart';
import 'package:new_coffee/features/profile/presentation/manager/profile/profile_cubit.dart';
import 'package:new_coffee/shared/utils/optional_provider.dart';
import 'package:new_coffee/shared/widgets/app_icon.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';
import 'package:new_coffee/shared/widgets/custom_text_form_field.dart';
import 'package:new_coffee/features/profile/presentation/views/widgets/account_deletion_tile.dart';
import 'package:new_coffee/features/profile/presentation/views/widgets/profile_avatar.dart';
import 'package:new_coffee/features/profile/presentation/views/widgets/profile_image_source_sheet.dart';
import 'package:new_coffee/features/profile/presentation/views/widgets/profile_menu_tile.dart';

/// The account form: identity header, personal details card, and security card.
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
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.xl,
        ),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _IdentityBannerCard(
                    firstName: firstName,
                    lastName: lastName,
                    email: email,
                  ),
                  SizedBox(height: AppSpacing.md),
                  Container(
                    padding: EdgeInsets.all(AppSpacing.lg),
                    decoration: BoxDecoration(
                      color: AppColor.cardSurface,
                      borderRadius: BorderRadius.circular(AppRadius.r22),
                      border: Border.all(color: AppColor.borderColor),
                      boxShadow: AppColor.isDarkMode
                          ? null
                          : AppShadows.floatingBottomNavigation,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: AppSizes.px28,
                              height: AppSizes.px28,
                              decoration: BoxDecoration(
                                color: AppColor.primarySoft,
                                borderRadius: BorderRadius.circular(
                                  AppRadius.r8,
                                ),
                              ),
                              child: Center(
                                child: AppIcon(
                                  AppIcons.profile,
                                  size: AppIconSize.sm,
                                  color: AppColor.isDarkMode
                                      ? AppColor.textPrimary
                                      : AppColor.primaryColorDeep,
                                ),
                              ),
                            ),
                            SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                S.settingsSectionMyAccount,
                                style: AppFonts.semiBold16(context),
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: AppSpacing.md),
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final firstField = CustomTextFormField(
                              controller: firstName,
                              hint: S.firstNameHint,
                              icon: AppIcons.user,
                              keyboardType: TextInputType.name,
                              textInputAction: TextInputAction.next,
                              validator: AuthFormRules.name,
                              bottomPadding: AppSpacing.md,
                            );
                            final lastField = CustomTextFormField(
                              controller: lastName,
                              hint: S.lastNameHint,
                              icon: AppIcons.user,
                              keyboardType: TextInputType.name,
                              textInputAction: TextInputAction.next,
                              bottomPadding: AppSpacing.md,
                            );
                            if (constraints.maxWidth >= 460) {
                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                spacing: AppSpacing.md,
                                children: [
                                  Expanded(child: firstField),
                                  Expanded(child: lastField),
                                ],
                              );
                            }
                            return Column(
                              children: [firstField, lastField],
                            );
                          },
                        ),
                        CustomTextFormField(
                          controller: email,
                          hint: S.emailHint,
                          icon: AppIcons.mail,
                          keyboardType: TextInputType.emailAddress,
                          readOnly: true,
                          helper: S.emailNotEditableHere,
                          textInputAction: TextInputAction.none,
                          bottomPadding: AppSpacing.md,
                        ),
                        CustomTextFormField(
                          controller: phone,
                          hint: S.phoneHint,
                          icon: AppIcons.smartphone,
                          keyboardType: TextInputType.phone,
                          textInputAction: TextInputAction.done,
                          validator: AuthFormRules.phone,
                          bottomPadding: AppSpacing.lg,
                        ),
                        CustomBtn(
                          text: S.save,
                          isLoading: isSaving,
                          onPressed: onSave,
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: AppSpacing.md),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadius.r22),
                      boxShadow: AppColor.isDarkMode
                          ? null
                          : AppShadows.floatingBottomNavigation,
                    ),
                    child: Material(
                      color: AppColor.cardSurface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.r22),
                        side: BorderSide(color: AppColor.borderColor),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          ProfileMenuTile(
                            icon: AppIcons.password,
                            label: S.changePassword,
                            opensPage: false,
                            showDivider: true,
                            trailing: isChangingPassword
                                ? SizedBox(
                                    width: AppSizes.px18,
                                    height: AppSizes.px18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: AppSizes.px2,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        AppColor.primaryColor,
                                      ),
                                    ),
                                  )
                                : null,
                            onTap: isChangingPassword ? () {} : onChangePassword,
                          ),
                          AccountDeletionTile(onDeleted: onAccountDeleted),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _IdentityBannerCard extends StatelessWidget {
  const _IdentityBannerCard({
    required this.firstName,
    required this.lastName,
    required this.email,
  });

  final TextEditingController firstName;
  final TextEditingController lastName;
  final TextEditingController email;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: AppColor.cardSurface,
        borderRadius: BorderRadius.circular(AppRadius.r22),
        border: Border.all(color: AppColor.borderColor),
        boxShadow: AppColor.isDarkMode
            ? null
            : AppShadows.floatingBottomNavigation,
      ),
      child: Row(
        children: [
          const _ProfilePhotoHeader(),
          SizedBox(width: AppSpacing.md),
          Expanded(
            child: ListenableBuilder(
              listenable: Listenable.merge([firstName, lastName, email]),
              builder: (context, _) {
                final fullName = [
                  firstName.text.trim(),
                  lastName.text.trim(),
                ].where((part) => part.isNotEmpty).join(' ');
                final emailText = email.text.trim();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      fullName.isEmpty ? S.yourProfile : fullName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppFonts.bold18(context),
                    ),
                    if (emailText.isNotEmpty) ...[
                      SizedBox(height: AppSpacing.xxs),
                      Text(
                        emailText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppFonts.regular12(context)
                            .copyWith(color: AppColor.textSecondary),
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// The customer's photo with a subtle brand ring and camera edit badge.
class _ProfilePhotoHeader extends StatelessWidget {
  const _ProfilePhotoHeader();

  @override
  Widget build(BuildContext context) {
    final cubit = context.maybeRead<ProfileCubit>();
    if (cubit == null) {
      return Container(
        padding: EdgeInsets.all(AppSizes.px2),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: AppColor.primaryRing, width: AppSizes.px2),
        ),
        child: const ProfileAvatar(state: ProfileState(), radius: AppSizes.px32),
      );
    }
    return BlocBuilder<ProfileCubit, ProfileState>(
      bloc: cubit,
      builder: (context, state) => Semantics(
        button: true,
        label: S.profilePicture,
        child: Material(
          color: AppColor.transparent,
          child: InkWell(
            onTap: () => showProfileImagePicker(context),
            customBorder: const CircleBorder(),
            child: Stack(
              children: [
                Container(
                  padding: EdgeInsets.all(AppSizes.px2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColor.primaryRing,
                      width: AppSizes.px2,
                    ),
                  ),
                  child: ProfileAvatar(state: state, radius: AppSizes.px32),
                ),
                PositionedDirectional(
                  bottom: 0,
                  end: 0,
                  child: Container(
                    height: AppSizes.px24,
                    width: AppSizes.px24,
                    decoration: BoxDecoration(
                      color: AppColor.primaryColor,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppColor.cardSurface,
                        width: AppSizes.px2,
                      ),
                    ),
                    child: AppIcon(
                      AppIcons.camera,
                      size: AppIconSize.xs,
                      color: AppColor.whiteColor,
                    ),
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
