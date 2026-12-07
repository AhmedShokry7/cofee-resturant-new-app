import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/theme/theme_mode_cubit.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/addresses/presentation/views/addresses_page.dart';
import 'package:new_coffee/features/assistant/presentation/views/assistant_memory_page.dart';
import 'package:new_coffee/features/auth/presentation/manager/auth/auth_cubit.dart';
import 'package:new_coffee/features/auth/presentation/manager/current_user/current_user_cubit.dart';
import 'package:new_coffee/features/auth/presentation/views/auth_page.dart';
import 'package:new_coffee/features/content/presentation/views/help_page.dart';
import 'package:new_coffee/features/content/presentation/views/privacy_policy_page.dart';
import 'package:new_coffee/features/coupon/presentation/views/coupon_page.dart';
import 'package:new_coffee/features/loyalty/presentation/views/loyalty_page.dart';
import 'package:new_coffee/features/notifications/presentation/views/notification_settings_page.dart';
import 'package:new_coffee/features/orders/presentation/views/orders_page.dart';
import 'package:new_coffee/features/payment/presentation/views/saved_cards_page.dart';
import 'package:new_coffee/features/profile/presentation/manager/profile/profile_cubit.dart';
import 'package:new_coffee/features/profile/presentation/views/edit_profile_page.dart';
import 'package:new_coffee/features/profile/presentation/views/widgets/logout_bottom_sheet.dart';
import 'package:new_coffee/features/profile/presentation/views/widgets/profile_menu_tile.dart';
import 'package:new_coffee/features/profile/presentation/views/widgets/settings_header.dart';
import 'package:new_coffee/features/profile/presentation/views/widgets/settings_language_dialog.dart';
import 'package:new_coffee/shared/utils/optional_provider.dart';
import 'package:new_coffee/features/subscriptions/presentation/views/subscription_plans_page.dart';
import 'package:new_coffee/features/subscriptions/presentation/views/my_subscriptions_page.dart';
import 'package:new_coffee/features/customer_bundles/presentation/views/my_bundles_page.dart';
import 'package:new_coffee/features/customer_reservations/presentation/views/my_reservations_page.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/features/design/data/model/published_design.dart';
import 'package:new_coffee/features/design/presentation/manager/design/design_cubit.dart';
import 'package:new_coffee/features/design/presentation/manager/design/design_state.dart';
import 'package:new_coffee/features/profile/presentation/views/widgets/modern_settings_view.dart';

/// What the Settings tab is made of: the customer's photo and name, the
/// destinations of the account, the language, and the way out.
///
/// This widget only wires. Each tile hands its tap to the cubit that owns the
/// decision or pushes the route the app already registers; nothing here reads
/// or writes the backend itself.
class SettingsView extends StatelessWidget {
  const SettingsView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: BlocListener<AuthCubit, AuthState>(
          listener: (context, state) {
            if (state is AuthSignedOut) {
              Navigator.of(
                context,
              ).pushNamedAndRemoveUntil(AuthPage.routeName, (route) => false);
            } else if (state is AuthFailure) {
              ScaffoldMessenger.of(context)
                  .showSnackBar(SnackBar(content: Text(state.message)));
            }
          },
          child: BlocListener<ProfileCubit, ProfileState>(
            listenWhen: (previous, current) =>
                current.error != null && current.error != previous.error,
            listener: (context, state) {
              ScaffoldMessenger.of(context)
                  .showSnackBar(SnackBar(content: Text(state.errorCopy!)));
            },
            child: _SettingsVariantGate(),
          ),
        ),
      ),
    );
  }
}

/// Modern is an explicitly published per-screen preset. Missing design data,
/// isolated previews and every Classic publication retain the established UI.
class _SettingsVariantGate extends StatelessWidget {
  const _SettingsVariantGate();

  @override
  Widget build(BuildContext context) {
    if (context.maybeRead<DesignCubit>() == null) {
      return _SettingsEntries();
    }
    return BlocBuilder<DesignCubit, DesignState>(
      builder: (context, state) =>
          state.theme.presetForScreen('settings') == DesignPreset.modern
          ? ModernSettingsView(theme: state.theme)
          : _SettingsEntries(),
    );
  }
}

/// The header and the list of destinations.
class _SettingsEntries extends StatelessWidget {
  const _SettingsEntries();

  /// Opens the account-details form and re-reads the name when it closes.
  ///
  /// The edit page writes the name through the same session, so the tab asks
  /// for it again instead of guessing what the customer typed. The cubit is
  /// taken before the push: once another route is on top, this element is
  /// deactivated and looking it up through its context throws.
  Future<void> _openProfile(BuildContext context) async {
    final cubit = context.read<CurrentUserCubit>();
    await Navigator.of(context).pushNamed(EditProfilePage.routeName);
    cubit.load();
  }

