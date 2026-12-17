import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/auth/presentation/manager/current_user/current_user_cubit.dart';
import 'package:new_coffee/features/profile/presentation/manager/profile/profile_cubit.dart';
import 'package:new_coffee/features/profile/presentation/views/widgets/profile_avatar.dart';
import 'package:new_coffee/features/profile/presentation/views/widgets/profile_image_source_sheet.dart';
import 'package:new_coffee/shared/widgets/app_icon.dart';
import 'package:new_coffee/core/theme/tokens.dart';

/// The top of the Settings tab: the customer's own photo, which they can
/// replace, and the name the account carries.
class SettingsHeader extends StatelessWidget {
  const SettingsHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: AppLayout.pageBody,
      child: Align(
        alignment: AlignmentDirectional.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppBreakpoints.readingColumnMaxWidth,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.r24),
            child: ColoredBox(
              color: AppColor.primaryColor,
              child: Stack(
                children: [
                  PositionedDirectional(
                    end: -AppSpacing.xl,
                    top: -AppSpacing.xl,
                    child: Container(
                      width: AppSizes.px96,
                      height: AppSizes.px96,
                      decoration: BoxDecoration(
                        color: AppColor.whiteColor.withValues(alpha: 0.06),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  PositionedDirectional(
                    end: AppSizes.px72,
                    bottom: -AppSizes.px52,
                    child: Container(
                      width: AppSizes.px96,
                      height: AppSizes.px96,
                      decoration: BoxDecoration(
                        color: AppColor.whiteColor.withValues(alpha: 0.04),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.all(AppSpacing.lg),
                    child: Row(
                      children: [
                        Expanded(
                          child:
                              BlocBuilder<CurrentUserCubit, CurrentUserState>(
                                builder: (context, state) {
                                  final name = state.name;
                                  final email = state.user?.email?.trim() ?? '';
                                  return Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      if (name.isNotEmpty) ...[
                                        Text(
                                          S.yourProfile,
                                          style: AppFonts.medium12(context)
                                              .copyWith(
                                                color: AppColor.whiteColor
                                                    .withValues(alpha: 0.76),
                                              ),
                                        ),
                                        SizedBox(height: AppSpacing.xs),
                                      ],
                                      Text(
                                        name.isEmpty ? S.yourProfile : name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppFonts.semiBold20(
                                          context,
                                        ).copyWith(color: AppColor.whiteColor),
                                      ),
                                      if (email.isNotEmpty) ...[
                                        SizedBox(height: AppSpacing.xxs),
                                        Text(
                                          email,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppFonts.regular14(context)
                                              .copyWith(
                                                color: AppColor.whiteColor
                                                    .withValues(alpha: 0.84),
                                              ),
                                        ),
                                      ],
                                    ],
                                  );
                                },
                              ),
                        ),
                        SizedBox(width: AppSpacing.md),
                        _ProfilePhotoButton(),
                      ],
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

/// The avatar as one control: the whole circle, badge included, asks for a new
/// picture.
class _ProfilePhotoButton extends StatelessWidget {
  const _ProfilePhotoButton();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ProfileCubit, ProfileState>(
      builder: (context, state) {
        return Semantics(
          button: true,
          label: S.profilePicture,
          child: Material(
            color: AppColor.transparent,
            child: InkWell(
              onTap: () => showProfileImagePicker(context),
              // The splash follows the avatar's circle. The badge at its edge
              // stays outside the clip: it is part of this one control, not a
              // second tap target for the same action.
              customBorder: const CircleBorder(),
              child: Stack(
                children: [
                  ProfileAvatar(state: state, radius: AppSizes.px40),
                  // Reading direction, not the right edge: in Arabic the badge
                  // sits where the eye leaves the circle.
                  PositionedDirectional(
                    bottom: AppSizes.px2,
                    end: AppSizes.px2,
                    child: Container(
                      height: AppSizes.px28,
                      width: AppSizes.px28,
                      decoration: BoxDecoration(
                        color: AppColor.whiteColor,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColor.primaryColor,
                          width: AppSizes.px2,
                        ),
                      ),
                      child: AppIcon(
                        AppIcons.camera,
                        size: AppSizes.px14,
                        color: AppColor.primaryColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
