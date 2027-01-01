import 'package:new_coffee/core/feedback/app_toastification.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/notifications/data/model/notification_preferences.dart';
import 'package:new_coffee/features/notifications/data/model/push_marketing_consents.dart';
import 'package:new_coffee/features/notifications/presentation/manager/notifications/notifications_cubit.dart';
import 'package:new_coffee/features/notifications/presentation/views/widgets/notification_push_switch.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';

/// Opens the switches of the signed-in customer: the mail channel and the four
/// kinds.
///
/// Every switch is read from, and written to, the server row, so the sheet
/// shows what the store actually holds rather than what this phone once asked
/// for. A change the server refuses leaves the switch where it was and says so.
Future<void> showNotificationPreferencesSheet(BuildContext context) {
  final cubit = context.read<NotificationsCubit>();
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColor.cardSurface,
    isScrollControlled: true,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.r32)),
    ),
    builder: (sheetContext) => BlocProvider.value(
      value: cubit,
      child: const NotificationPreferencesPanel(),
    ),
  );
}

class NotificationPreferencesPanel extends StatelessWidget {
  const NotificationPreferencesPanel({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              S.notificationPreferences,
              style: AppFonts.semiBold18(context),
            ),
            SizedBox(height: AppSpacing.sm),
            Text(
              S.notificationPreferencesHint,
              style: AppFonts.regular16(context)
                  .copyWith(color: AppColor.greyColor),
            ),
            SizedBox(height: AppSpacing.lg),
            BlocBuilder<NotificationsCubit, NotificationsState>(
              buildWhen: (previous, current) =>
                  previous.preferences != current.preferences ||
                  previous.pushEnabled != current.pushEnabled ||
                  previous.pushMarketingConsents !=
                      current.pushMarketingConsents ||
                  previous.pushMarketingConsentsRead !=
                      current.pushMarketingConsentsRead ||
                  previous.pushMarketingConsentsLoadFailed !=
                      current.pushMarketingConsentsLoadFailed,
              builder: (context, state) => Column(
                children: [
                  const _PushSwitchRow(),
                  _EmailSwitchRow(value: state.preferences.emailEnabled),
                  for (final preference in NotificationPreferenceKey.values)
                    _PreferenceRow(
                      preference: preference,
                      value: state.preferences.valueOf(preference),
                    ),
                  SizedBox(height: AppSpacing.md),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      S.pushMarketingConsentTitle,
                      style: AppFonts.semiBold16(context),
                    ),
                  ),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Padding(
                      padding: EdgeInsets.only(top: AppSpacing.xs),
                      child: Text(
                        S.pushMarketingConsentHint,
                        style: AppFonts.regular14(context)
                            .copyWith(color: AppColor.greyColor),
                      ),
                    ),
                  ),
                  if (state.pushMarketingConsentsLoadFailed) ...[
                    Padding(
                      padding: EdgeInsets.only(top: AppSpacing.sm),
                      child: Text(
                        S.pushMarketingConsentUnavailable,
                        style: AppFonts.regular14(context)
                            .copyWith(color: AppColor.greyColor),
                      ),
                    ),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: CustomTextButton(
                        onPressed: context
                            .read<NotificationsCubit>()
                            .loadPushState,
                        child: Text(S.pushMarketingConsentRetry),
                      ),
                    ),
                  ] else ...[
                    _MarketingConsentRow(
                      purpose: PushMarketingPurpose.promotions,
                      title: S.pushMarketingPromotions,
                      subtitle: S.pushMarketingPromotionsHint,
                      value: state.pushMarketingConsents.promotions,
                      enabled: state.pushMarketingConsentsRead,
                    ),
                    _MarketingConsentRow(
                      purpose: PushMarketingPurpose.loyaltyMarketing,
                      title: S.pushMarketingLoyalty,
                      subtitle: S.pushMarketingLoyaltyHint,
                      value: state.pushMarketingConsents.loyaltyMarketing,
                      enabled: state.pushMarketingConsentsRead,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MarketingConsentRow extends StatefulWidget {
  const _MarketingConsentRow({
    required this.purpose,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.enabled,
  });

  final PushMarketingPurpose purpose;
  final String title;
  final String subtitle;
  final bool value;
  final bool enabled;

  @override
  State<_MarketingConsentRow> createState() => _MarketingConsentRowState();
}

class _MarketingConsentRowState extends State<_MarketingConsentRow> {
  bool _saving = false;

  Future<void> _save(bool granted) async {
    if (_saving) return;
    setState(() => _saving = true);
    final saved = await context
        .read<NotificationsCubit>()
        .setPushMarketingConsent(purpose: widget.purpose, granted: granted);
    if (!mounted) return;
    setState(() => _saving = false);
    if (saved) return;
    ScaffoldMessenger.of(context)
        .showAppToast(SnackBar(content: Text(S.preferenceNotSaved)));
  }

  @override
  Widget build(BuildContext context) => SwitchListTile(
    value: widget.value,
    onChanged: widget.enabled && !_saving ? _save : null,
    title: Text(widget.title, style: AppFonts.semiBold16(context)),
    subtitle: Text(
      widget.subtitle,
      style: AppFonts.regular14(context).copyWith(color: AppColor.greyColor),
    ),
    contentPadding: EdgeInsets.zero,
  );
}

class _PushSwitchRow extends StatelessWidget {
  const _PushSwitchRow();

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<NotificationsCubit, NotificationsState>(
        buildWhen: (previous, current) =>
            previous.pushEnabled != current.pushEnabled,
        builder: (context, state) => SwitchListTile(
          value: state.pushEnabled,
          onChanged: (enabled) => setPushAndReport(context, enabled),
          title: Text(S.notifications, style: AppFonts.semiBold16(context)),
          contentPadding: EdgeInsets.zero,
        ),
      );
}

/// The mail channel of the customer, one switch of the server row.
///
/// It sits above the type switches because it gates every kind of mail on its
/// own, exactly like the push switch does for the phone. A write the server
/// refuses leaves the switch where the row left it and says so.
class _EmailSwitchRow extends StatelessWidget {
  const _EmailSwitchRow({required this.value});

  final bool value;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      value: value,
      onChanged: (requested) async {
        final saved = await context.read<NotificationsCubit>().setEmailEnabled(
          requested,
        );
        if (saved || !context.mounted) return;
        ScaffoldMessenger.of(context)
            .showAppToast(SnackBar(content: Text(S.preferenceNotSaved)));
      },
      title: Text(S.preferenceEmail, style: AppFonts.semiBold16(context)),
      subtitle: Text(
        S.preferenceEmailHint,
        style: AppFonts.regular14(context).copyWith(color: AppColor.greyColor),
      ),
      contentPadding: EdgeInsets.zero,
    );
  }
}

/// One type switch, driven entirely by the switches the server holds.
class _PreferenceRow extends StatelessWidget {
  const _PreferenceRow({required this.preference, required this.value});

