import 'package:new_coffee/features/design/presentation/design_screen_theme.dart';
import 'brand_shortcut_tile.dart';
import 'package:new_coffee/core/feedback/app_toastification.dart';
import 'package:new_coffee/shared/widgets/design_text.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/config/app_config.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/theme/font_family_cubit.dart';
import 'package:new_coffee/core/theme/theme_mode_cubit.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/addresses/presentation/views/addresses_page.dart';
import 'package:new_coffee/features/assistant/presentation/views/assistant_memory_page.dart';
import 'package:new_coffee/features/auth/presentation/manager/auth/auth_cubit.dart';
import 'package:new_coffee/features/auth/presentation/manager/current_user/current_user_cubit.dart';
import 'package:new_coffee/features/auth/presentation/views/auth_page.dart';
import 'package:new_coffee/features/content/presentation/views/help_page.dart';
import 'package:new_coffee/features/content/presentation/views/privacy_policy_page.dart';
import 'package:new_coffee/features/coupon/presentation/views/coupon_page.dart';
import 'package:new_coffee/features/customer_bundles/presentation/views/my_bundles_page.dart';
import 'package:new_coffee/features/customer_reservations/presentation/views/my_reservations_page.dart';
import 'package:new_coffee/features/loyalty/presentation/views/loyalty_page.dart';
import 'package:new_coffee/features/notifications/presentation/views/notification_settings_page.dart';
import 'package:new_coffee/features/orders/presentation/views/orders_page.dart';
import 'package:new_coffee/features/payment/presentation/views/saved_cards_page.dart';
import 'package:new_coffee/features/profile/presentation/manager/profile/profile_cubit.dart';
import 'package:new_coffee/features/profile/presentation/views/edit_profile_page.dart';
import 'package:new_coffee/features/profile/presentation/views/identity_methods_page.dart';
import 'package:new_coffee/features/profile/presentation/views/widgets/logout_bottom_sheet.dart';
import 'package:new_coffee/features/profile/presentation/views/widgets/profile_menu_tile.dart';
import 'package:new_coffee/features/profile/presentation/views/widgets/settings_appearance_sheet.dart';
import 'package:new_coffee/features/profile/presentation/views/widgets/settings_header.dart';
import 'package:new_coffee/features/profile/presentation/views/widgets/settings_language_dialog.dart';
import 'package:new_coffee/features/subscriptions/presentation/views/my_subscriptions_page.dart';
import 'package:new_coffee/features/subscriptions/presentation/views/subscription_plans_page.dart';
import 'package:new_coffee/shared/utils/optional_provider.dart';
import 'package:new_coffee/shared/widgets/app_icon.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';

const double _settingsCardGap = AppSpacing.sm;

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
                  .showAppToast(SnackBar(content: Text(state.message)));
            }
          },
          child: BlocListener<ProfileCubit, ProfileState>(
            listenWhen: (previous, current) =>
                current.error != null && current.error != previous.error,
            listener: (context, state) {
              ScaffoldMessenger.of(context)
                  .showAppToast(SnackBar(content: Text(state.errorCopy!)));
            },
            child: _SettingsEntries(),
          ),
        ),
      ),
    );
  }
}

