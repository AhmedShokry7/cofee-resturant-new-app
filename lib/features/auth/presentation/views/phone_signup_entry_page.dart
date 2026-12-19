import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/features/auth/data/model/auth_user.dart';
import 'package:new_coffee/features/auth/data/repositories/auth_repository.dart';
import 'package:new_coffee/features/auth/presentation/manager/auth/auth_cubit.dart';
import 'package:new_coffee/features/auth/presentation/manager/phone_auth/phone_auth_cubit.dart';
import 'package:new_coffee/features/auth/presentation/views/auth_page.dart';
import 'package:new_coffee/features/auth/presentation/views/widgets/auth_social_login.dart';
import 'package:new_coffee/features/auth/presentation/views/widgets/auth_spacings.dart';
import 'package:new_coffee/features/auth/presentation/views/widgets/auth_switch_prompt.dart';
import 'package:new_coffee/features/auth/presentation/views/widgets/phone_auth_page_body.dart';
import 'package:new_coffee/features/auth/presentation/views/widgets/progressive_profile_prompt.dart';
import 'package:new_coffee/features/main/presentation/views/main_page.dart';
import 'package:new_coffee/shared/widgets/auth_message_dialog.dart';
import 'package:new_coffee/shared/widgets/design_page_sections.dart';
import 'package:new_coffee/shared/widgets/skip_btn.dart';
import 'package:new_coffee/core/theme/tokens.dart';

/// The first auth screen after onboarding: phone OTP first, with the existing
/// social sign-in choices directly below it.
class PhoneSignupEntryPage extends StatelessWidget {
  const PhoneSignupEntryPage({super.key});

  static const routeName = 'phoneSignupEntryRoute';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DesignPageSectionsAbove(
        pageId: 'phone_signup_entry',
        child: MultiBlocProvider(
          providers: [
            BlocProvider<AuthCubit>(
              create: (context) {
                final cubit = AuthCubit(context.read<AuthRepository>());
                unawaited(cubit.restoreCurrentSession());
                return cubit;
              },
            ),
            BlocProvider<PhoneAuthCubit>(
              create: (context) =>
                  PhoneAuthCubit(context.read<AuthRepository>()),
            ),
          ],
          child: const _PhoneSignupEntryBody(),
        ),
      ),
    );
  }
}

class _PhoneSignupEntryBody extends StatelessWidget {
  const _PhoneSignupEntryBody();

  Future<void> _completeThenNavigate(
    BuildContext context,
    AuthUser user,
  ) async {
    try {
      await ProgressiveProfilePrompt.maybeShow(context, user);
    } catch (_) {
      // The optional profile prompt must not block a successful sign-in.
    } finally {
      if (context.mounted) {
        Navigator.of(context)
            .pushNamedAndRemoveUntil(MainPage.routeName, (route) => false);
      }
    }
  }

  void _onAuthenticated(BuildContext context, AuthUser user) {
    if (SupabaseService.isPreviewMode) {
      Navigator.of(context)
          .pushNamedAndRemoveUntil(MainPage.routeName, (route) => false);
      return;
    }
    unawaited(_completeThenNavigate(context, user));
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AuthCubit, AuthState>(
      listener: (context, state) {
        if (state is AuthFailure) {
          AuthMessageDialog.show(
            context,
            type: AuthMessageType.error,
            message: state.message,
          );
        } else if (state is AuthSuccess) {
          _onAuthenticated(context, state.user);
        } else if (state is AuthSkipped) {
          Navigator.of(context).pushReplacementNamed(MainPage.routeName);
        }
      },
      builder: (context, state) {
        final isAuthLoading = state is AuthLoading;
        return Stack(
          children: [
            PhoneAuthPageBody(
              titleText: S.createAccountTitle,
              subtitleText: S.phoneAuthSubtitle,
              nativePageId: 'phone_signup_entry',
              topInset: AppDimensions.skipReservedHeight,
              footerBuilder: (isPhoneLoading) => Column(
                children: [
                  AuthSocialLogin(
                    isLoading: isPhoneLoading || isAuthLoading,
                    includePhone: false,
                  ),
                  SizedBox(height: AuthSpacings.sectionGap),
                  AuthSwitchPrompt(
                    question: S.alreadyHaveAccount,
                    actionText: S.signIn,
                    onTap: () => Navigator.of(context).pushReplacementNamed(
                      AuthPage.routeName,
                      arguments: const AuthPageRouteArgs.phoneSignup(),
                    ),
                  ),
                ],
              ),
            ),
            SafeArea(
              child: SkipBtn(
                onTap: () => context.read<AuthCubit>().skipAuthentication(),
              ),
            ),
          ],
        );
      },
    );
  }
}
