import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/theme/design_motion_scope.dart';
import 'package:new_coffee/core/theme/motion_tokens.dart';
import 'package:new_coffee/core/theme/theme_mode_cubit.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/shared/utils/optional_provider.dart';
import 'package:new_coffee/features/addresses/presentation/views/addresses_page.dart';
import 'package:new_coffee/features/assistant/presentation/views/assistant_memory_page.dart';
import 'package:new_coffee/features/auth/presentation/manager/auth/auth_cubit.dart';
import 'package:new_coffee/features/auth/presentation/manager/current_user/current_user_cubit.dart';
import 'package:new_coffee/features/content/presentation/views/help_page.dart';
import 'package:new_coffee/features/content/presentation/views/privacy_policy_page.dart';
import 'package:new_coffee/features/coupon/presentation/views/coupon_page.dart';
import 'package:new_coffee/features/design/data/model/published_design.dart';
import 'package:new_coffee/features/loyalty/presentation/manager/loyalty/loyalty_cubit.dart';
import 'package:new_coffee/features/loyalty/presentation/views/loyalty_page.dart';
import 'package:new_coffee/features/notifications/presentation/views/notification_settings_page.dart';
import 'package:new_coffee/features/orders/presentation/views/orders_page.dart';
import 'package:new_coffee/features/payment/presentation/views/saved_cards_page.dart';
import 'package:new_coffee/features/profile/presentation/manager/profile/profile_cubit.dart';
import 'package:new_coffee/features/profile/presentation/views/edit_profile_page.dart';
import 'package:new_coffee/features/profile/presentation/views/widgets/logout_bottom_sheet.dart';
import 'package:new_coffee/features/profile/presentation/views/widgets/profile_avatar.dart';
import 'package:new_coffee/features/profile/presentation/views/widgets/profile_image_source_sheet.dart';
import 'package:new_coffee/features/profile/presentation/views/widgets/settings_language_dialog.dart';
import 'package:new_coffee/features/subscriptions/presentation/views/my_subscriptions_page.dart';
import 'package:new_coffee/features/subscriptions/presentation/views/subscription_plans_page.dart';
import 'package:new_coffee/features/customer_bundles/presentation/views/my_bundles_page.dart';
import 'package:new_coffee/features/customer_reservations/presentation/views/my_reservations_page.dart';
import 'package:new_coffee/shared/widgets/app_icon.dart';

/// An everyday account studio, selected only by a published Modern Settings
/// preset. All destinations continue to use their existing routes and cubits.
class ModernSettingsView extends StatefulWidget {
  const ModernSettingsView({super.key, required this.theme});

  final PublishedTheme theme;

  @override
  State<ModernSettingsView> createState() => _ModernSettingsViewState();
}

