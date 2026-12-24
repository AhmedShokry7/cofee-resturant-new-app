import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart'
    show AppleLogoPainter;

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/config/app_config.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/auth/presentation/manager/auth/auth_cubit.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/features/auth/presentation/views/phone_auth_page.dart';

/// The sign-in provider choices shared by sign-in and sign-up.
class AuthSocialLogin extends StatelessWidget {
  const AuthSocialLogin({
    super.key,
    this.label,
    this.isLoading = false,
    this.includePhone = true,
  });

  final String? label;
  final bool isLoading;
  final bool includePhone;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            const Expanded(child: Divider()),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              child: Text(
                label ?? S.orSignInWith,
                style: AppFonts.regular14(context)
                    .copyWith(color: AppColor.greyColor),
              ),
            ),
            const Expanded(child: Divider()),
          ],
        ),
        SizedBox(height: AppSpacing.lg),
        Row(
          children: [
            Expanded(
              child: _ChoiceTile(
                imageAsset: 'assets/icons/gmail.png',
                label: S.continueWithGoogle,
                isLoading: isLoading,
                onTap: () => context.read<AuthCubit>().signInWithGoogle(),
              ),
            ),
            SizedBox(width: AppSpacing.md),
            Expanded(
              child: _ChoiceTile(
                leading: CustomPaint(
                  size: Size(AppSizes.px26, AppSizes.px26),
                  painter: AppleLogoPainter(color: AppColor.greyColor),
                ),
                label: S.continueWithApple,
                isLoading: isLoading,
                onTap: () => context.read<AuthCubit>().signInWithApple(),
              ),
            ),
          ],
        ),
        if (includePhone) ...[
          SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: _ChoiceTile(
                  imageAsset: 'assets/icons/phone.png',
                  label: S.continueWithPhone,
                  isLoading: isLoading,
                  onTap: () =>
                      Navigator.of(context).pushNamed(PhoneAuthPage.routeName),
                ),
              ),
            ],
          ),
          if (!AppConfig.phoneOtpEnabled) ...[
            SizedBox(height: AppSpacing.xs / 2),
            Text(
              S.authPhoneOtpUnavailable,
              textAlign: TextAlign.center,
              style: AppFonts.regular14(context)
                  .copyWith(color: AppColor.greyColor, fontSize: 12),
            ),
          ],
        ],
      ],
    );
  }
}

/// One of two equal sign-in choices: icon and label on one line, in the
/// neutral grey of the divider text, inside a border-coloured outline.
class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    this.icon,
    this.imageAsset,
    this.leading,
    required this.label,
    required this.onTap,
    this.isLoading = false,
  }) : assert(
         (icon != null && imageAsset == null && leading == null) ||
             (icon == null && imageAsset != null && leading == null) ||
             (icon == null && imageAsset == null && leading != null),
         'pass exactly one of icon, imageAsset, or leading',
       );

  final IconData? icon;

  /// صورة أصلية تُعرض بنفس مقاس الأيقونة تمامًا بدل الغليف.
  final String? imageAsset;
  final Widget? leading;
  final String label;
  final VoidCallback onTap;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      button: true,
      enabled: !isLoading,
      child: Material(
        color: AppColor.cardSurface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppDimensions.buttonRadius),
          side: BorderSide(color: AppColor.borderColor),
        ),
        child: InkWell(
          onTap: isLoading ? null : onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: AppSpacing.px6,
              vertical: AppSpacing.px10,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                // الصورة الأصلية بنفس مقاس الأيقونة تمامًا (26×26)،
                // وبـ contain لتبقى نسبتها الطبيعية بلا تمديد.
                if (leading != null)
                  leading!
                else if (imageAsset != null)
                  Image.asset(
                    imageAsset!,
                    width: AppSizes.px26,
                    height: AppSizes.px26,
                    fit: BoxFit.contain,
                  )
                else
                  Icon(icon!, size: AppSizes.px26, color: AppColor.greyColor),
                SizedBox(width: AppSpacing.xs),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppFonts.regular14(context).copyWith(
                      color: AppColor.greyColor,
                      fontWeight: AppFontWeights.medium,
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