/// The header, preference controls, shortcuts, and grouped destinations.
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
    final profile = context.read<ProfileCubit>();
    await Navigator.of(context).pushNamed(EditProfilePage.routeName);
    await cubit.load();
    // Photo selection starts its upload without blocking navigation. Let that
    // operation finish instead of invalidating it with a competing reload.
    if (!profile.state.isUploading) await profile.load();
  }

  @override
  Widget build(BuildContext context) {
    // A memory belongs to an account. A device that is not signed in has no
    // island to review, so the door to it is not shown rather than shown empty.
    final signedIn = context.watch<CurrentUserCubit>().state.user != null;
    // Some isolated previews do not provide theme state; the language control
    // remains available and the theme/font controls are omitted in that case.
    final themeCubit = context.maybeRead<ThemeModeCubit>();
    final fontCubit = context.maybeRead<FontFamilyCubit>();

    return ListView(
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
                const SettingsHeader(),
                DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadius.r22),
                    boxShadow: AppColor.isDarkMode
                        ? null
                        : AppShadows.floatingBottomNavigation,
                  ),
                  child: Material(
                    color:
                        DesignScreenTheme.surfaceOf(context) ??
                        AppColor.cardSurface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.r22),
                      side: BorderSide(color: AppColor.borderColor),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: const _SettingsShortcuts(),
                  ),
                ),
                SizedBox(height: AppSpacing.md),
                _SettingsPreferenceRow(
                  themeCubit: themeCubit,
                  fontCubit: fontCubit,
                ),
                const BrandShortcutTile(),
                SizedBox(height: AppSpacing.lg),
                _SettingsSection(
                  title: S.settingsSectionMyAccount,
                  label: 'myAccount',
                  icon: AppIcons.profile,
                  children: [
                    ProfileMenuTile(
                      icon: AppIcons.profile,
                      label: S.yourProfile,
                      subtitle: S.settingsHintProfile,
                      showDivider: false,
                      onTap: () => _openProfile(context),
                    ),
                    if (signedIn && AppConfig.customerIdentityLinkingEnabled)
                      ProfileMenuTile(
                        icon: AppIcons.shield,
                        label: S.identityMethodsTitle,
                        subtitle: S.settingsHintIdentity,
                        showDivider: false,
                        onTap: () =>
                            Navigator.of(context)
                                .pushNamed(IdentityMethodsPage.routeName),
                      ),
                    ProfileMenuTile(
                      icon: AppIcons.location,
                      label: S.myAddresses,
                      subtitle: S.settingsHintAddresses,
                      showDivider: false,
                      onTap: () =>
                          Navigator.of(context)
                              .pushNamed(AddressesPage.routeName),
                    ),
                    ProfileMenuTile(
                      icon: AppIcons.creditCard,
                      label: S.paymentMethod,
                      subtitle: S.settingsHintPayment,
                      showDivider: false,
                      onTap: () =>
                          Navigator.of(context)
                              .pushNamed(SavedCardsPage.routeName),
                    ),
                  ],
                ),
                SizedBox(height: AppSpacing.lg),
                _SettingsSection(
                  title: S.settingsSectionCoffeeLifestyle,
                  label: 'coffeeLifestyle',
                  icon: AppIcons.coffee,
                  children: [
                    ProfileMenuTile(
                      icon: AppIcons.coffee,
                      label: S.subscriptionPlans,
                      subtitle: S.settingsHintPlans,
                      showDivider: false,
                      onTap: () =>
                          Navigator.of(context)
                              .pushNamed(SubscriptionPlansPage.routeName),
                    ),
                    ProfileMenuTile(
                      icon: AppIcons.repeat,
                      label: S.mySubscription,
                      subtitle: S.settingsHintMySubscription,
                      showDivider: false,
                      onTap: () =>
                          Navigator.of(context)
                              .pushNamed(MySubscriptionsPage.routeName),
                    ),
                    ProfileMenuTile(
                      icon: AppIcons.package,
                      label: S.myBundles,
                      subtitle: S.settingsHintBundles,
                      showDivider: false,
                      onTap: () =>
                          Navigator.of(context)
                              .pushNamed(MyBundlesPage.routeName),
                    ),
                    ProfileMenuTile(
                      icon: AppIcons.calendar,
                      label: S.myReservations,
                      subtitle: S.settingsHintReservations,
                      showDivider: false,
                      onTap: () =>
                          Navigator.of(context)
                              .pushNamed(MyReservationsPage.routeName),
                    ),
                  ],
                ),
                SizedBox(height: AppSpacing.lg),
                _SettingsSection(
                  title: S.settingsSectionPreferencesSupport,
                  label: 'preferencesSupport',
                  icon: AppIcons.settings,
                  children: [
                    ProfileMenuTile(
                      icon: AppIcons.notification,
                      label: S.notificationPreferences,
                      subtitle: S.settingsHintNotifications,
                      showDivider: false,
                      onTap: () =>
                          Navigator.of(context)
                              .pushNamed(NotificationSettingsPage.routeName),
                    ),
                    ProfileMenuTile(
                      icon: AppIcons.help,
                      label: S.help,
                      subtitle: S.settingsHintHelp,
                      showDivider: false,
                      onTap: () =>
                          Navigator.of(context).pushNamed(HelpPage.routeName),
                    ),
                    ProfileMenuTile(
                      icon: AppIcons.shield,
                      label: S.privacyPolicy,
                      subtitle: S.settingsHintPrivacy,
                      showDivider: false,
                      onTap: () =>
                          Navigator.of(context)
                              .pushNamed(PrivacyPolicyPage.routeName),
                    ),
                    if (signedIn)
                      ProfileMenuTile(
                        icon: AppIcons.memory,
                        label: S.assistantMemoryTitle,
                        subtitle: S.settingsHintMemory,
                        showDivider: false,
                        onTap: () =>
                            Navigator.of(context)
                                .pushNamed(AssistantMemoryPage.routeName),
                      ),
                  ],
                ),
                SizedBox(height: AppSpacing.lg),
                _SignOutButton(
                  onTap: () => showLogoutSheet(
                    context,
                    onConfirm: () => context.read<AuthCubit>().signOut(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Two frequently changed preferences shown together, when space permits:
/// language on one side and appearance (color mode + font) on the other.
class _SettingsPreferenceRow extends StatelessWidget {
  const _SettingsPreferenceRow({
    required this.themeCubit,
    required this.fontCubit,
  });

  final ThemeModeCubit? themeCubit;
  final FontFamilyCubit? fontCubit;

  @override
  Widget build(BuildContext context) {
    final preferences = <Widget>[
      _SettingsPreferenceTile(
        icon: AppIcons.language,
        label: S.language,
        value: S.languageValue(AppLocale.instance.isArabic),
        onTap: () => showSettingsLanguageDialog(context),
      ),
      if (themeCubit != null || fontCubit != null)
        _AppearancePreferenceTile(
          themeCubit: themeCubit,
          fontCubit: fontCubit,
        ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 280 ||
            MediaQuery.textScalerOf(context).scale(14) > 17) {
          return Column(spacing: _settingsCardGap, children: preferences);
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: _settingsCardGap,
            children: [for (final tile in preferences) Expanded(child: tile)],
          ),
        );
      },
    );
  }
}

class _AppearancePreferenceTile extends StatelessWidget {
  const _AppearancePreferenceTile({
    required this.themeCubit,
    required this.fontCubit,
  });

  final ThemeModeCubit? themeCubit;
  final FontFamilyCubit? fontCubit;

  String _summary(ThemeMode? mode, CustomerFontFamily? font) {
    final modeLabel = mode == null
        ? null
        : (mode == ThemeMode.dark ? S.darkTheme : S.lightTheme);
    final fontLabel = font?.family;
    if (modeLabel != null && fontLabel != null) {
      return '$modeLabel · $fontLabel';
    }
    return modeLabel ?? fontLabel ?? '';
  }

  @override
  Widget build(BuildContext context) {
    Widget buildTile(ThemeMode? mode, CustomerFontFamily? font) {
      return _SettingsPreferenceTile(
        icon: AppIcons.darkMode,
        label: S.appearance,
        value: _summary(mode, font),
        onTap: () => showSettingsAppearanceSheet(
          context,
          themeCubit: themeCubit,
          fontCubit: fontCubit,
        ),
      );
    }

    if (themeCubit != null && fontCubit != null) {
      return BlocBuilder<ThemeModeCubit, ThemeMode>(
        bloc: themeCubit,
        builder: (context, mode) => BlocBuilder<FontFamilyCubit, CustomerFontFamily>(
          bloc: fontCubit,
          builder: (context, font) => buildTile(mode, font),
        ),
      );
    }
    if (themeCubit != null) {
      return BlocBuilder<ThemeModeCubit, ThemeMode>(
        bloc: themeCubit,
        builder: (context, mode) => buildTile(mode, null),
      );
    }
    return BlocBuilder<FontFamilyCubit, CustomerFontFamily>(
      bloc: fontCubit,
      builder: (context, font) => buildTile(null, font),
    );
  }
}

class _SettingsPreferenceTile extends StatelessWidget {
  const _SettingsPreferenceTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final surface =
        DesignScreenTheme.surfaceOf(context) ?? AppColor.cardSurface;
    return Semantics(
      button: true,
      label: label,
      value: value,
      child: Material(
        color: surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.r18),
          side: BorderSide(color: AppColor.borderColor),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.r18),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppSizes.px64),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              child: Row(
                children: [
                  Container(
                    width: AppSizes.px40,
                    height: AppSizes.px40,
                    decoration: BoxDecoration(
                      color: AppColor.primarySoft,
                      borderRadius: BorderRadius.circular(AppRadius.r12),
                      border: Border.all(
                        color: AppColor.primaryRing.withAlpha(45),
                      ),
                    ),
                    child: Center(
                      child: AppIcon(
                        icon,
                        size: AppIconSize.lg,
                        color: AppColor.isDarkMode
                            ? AppColor.textPrimary
                            : AppColor.primaryColorDeep,
                      ),
                    ),
                  ),
                  SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ExcludeSemantics(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppFonts.semiBold14(context),
                          ),
                        ),
                        SizedBox(height: AppSpacing.xxs),
                        ExcludeSemantics(
                          child: Text(
                            value,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppFonts.regular12(context)
                                .copyWith(color: AppColor.textSecondary),
                          ),
                        ),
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

/// Direct links for the three most commonly revisited customer destinations.
class _SettingsShortcuts extends StatelessWidget {
  const _SettingsShortcuts();

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _SettingsShortcut(
              icon: AppIcons.package,
              label: S.myOrders,
              onTap: () =>
                  Navigator.of(context).pushNamed(OrdersPage.routeName),
            ),
          ),
          VerticalDivider(
            width: AppSizes.px1,
            indent: AppSpacing.md,
            endIndent: AppSpacing.md,
            color: AppColor.borderColor,
          ),
          Expanded(
            child: _SettingsShortcut(
              icon: AppIcons.star,
              label: S.loyaltyPoints,
              onTap: () =>
                  Navigator.of(context).pushNamed(LoyaltyPage.routeName),
            ),
          ),
          VerticalDivider(
            width: AppSizes.px1,
            indent: AppSpacing.md,
            endIndent: AppSpacing.md,
            color: AppColor.borderColor,
          ),
          Expanded(
            child: _SettingsShortcut(
              icon: AppIcons.coupon,
              label: S.coupon,
              onTap: () =>
                  Navigator.of(context).pushNamed(CouponPage.routeName),
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsShortcut extends StatelessWidget {
  const _SettingsShortcut({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: AppColor.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppDimensions.controlRadius),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppSizes.px72),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: AppSpacing.xs,
                vertical: AppSpacing.md,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: AppSizes.px40,
                    height: AppSizes.px40,
                    decoration: BoxDecoration(
                      color: AppColor.primarySoft,
                      borderRadius: BorderRadius.circular(AppRadius.r12),
                      border: Border.all(
                        color: AppColor.primaryRing.withAlpha(45),
                      ),
                    ),
                    child: Center(
                      child: AppIcon(
                        icon,
                        size: AppIconSize.lg,
                        color: AppColor.isDarkMode
                            ? AppColor.textPrimary
                            : AppColor.primaryColorDeep,
                      ),
                    ),
                  ),
                  SizedBox(height: AppSpacing.sm),
                  ExcludeSemantics(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppFonts.semiBold12(context),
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

class _SettingsSection extends StatelessWidget {
  const _SettingsSection({
    required this.label,
    required this.title,
    required this.icon,
    required this.children,
  });

  final String title;
  final String label;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsetsDirectional.only(
            start: AppSpacing.xs,
            bottom: AppSpacing.sm,
          ),
          child: Row(
            children: [
              Container(
                width: AppSizes.px28,
                height: AppSizes.px28,
                decoration: BoxDecoration(
                  color: AppColor.primarySoft,
                  borderRadius: BorderRadius.circular(AppRadius.r8),
                ),
                child: Center(
                  child: AppIcon(
                    icon,
                    size: AppIconSize.sm,
                    color: AppColor.isDarkMode
                        ? AppColor.textPrimary
                        : AppColor.primaryColorDeep,
                  ),
                ),
              ),
              SizedBox(width: AppSpacing.sm),
              Expanded(
                child: DesignText(
                  title,
                  page: 'settings',
                  label: label,
                  style: AppFonts.semiBold16(context),
                ),
              ),
            ],
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.r22),
            boxShadow: AppColor.isDarkMode
                ? null
                : AppShadows.floatingBottomNavigation,
          ),
          child: Material(
            color:
                DesignScreenTheme.surfaceOf(context) ?? AppColor.cardSurface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.r22),
              side: BorderSide(color: AppColor.borderColor),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var index = 0; index < children.length; index++) ...[
                  children[index],
                  if (index < children.length - 1)
                    Padding(
                      padding: EdgeInsetsDirectional.only(
                        start: AppSpacing.lg + AppSizes.px42 + AppSpacing.md,
                        end: AppSpacing.lg,
                      ),
                      child: Divider(
                        height: AppSizes.px1,
                        color: AppColor.borderColor,
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _SignOutButton extends StatelessWidget {
  const _SignOutButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return CustomFilledButton(
      onPressed: onTap,
      style: FilledButton.styleFrom(
        backgroundColor: AppColor.errorSurface,
        foregroundColor: AppColor.errorColor,
        minimumSize: Size.fromHeight(AppDimensions.buttonHeight),
        padding: EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        side: BorderSide(
          color: AppColor.errorColor.withValues(alpha: 0.22),
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppDimensions.buttonRadius),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: AppIcon(
              AppIcons.logout,
              size: AppIconSize.xl,
              color: AppColor.errorColor,
            ),
          ),
          SizedBox(width: AppSpacing.sm),
          Flexible(
            child: Text(
              S.logOut,
              style: AppFonts.semiBold16(context)
                  .copyWith(color: AppColor.errorColor),
            ),
          ),
        ],
      ),
    );
  }
}