class _ModernSettingsViewState extends State<ModernSettingsView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entrance;

  @override
  void initState() {
    super.initState();
    _entrance = AnimationController(
      vsync: this,
      duration: MotionTokens.entrance,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _entrance.duration = MotionTokens.forPreset(
      MotionTokens.entrance,
      DesignMotionScope.presetOf(context),
    );
    if (DesignMotionScope.isReduced(context)) {
      _entrance.value = 1;
    } else if (!_entrance.isAnimating && _entrance.value == 0) {
      _entrance.forward();
    }
  }

  @override
  void dispose() {
    _entrance.dispose();
    super.dispose();
  }

  _SettingsPalette _palette(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    Color pick(ThemeColorRole role, Color fallback) =>
        widget.theme.color(role) ?? fallback;
    return _SettingsPalette(
      primary: pick(
        ThemeColorRole.primary,
        dark ? AppColor.modernPrimary : AppColor.modernPrimary,
      ),
      accent: pick(ThemeColorRole.secondary, AppColor.modernSecondary),
      background: pick(
        ThemeColorRole.background,
        dark ? AppColor.darkBackground : AppColor.modernBackground,
      ),
      surface: pick(
        ThemeColorRole.surface,
        dark ? AppColor.darkSurface : AppColor.modernCardSurface,
      ),
      text: pick(
        ThemeColorRole.textPrimary,
        dark ? AppColor.darkText : AppColor.modernTextPrimary,
      ),
      secondaryText: pick(
        ThemeColorRole.textSecondary,
        dark ? AppColor.darkTextSecondary : AppColor.modernTextSecondary,
      ),
      border: pick(
        ThemeColorRole.border,
        dark ? AppColor.darkBorder : AppColor.modernBorder,
      ),
      dark: dark,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = _palette(context);
    return ColoredBox(
      color: p.background,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxWidth = constraints.maxWidth > 560 ? 520.0 : double.infinity;
          return Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: maxWidth,
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  _enter(0, _ProfileHero(palette: p)),
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      AppSpacing.lg,
                      AppSpacing.md,
                      AppSpacing.lg,
                      AppSpacing.xl,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _enter(1, _LoyaltyCard(palette: p)),
                        const SizedBox(height: AppSpacing.xl),
                        _enter(2, _QuickAccess(palette: p)),
                        const SizedBox(height: AppSpacing.xl),
                        _enter(3, _CoffeeServices(palette: p)),
                        const SizedBox(height: AppSpacing.xl),
                        _enter(4, _Preferences(palette: p)),
                        const SizedBox(height: AppSpacing.xl),
                        _enter(5, _SupportAndLogout(palette: p)),
                        const SizedBox(height: AppSpacing.xl),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _enter(int index, Widget child) {
    if (DesignMotionScope.isReduced(context)) return child;
    final start = (index * 0.105).clamp(0.0, 0.62);
    final animation = CurvedAnimation(
      parent: _entrance,
      curve: Interval(
        start,
        (start + 0.38).clamp(0.01, 1),
        curve: MotionTokens.entranceCurve,
      ),
    );
    return FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.025),
          end: Offset.zero,
        ).animate(animation),
        child: child,
      ),
    );
  }
}

class _SettingsPalette {
  const _SettingsPalette({
    required this.primary,
    required this.accent,
    required this.background,
    required this.surface,
    required this.text,
    required this.secondaryText,
    required this.border,
    required this.dark,
  });
  final Color primary, accent, background, surface, text, secondaryText, border;
  final bool dark;
}

class _ProfileHero extends StatelessWidget {
  const _ProfileHero({required this.palette});
  final _SettingsPalette palette;