  @override
  Widget build(BuildContext context) {
    // A memory belongs to an account. A device that is not signed in has no
    // island to review, so the door to it is not shown rather than shown empty.
    final signedIn = context.watch<CurrentUserCubit>().state.user != null;
    // The theme cubit lives above the root; isolated previews and tests pump
    // this tab without it. A missing wallet means the toggle is not shown,
    // never an exception on screen.
    final themeCubit = context.maybeRead<ThemeModeCubit>();
    final dark = themeCubit?.state == ThemeMode.dark;
    return ListView(
      children: [
        SettingsHeader(),
        SizedBox(height: AppSpacing.xl),
        _SettingsSectionHeading(S.settingsSectionAccount),
        ProfileMenuTile(
          icon: AppIcons.profile,
          label: S.yourProfile,
          onTap: () => _openProfile(context),
        ),
        ProfileMenuTile(
          icon: AppIcons.location,
          label: S.myAddresses,
          onTap: () => Navigator.of(context).pushNamed(AddressesPage.routeName),
        ),
        ProfileMenuTile(
          icon: AppIcons.creditCard,
          label: S.paymentMethod,
          onTap: () =>
              Navigator.of(context).pushNamed(SavedCardsPage.routeName),
        ),
        _SettingsSectionHeading(S.settingsSectionActivity),
        ProfileMenuTile(
          icon: AppIcons.package,
          label: S.myOrders,
          onTap: () => Navigator.of(context).pushNamed(OrdersPage.routeName),
        ),
        // One glyph per destination: a plan and a past order are not the same
        // thing, and a card and a subscription are not either.
        ProfileMenuTile(
          icon: AppIcons.coffee,
          label: S.subscriptionPlans,
          onTap: () =>
              Navigator.of(context).pushNamed(SubscriptionPlansPage.routeName),
        ),
        ProfileMenuTile(
          icon: AppIcons.calendar,
          label: S.mySubscription,
          onTap: () =>
              Navigator.of(context).pushNamed(MySubscriptionsPage.routeName),
        ),
        ProfileMenuTile(
          icon: AppIcons.coupon,
          label: S.coupon,
          onTap: () => Navigator.of(context).pushNamed(CouponPage.routeName),
        ),
        ProfileMenuTile(
          icon: AppIcons.star,
          label: S.loyaltyPoints,
          onTap: () => Navigator.of(context).pushNamed(LoyaltyPage.routeName),
        ),
        ProfileMenuTile(
          icon: AppIcons.package,
          label: S.myBundles,
          onTap: () => Navigator.of(context).pushNamed(MyBundlesPage.routeName),
        ),
        ProfileMenuTile(
          icon: AppIcons.calendar,
          label: S.myReservations,
          onTap: () =>
              Navigator.of(context).pushNamed(MyReservationsPage.routeName),
        ),
        _SettingsSectionHeading(S.settingsSectionPreferences),
        ProfileMenuTile(
          icon: AppIcons.settings,
          label: S.notificationPreferences,
          onTap: () =>
              Navigator.of(context)
                  .pushNamed(NotificationSettingsPage.routeName),
        ),
        ProfileMenuTile(
          icon: AppIcons.language,
          label: S.language,
          subtitle: S.languageValue(AppLocale.instance.isArabic),
          // A dialog, not a page: no chevron promising a screen behind it.
          opensPage: false,
          onTap: () => showSettingsLanguageDialog(context),
        ),
        if (themeCubit != null)
          ProfileMenuTile(
            icon: AppIcons.darkMode,
            label: S.darkMode,
            subtitle: dark ? S.darkModeOn : S.darkModeOff,
            opensPage: false,
            onTap: () => themeCubit.toggle(),
          ),
        if (signedIn)
          ProfileMenuTile(
            icon: AppIcons.memory,
            label: S.assistantMemoryTitle,
            onTap: () =>
                Navigator.of(context).pushNamed(AssistantMemoryPage.routeName),
          ),
        _SettingsSectionHeading(S.settingsSectionSupport),
        ProfileMenuTile(
          icon: AppIcons.help,
          label: S.help,
          onTap: () => Navigator.of(context).pushNamed(HelpPage.routeName),
        ),
        ProfileMenuTile(
          icon: AppIcons.shield,
          label: S.privacyPolicy,
          onTap: () =>
              Navigator.of(context).pushNamed(PrivacyPolicyPage.routeName),
        ),
        ProfileMenuTile(
          icon: AppIcons.logout,
          label: S.logOut,
          opensPage: false,
          onTap: () => showLogoutSheet(
            context,
            onConfirm: () => context.read<AuthCubit>().signOut(),
          ),
        ),
      ],
    );
  }
}

class _SettingsSectionHeading extends StatelessWidget {
  const _SettingsSectionHeading(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Padding(
        padding: EdgeInsetsDirectional.fromSTEB(
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.sm,
        ),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            title,
            style: AppFonts.semiBold14(context)
                .copyWith(color: AppColor.textSecondary),
          ),
        ),
      ),
    );
  }
}
