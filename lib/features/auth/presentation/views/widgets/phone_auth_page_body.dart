import 'package:material_ui/material_ui.dart';
import 'package:new_coffee/shared/widgets/no_composing_underline_controller.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/config/app_config.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/auth/presentation/manager/phone_auth/phone_auth_cubit.dart';
import 'package:new_coffee/features/auth/presentation/manager/phone_auth/phone_auth_state.dart';
import 'package:new_coffee/features/auth/presentation/views/otp_page.dart';
import 'package:new_coffee/features/auth/presentation/views/widgets/auth_design.dart';
import 'package:new_coffee/features/auth/presentation/views/widgets/auth_spacings.dart';
import 'package:new_coffee/shared/widgets/auth_message_dialog.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';
import 'package:new_coffee/shared/widgets/custom_text_form_field.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/features/auth/data/model/auth_form_rules.dart';

class PhoneAuthPageBody extends StatefulWidget {
  const PhoneAuthPageBody({
    super.key,
    this.enabled,
    this.titleText,
    this.subtitleText,
    this.nativePageId = 'phone_auth',
    this.topInset = AuthSpacings.top,
    this.footerBuilder,
  });

  /// Test seam for an isolated provider-enabled acceptance path. Production
  /// callers leave this unset and obey the build-time provider gate.
  final bool? enabled;
  final String? titleText;
  final String? subtitleText;
  final String nativePageId;
  final double topInset;
  final Widget Function(bool isLoading)? footerBuilder;

  @override
  State<PhoneAuthPageBody> createState() => _PhoneAuthPageBodyState();
}

class _PhoneAuthPageBodyState extends State<PhoneAuthPageBody> {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = NoComposingUnderlineController();

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  /// The number in the shape the provider reads, or null while the field is not
  /// a number yet. [AuthFormRules] owns the rule because the sign-in call has to
  /// send exactly what this screen validated - two copies of a phone shape is how
  /// a code ends up requested for one number and verified against another.
  String? get _e164 => AuthFormRules.e164Of(_phoneController.text);

  void _submit() {
    FocusScope.of(context).unfocus();
    // The validator runs first, and always: it owns the sentence that says why
    // a number cannot be sent to, and short-circuiting on the normalised value
    // would leave the field with no message under it.
    final isValid = _formKey.currentState?.validate() ?? false;
    final phone = _e164;
    if (!isValid || phone == null) return;
    context.read<PhoneAuthCubit>().sendCode(phone: phone);
  }

  @override
  Widget build(BuildContext context) {
    final phoneOtpEnabled = widget.enabled ?? AppConfig.phoneOtpEnabled;
    if (!phoneOtpEnabled && widget.footerBuilder == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Text(S.authPhoneOtpUnavailable, textAlign: TextAlign.center),
        ),
      );
    }
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(horizontal: AppSpacing.xl),
        child: BlocConsumer<PhoneAuthCubit, PhoneAuthState>(
          listener: (context, state) {
            if (state is PhoneAuthFailure) {
              AuthMessageDialog.show(
                context,
                type: AuthMessageType.error,
                message: state.message,
              );
            } else if (state is PhoneAuthCodeSent) {
              Navigator.of(context).pushNamed(
                OtpPage.routeName,
                // The normalised number, so the OTP screen can say where the
                // code went and the verify call repeats the same request body.
                arguments: _e164 ?? _phoneController.text.trim(),
              );
              context.read<PhoneAuthCubit>().reset();
            }
          },
          builder: (context, state) {
            final isLoading = state is PhoneAuthLoading;
            // الطبقة المنشورة فوق أصل الشاشة، كما في شاشة الدخول.
            final title = AuthNative.title(context, widget.nativePageId);
            final subtitle = AuthNative.subtitle(context, widget.nativePageId);
            return Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(height: widget.topInset),
                  if (title?.visible ?? true)
                    Text(
                      title?.text ?? widget.titleText ?? S.signInWithPhone,
                      textAlign: TextAlign.center,
                      style: AppFonts.semiBold24(context),
                    ),
                  SizedBox(height: AuthSpacings.titleGap),
                  if (subtitle?.visible ?? true)
                    Text(
                      subtitle?.text ??
                          widget.subtitleText ??
                          S.phoneAuthSubtitle,
                      textAlign: TextAlign.center,
                      style: AppFonts.regular14(context)
                          .copyWith(color: AppColor.greyColor),
                    ),
                  SizedBox(height: AuthSpacings.headerGap),
                  CustomTextFormField(
                    showFocusTint: false,
                    controller: _phoneController,
                    hint: S.phoneHint,
                    icon: AppIcons.smartphone,
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.done,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9+\s]')),
                    ],
                    validator: AuthFormRules.phone,
                  ),
                  if (!phoneOtpEnabled) ...[
                    SizedBox(height: AuthSpacings.fieldsGap),
                    Text(
                      S.authPhoneOtpUnavailable,
                      textAlign: TextAlign.center,
                      style: AppFonts.regular14(context)
                          .copyWith(color: AppColor.greyColor),
                    ),
                  ],
                  SizedBox(height: AuthSpacings.fieldsGap),
                  CustomBtn(
                    text: S.sendCode,
                    isLoading: isLoading,
                    enabled: phoneOtpEnabled,
                    onPressed: _submit,
                  ),
                  if (widget.footerBuilder != null) ...[
                    SizedBox(height: AuthSpacings.sectionGap),
                    widget.footerBuilder!(isLoading),
                  ],
                  SizedBox(height: AuthSpacings.bottom),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