  @override
  Widget build(BuildContext context) {
    final signedIn = context.watch<CurrentUserCubit>().state.user != null;
    final headerColor = Color.lerp(
      palette.primary,
      AppColor.blackDefault,
      0.16,
    )!;
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.xl,
      ),
      decoration: BoxDecoration(
        color: headerColor,
        borderRadius: const BorderRadius.vertical(
          bottom: Radius.circular(AppRadius.r22),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: AppSizes.px40,
                height: AppSizes.px40,
                padding: const EdgeInsets.all(AppSpacing.xs),
                decoration: BoxDecoration(
                  color: AppColor.whiteColor,
                  borderRadius: BorderRadius.circular(AppRadius.r12),
                ),
                child: Image.asset(
                  'assets/images/logo.png',
                  fit: BoxFit.contain,
                ),
              ),
              const Spacer(),
              Text(
                'NEW COFFEE',
                style: AppFonts.medium12(context).copyWith(
                  color: AppColor.whiteMuted,
                  letterSpacing: AppLetterSpacings.wide,
                ),
              ),
              const Spacer(),
              _RoundHeaderAction(
                icon: AppIcons.edit,
                label: S.yourProfile,
                onTap: () async {
                  await Navigator.of(context)
                      .pushNamed(EditProfilePage.routeName);
                  if (context.mounted) context.read<CurrentUserCubit>().load();
                },
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          Row(
            children: [
              BlocBuilder<ProfileCubit, ProfileState>(
                builder: (context, state) => Semantics(
                  button: true,
                  label: S.profilePicture,
                  child: Material(
                    color: AppColor.transparent,
                    child: InkWell(
                      onTap: () => showProfileImagePicker(context),
                      customBorder: const CircleBorder(),
                      child: SizedBox(
                        width: AppSizes.px62,
                        height: AppSizes.px62,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            ProfileAvatar(state: state, radius: AppSizes.px30),
                            PositionedDirectional(
                              bottom: -AppSpacing.xs,
                              end: -AppSpacing.xs,
                              child: Container(
                                width: AppSizes.px24,
                                height: AppSizes.px24,
                                decoration: BoxDecoration(
                                  color: palette.accent,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Color.lerp(
                                      palette.primary,
                                      AppColor.blackDefault,
                                      0.16,
                                    )!,
                                    width: AppSizes.px2,
                                  ),
                                ),
                                child: AppIcon(
                                  AppIcons.camera,
                                  size: AppIconSize.xs,
                                  color: palette.dark
                                      ? AppColor.inkDefault
                                      : AppColor.whiteColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: BlocBuilder<CurrentUserCubit, CurrentUserState>(
                  builder: (context, state) {
                    final name = state.name;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name.isNotEmpty
                              ? name
                              : (signedIn
                                    ? S.yourProfile
                                    : S.guestWalletDevice),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppFonts.semiBold20(context)
                              .copyWith(color: AppColor.whiteColor),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          signedIn
                              ? (state.user?.email ?? '')
                              : S.guestWalletDevice,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppFonts.regular12(context)
                              .copyWith(color: AppColor.whiteMuted),
                        ),
                      ],
                    );
                  },
                ),
              ),
              Icon(
                AppLocale.instance.isArabic
                    ? AppIcons.backLine
                    : AppIcons.forwardLine,
                color: AppColor.whiteMuted,
                size: AppIconSize.md,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RoundHeaderAction extends StatelessWidget {
  const _RoundHeaderAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: Material(
      color: AppColor.whiteColor.withAlpha(22),
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: const SizedBox(width: AppSizes.px44, height: AppSizes.px44)
            .withChild(
              Center(
                child: AppIcon(
                  icon,
                  size: AppIconSize.md,
                  color: AppColor.whiteColor,
                ),
              ),
            ),
      ),
    ),
  );
}

class _LoyaltyCard extends StatelessWidget {
  const _LoyaltyCard({required this.palette});
  final _SettingsPalette palette;

  @override
  Widget build(BuildContext context) => BlocBuilder<LoyaltyCubit, LoyaltyState>(
    builder: (context, state) {
      final noData = state.isLoading && state.rewards.isEmpty;
      final failed =
          state.error != null && state.rewards.isEmpty && !state.isLoading;
      return Semantics(
        label: S.loyaltyPoints,
        child: Material(
          color: palette.primary,
          borderRadius: BorderRadius.circular(AppRadius.r18),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.r18),
            onTap: failed
                ? null
                : () => Navigator.of(context).pushNamed(LoyaltyPage.routeName),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          S.loyaltyPoints,
                          style: AppFonts.medium14(context)
                              .copyWith(color: AppColor.whiteMuted),
                        ),
                      ),
                      AppIcon(
                        AppIcons.star,
                        size: AppIconSize.lg,
                        color: palette.accent,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (noData)
                    const Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: SizedBox(
                        width: AppSizes.px20,
                        height: AppSizes.px20,
                        child: CircularProgressIndicator(
                          strokeWidth: AppSizes.px2,
                          color: AppColor.whiteColor,
                        ),
                      ),
                    )
                  else if (failed)
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            S.couldNotLoadLoyalty,
                            style: AppFonts.regular14(context)
                                .copyWith(color: AppColor.whiteColor),
                          ),
                        ),
                        Semantics(
                          button: true,
                          label: S.retry,
                          child: InkWell(
                            onTap: () => context.read<LoyaltyCubit>().load(),
                            borderRadius: BorderRadius.circular(AppRadius.r8),
                            child: Padding(
                              padding: const EdgeInsets.all(AppSpacing.sm),
                              child: Text(
                                S.retry,
                                style: AppFonts.semiBold14(context)
                                    .copyWith(color: AppColor.whiteColor),
                              ),
                            ),
                          ),
                        ),
                      ],
                    )
                  else
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          state.balance.toString(),
                          style: AppFonts.semiBold32(context).copyWith(
                            color: AppColor.whiteColor,
                            height: AppTextHeights.tight,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                          child: Text(
                            S.pointsWord,
                            style: AppFonts.medium14(context)
                                .copyWith(color: AppColor.whiteMuted),
                          ),
                        ),
                        const Spacer(),
                        Text(
                          S.loyaltyShowAll,
                          style: AppFonts.medium12(context)
                              .copyWith(color: AppColor.whiteColor),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        AppIcon(
                          AppLocale.instance.isArabic
                              ? AppIcons.backLine
                              : AppIcons.forwardLine,
                          size: AppIconSize.sm,
                          color: palette.accent,
                        ),
                      ],
                    ),
                  if (state.error != null && !failed) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      S.couldNotRefreshWallet,
                      style: AppFonts.regular12(context)
                          .copyWith(color: AppColor.whiteMuted),
                    ),
                  ] else if (!noData && !failed) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      state.isGuest ? S.guestWalletDevice : state.tierLabel,
                      style: AppFonts.regular12(context)
                          .copyWith(color: AppColor.whiteMuted),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _QuickAccess extends StatelessWidget {
  const _QuickAccess({required this.palette});
  final _SettingsPalette palette;
  @override
  Widget build(BuildContext context) {
    final items = [
      _Destination(S.myOrders, AppIcons.receipt, OrdersPage.routeName),
      _Destination(S.myAddresses, AppIcons.location, AddressesPage.routeName),
      _Destination(
        S.paymentMethod,
        AppIcons.creditCard,
        SavedCardsPage.routeName,
      ),
      _Destination(S.coupon, AppIcons.coupon, CouponPage.routeName),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionTitle(S.settingsSectionAccount, palette: palette),
        const SizedBox(height: AppSpacing.md),
        GridView.builder(
          itemCount: items.length,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisExtent: AppSizes.px72,
            crossAxisSpacing: AppSpacing.sm,
            mainAxisSpacing: AppSpacing.sm,
          ),
          itemBuilder: (context, index) =>
              _QuickAction(item: items[index], palette: palette),
        ),
      ],
    );
  }
}