  final NotificationPreferenceKey preference;
  final bool value;

  @override
  Widget build(BuildContext context) {
    final (title, subtitle) = switch (preference) {
      NotificationPreferenceKey.orderStatus => (
        S.preferenceOrderStatus,
        S.preferenceOrderStatusHint,
      ),
      NotificationPreferenceKey.promo => (
        S.preferencePromo,
        S.preferencePromoHint,
      ),
      NotificationPreferenceKey.loyalty => (
        S.preferenceLoyalty,
        S.preferenceLoyaltyHint,
      ),
      NotificationPreferenceKey.system => (
        S.preferenceSystem,
        S.preferenceSystemHint,
      ),
    };
    return SwitchListTile(
      value: value,
      onChanged: (requested) async {
        final saved = await context
            .read<NotificationsCubit>()
            .setTypePreference(preference, requested);
        if (saved || !context.mounted) return;
        ScaffoldMessenger.of(context)
            .showAppToast(SnackBar(content: Text(S.preferenceNotSaved)));
      },
      title: Text(title, style: AppFonts.semiBold16(context)),
      subtitle: Text(
        subtitle,
        style: AppFonts.regular14(context).copyWith(color: AppColor.greyColor),
      ),
      contentPadding: EdgeInsets.zero,
    );
  }
}
