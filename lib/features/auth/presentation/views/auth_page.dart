import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:new_coffee/features/auth/data/repositories/auth_repository.dart';
import 'package:new_coffee/features/auth/presentation/manager/auth/auth_cubit.dart';
import 'package:new_coffee/features/auth/presentation/views/widgets/login_page_body.dart';
import 'package:new_coffee/shared/widgets/design_page_sections.dart';

class AuthPage extends StatelessWidget {
  const AuthPage({super.key});

  static const routeName = "authRoute";

  @override
  Widget build(BuildContext context) {
    final arguments = ModalRoute.of(context)?.settings.arguments;
    final cameFromPhoneSignup =
        arguments is AuthPageRouteArgs && arguments.returnToPhoneSignup;
    return Scaffold(
      body: DesignPageSectionsAbove(
        pageId: 'auth',
        child: BlocProvider(
          create: (context) {
            final cubit = AuthCubit(context.read<AuthRepository>());
            unawaited(cubit.restoreCurrentSession());
            return cubit;
          },
          child: LoginPageBody(showPhoneSignupBack: cameFromPhoneSignup),
        ),
      ),
    );
  }
}

class AuthPageRouteArgs {
  const AuthPageRouteArgs.phoneSignup() : returnToPhoneSignup = true;

  final bool returnToPhoneSignup;
}