class _Destination {
  const _Destination(this.label, this.icon, this.route);
  final String label;
  final IconData icon;
  final String route;
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({required this.item, required this.palette});
  final _Destination item;
  final _SettingsPalette palette;
  @override
  Widget build(BuildContext context) => Material(
    color: palette.surface,
    borderRadius: BorderRadius.circular(AppRadius.r14),
    child: InkWell(
      onTap: () => Navigator.of(context).pushNamed(item.route),
      borderRadius: BorderRadius.circular(AppRadius.r14),
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpacing.md,
        ),
        child: Row(
          children: [
            _IconWell(icon: item.icon, palette: palette, size: AppSizes.px40),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                item.label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppFonts.medium14(context).copyWith(color: palette.text),
              ),
            ),
            AppIcon(
              AppLocale.instance.isArabic
                  ? AppIcons.backLine
                  : AppIcons.forwardLine,
              size: AppIconSize.sm,
              muted: true,
            ),
          ],
        ),
      ),
    ),
  );
}

class _CoffeeServices extends StatelessWidget {
  const _CoffeeServices({required this.palette});
  final _SettingsPalette palette;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _SectionTitle(S.settingsSectionActivity, palette: palette),
      const SizedBox(height: AppSpacing.md),
      _ServiceTile(
        label: S.mySubscription,
        icon: AppIcons.coffee,
        route: MySubscriptionsPage.routeName,
        palette: palette,
        featured: true,
      ),
      const SizedBox(height: AppSpacing.sm),
      Row(
        children: [
          Expanded(
            child: _ServiceTile(
              label: S.subscriptionPlans,
              icon: AppIcons.sparkles,
              route: SubscriptionPlansPage.routeName,
              palette: palette,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: _ServiceTile(
              label: S.myBundles,
              icon: AppIcons.bundle,
              route: MyBundlesPage.routeName,
              palette: palette,
            ),
          ),
        ],
      ),
      const SizedBox(height: AppSpacing.sm),
      _ServiceTile(
        label: S.myReservations,
        icon: AppIcons.calendar,
        route: MyReservationsPage.routeName,
        palette: palette,
      ),
    ],
  );
}

