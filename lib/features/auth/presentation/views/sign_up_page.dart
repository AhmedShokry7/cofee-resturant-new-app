import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:new_coffee/features/auth/data/repositories/auth_repository.dart';
import 'package:new_coffee/features/auth/presentation/manager/auth/auth_cubit.dart';
import 'package:new_coffee/features/auth/presentation/views/auth_page.dart';
import 'package:new_coffee/features/auth/presentation/views/widgets/sign_up_page_body.dart';
import 'package:new_coffee/shared/widgets/design_page_sections.dart';

class SignUpPage extends StatelessWidget {
  const SignUpPage({super.key});

  static const routeName = "signUpRoute";

  @override
  Widget build(BuildContext context) {
    final arguments = ModalRoute.of(context)?.settings.arguments;
    final cameFromPhoneSignup =
        arguments is AuthPageRouteArgs && arguments.returnToPhoneSignup;
    return Scaffold(
      body: DesignPageSectionsAbove(
        pageId: 'sign_up',
        child: BlocProvider(
          create: (context) {
            final cubit = AuthCubit(context.read<AuthRepository>());
            unawaited(cubit.restoreCurrentSession());
            return cubit;
          },
          child: SignUpPageBody(showPhoneSignupBack: cameFromPhoneSignup),
        ),
      ),
    );
  }
}