class _ServiceTile extends StatelessWidget {
  const _ServiceTile({
    required this.label,
    required this.icon,
    required this.route,
    required this.palette,
    this.featured = false,
  });
  final String label, route;
  final IconData icon;
  final _SettingsPalette palette;
  final bool featured;
  @override
  Widget build(BuildContext context) => Material(
    color: palette.surface,
    borderRadius: BorderRadius.circular(AppRadius.r14),
    child: InkWell(
      onTap: () => Navigator.of(context).pushNamed(route),
      borderRadius: BorderRadius.circular(AppRadius.r14),
      child: Padding(
        padding: EdgeInsets.all(featured ? AppSpacing.lg : AppSpacing.md),
        child: Row(
          children: [
            _IconWell(
              icon: icon,
              palette: palette,
              size: featured ? AppSizes.px44 : AppSizes.px40,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style:
                    (featured
                            ? AppFonts.semiBold16(context)
                            : AppFonts.medium14(context))
                        .copyWith(color: palette.text),
              ),
            ),
            AppIcon(
              AppLocale.instance.isArabic
                  ? AppIcons.backLine
                  : AppIcons.forwardLine,
              size: AppIconSize.sm,
              muted: true,
            ),
          ],
        ),
      ),
    ),
  );
}

class _Preferences extends StatelessWidget {
  const _Preferences({required this.palette});
  final _SettingsPalette palette;
  @override
  Widget build(BuildContext context) {
    final themeCubit = context.maybeRead<ThemeModeCubit>();
    final signedIn = context.watch<CurrentUserCubit>().state.user != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionTitle(S.settingsSectionPreferences, palette: palette),
        const SizedBox(height: AppSpacing.md),
        _PreferenceCard(
          palette: palette,
          children: [
            _PreferenceRow(
              icon: AppIcons.notification,
              title: S.notificationPreferences,
              palette: palette,
              onTap: () =>
                  Navigator.of(context)
                      .pushNamed(NotificationSettingsPage.routeName),
            ),
            _PreferenceRow(
              icon: AppIcons.language,
              title: S.language,
              value: S.languageValue(AppLocale.instance.isArabic),
              palette: palette,
              onTap: () => showSettingsLanguageDialog(context),
            ),
            if (themeCubit != null)
              BlocBuilder<ThemeModeCubit, ThemeMode>(
                builder: (context, mode) => _PreferenceRow(
                  icon: AppIcons.darkMode,
                  title: S.darkMode,
                  value: mode == ThemeMode.dark ? S.darkModeOn : S.darkModeOff,
                  palette: palette,
                  onTap: () => themeCubit.toggle(),
                ),
              ),
            if (signedIn)
              _PreferenceRow(
                icon: AppIcons.memory,
                title: S.assistantMemoryTitle,
                palette: palette,
                onTap: () =>
                    Navigator.of(context)
                        .pushNamed(AssistantMemoryPage.routeName),
              ),
          ],
        ),
      ],
    );
  }
}

class _PreferenceCard extends StatelessWidget {
  const _PreferenceCard({required this.palette, required this.children});
  final _SettingsPalette palette;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: palette.surface,
      borderRadius: BorderRadius.circular(AppRadius.r14),
    ),
    child: Column(
      children: [
        for (var i = 0; i < children.length; i++) ...[
          children[i],
          if (i < children.length - 1)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: AppSpacing.lg),
              child: Divider(height: AppSizes.px1, color: palette.border),
            ),
        ],
      ],
    ),
  );
}

class _PreferenceRow extends StatelessWidget {
  const _PreferenceRow({
    required this.icon,
    required this.title,
    required this.palette,
    required this.onTap,
    this.value,
  });
  final IconData icon;
  final String title;
  final String? value;
  final _SettingsPalette palette;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: Material(
      color: AppColor.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.r12),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.md,
          ),
          child: Row(
            children: [
              _IconWell(icon: icon, palette: palette, size: AppSizes.px36),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  title,
                  style: AppFonts.medium14(context)
                      .copyWith(color: palette.text),
                ),
              ),
              if (value != null) ...[
                Flexible(
                  child: Text(
                    value!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppFonts.regular12(context)
                        .copyWith(color: palette.secondaryText),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
              ],
              AppIcon(
                AppLocale.instance.isArabic
                    ? AppIcons.backLine
                    : AppIcons.forwardLine,
                size: AppIconSize.sm,
                muted: true,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _SupportAndLogout extends StatelessWidget {
  const _SupportAndLogout({required this.palette});
  final _SettingsPalette palette;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _SectionTitle(S.settingsSectionSupport, palette: palette),
      const SizedBox(height: AppSpacing.md),
      _PreferenceCard(
        palette: palette,
        children: [
          _PreferenceRow(
            icon: AppIcons.help,
            title: S.help,
            palette: palette,
            onTap: () => Navigator.of(context).pushNamed(HelpPage.routeName),
          ),
          _PreferenceRow(
            icon: AppIcons.shield,
            title: S.privacyPolicy,
            palette: palette,
            onTap: () =>
                Navigator.of(context).pushNamed(PrivacyPolicyPage.routeName),
          ),
        ],
      ),
      const SizedBox(height: AppSpacing.lg),
      Material(
        color: palette.surface,
        borderRadius: BorderRadius.circular(AppRadius.r14),
        child: InkWell(
          onTap: () => showLogoutSheet(
            context,
            onConfirm: () => context.read<AuthCubit>().signOut(),
          ),
          borderRadius: BorderRadius.circular(AppRadius.r14),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.md,
            ),
            child: Row(
              children: [
                _IconWell(
                  icon: AppIcons.logout,
                  palette: palette,
                  size: AppSizes.px40,
                  danger: true,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    S.logOut,
                    style: AppFonts.medium14(context)
                        .copyWith(color: AppColor.errorColor),
                  ),
                ),
                AppIcon(
                  AppLocale.instance.isArabic
                      ? AppIcons.backLine
                      : AppIcons.forwardLine,
                  size: AppIconSize.sm,
                  color: AppColor.errorColor,
                ),
              ],
            ),
          ),
        ),
      ),
    ],
  );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title, {required this.palette});
  final String title;
  final _SettingsPalette palette;
  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      title,
      style: AppFonts.semiBold16(context).copyWith(color: palette.text),
    ),
  );
}

class _IconWell extends StatelessWidget {
  const _IconWell({
    required this.icon,
    required this.palette,
    required this.size,
    this.danger = false,
  });
  final IconData icon;
  final _SettingsPalette palette;
  final double size;
  final bool danger;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: danger
          ? AppColor.errorColor.withAlpha(20)
          : palette.primary.withAlpha(palette.dark ? 52 : 18),
      borderRadius: BorderRadius.circular(AppRadius.r10),
    ),
    child: Center(
      child: AppIcon(
        icon,
        size: AppIconSize.md,
        color: danger ? AppColor.errorColor : palette.primary,
      ),
    ),
  );
}

extension on Widget {
  Widget withChild(Widget child) =>
      SizedBox(width: AppSizes.px44, height: AppSizes.px44, child: child);
}
