import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/features/marketing/domain/entities/marketing_entities.dart';
import 'package:admin_app/features/marketing/presentation/manager/marketing_cubit.dart';
import 'package:admin_app/features/marketing/presentation/manager/marketing_state.dart';
import 'package:admin_app/features/marketing/presentation/widgets/campaign_dialogs.dart';
import 'package:admin_app/shared/widgets/admin_empty_state.dart';
import 'package:admin_app/shared/widgets/admin_state_view.dart';
import 'package:admin_app/shared/widgets/admin_status_badge.dart';
import 'package:admin_app/shared/widgets/admin_surface.dart';
import 'package:admin_app/shared/widgets/app_icon.dart';
import 'package:admin_app/shared/widgets/custom_btn.dart';

/// Marketing workspace for the campaign channels that are actually configured.
/// Social networks are shown as unavailable until a real publishing integration
/// is connected; the page never implies that a post was published externally.
class MarketingHubPage extends StatelessWidget {
  const MarketingHubPage({
    super.key,
    this.canCreate = false,
    this.canReview = false,
    this.canSchedule = false,
    this.canSend = false,
    this.canReadConsent = false,
    this.cubit,
  });

  final bool canCreate;
  final bool canReview;
  final bool canSchedule;
  final bool canSend;
  final bool canReadConsent;
  final MarketingCubit? cubit;

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: cubit ?? MarketingCubit(),
      child: _HubBody(
        canCreate: canCreate,
        canReview: canReview,
        canSchedule: canSchedule,
        canSend: canSend,
        canReadConsent: canReadConsent,
      ),
    );
  }
}

class _HubBody extends StatefulWidget {
  const _HubBody({
    required this.canCreate,
    required this.canReview,
    required this.canSchedule,
    required this.canSend,
    required this.canReadConsent,
  });

  final bool canCreate;
  final bool canReview;
  final bool canSchedule;
  final bool canSend;
  final bool canReadConsent;

  @override
  State<_HubBody> createState() => _HubBodyState();
}

class _HubBodyState extends State<_HubBody> {
  late final MarketingCubit _cubit;

  @override
  void initState() {
    super.initState();
    _cubit = context.read<MarketingCubit>();
    if (_cubit.state.status == MarketingLoadStatus.initial) {
      _cubit.load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MarketingCubit, MarketingState>(
      builder: (context, state) {
        if (state.status == MarketingLoadStatus.loading) {
          return const AdminLoadingView();
        }
        if (state.status == MarketingLoadStatus.failure) {
          return AdminFailureView(
            message: _unavailableMessage(state.error),
            onRetry: _cubit.refresh,
          );
        }
        return DefaultTabController(
          length: 7,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _PageHeading(
                canCreate: widget.canCreate,
                onCreate: () => showCampaignCreateDialog(context, _cubit),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.md,
                  0,
                  AppSpacing.md,
                  AppSpacing.sm,
                ),
                child: _MarketingTabBar(),
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _OverviewTab(
                      state: state,
                      canCreate: widget.canCreate,
                      onCreate: () => showCampaignCreateDialog(context, _cubit),
                    ),
                    _CampaignsTab(
                      state: state,
                      cubit: _cubit,
                      permissions: widget,
                    ),
                    _AudienceTab(cubit: _cubit),
                    _ConsentTab(
                      state: state,
                      cubit: _cubit,
                      canRead: widget.canReadConsent,
                    ),
                    _DeliveryTab(state: state),
                    const _TemplatesTab(),
                    const _ToolsTab(),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  String _unavailableMessage(String? error) {
    if (error != null && error.contains('PGRST202')) {
      return 'Marketing backend is not applied yet (RPC missing). '
          'Apply the approved migrations to enable this section.';
    }
    return error ?? 'Failed to load marketing data.';
  }
}

class _PageHeading extends StatelessWidget {
  const _PageHeading({required this.canCreate, required this.onCreate});

  final bool canCreate;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: adminFlagBackground(
                theme,
                AppColor.adminAccent,
                AppColor.adminAccentSurface,
              ),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: AppIcon(
              AppIcons.promotion,
              size: 21,
              color: adminFlagForeground(theme, AppColor.adminAccent),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  S.marketingHub,
                  style: TextStyle(
                    color: adminHeadingColor(theme),
                    fontSize: AppFontSizes.size17,
                    fontWeight: AppFontWeights.bold,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  S.marketingHubSubtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: adminMutedColor(theme),
                    fontSize: AppFontSizes.size9_5,
                  ),
                ),
              ],
            ),
          ),
          if (canCreate) ...[
            const SizedBox(width: AppSpacing.sm),
            CustomBtn(
              text: S.marketingNewCampaign,
              onPressed: onCreate,
              leadingIcon: const AppIcon(AppIcons.add01, size: AppSizes.px16),
              height: 42,
            ),
          ],
        ],
      ),
    );
  }
}

class _MarketingTabBar extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: adminTintedSurfaceColor(theme),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: adminCardBorderColor(theme)),
      ),
      child: TabBar(
        isScrollable: true,
        tabAlignment: TabAlignment.start,
        dividerColor: Colors.transparent,
        indicatorSize: TabBarIndicatorSize.tab,
        indicator: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(AppRadius.sm),
          boxShadow: adminIsDark(theme)
              ? const []
              : const [
                  BoxShadow(
                    color: AppColor.inkWashSoft,
                    blurRadius: 8,
                    offset: Offset(0, 2),
                  ),
                ],
        ),
        labelColor: adminFlagForeground(theme, AppColor.adminAccent),
        unselectedLabelColor: adminMutedColor(theme),
        labelStyle: const TextStyle(
          fontSize: AppFontSizes.size9_5,
          fontWeight: AppFontWeights.bold,
        ),
        unselectedLabelStyle: const TextStyle(
          fontSize: AppFontSizes.size9_5,
          fontWeight: AppFontWeights.medium,
        ),
        tabs: [
          Tab(text: S.marketingOverview),
          Tab(text: S.marketingCampaigns),
          Tab(text: S.marketingAudience),
          Tab(text: S.marketingConsent),
          Tab(text: S.marketingDelivery),
          Tab(text: S.marketingTemplates),
          Tab(text: S.marketingTools),
        ],
      ),
    );
  }
}

class _OverviewTab extends StatelessWidget {
  const _OverviewTab({
    required this.state,
    required this.canCreate,
    required this.onCreate,
  });

  final MarketingState state;
  final bool canCreate;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < AppBreakpoints.cardGrid;
        return ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            _CampaignHero(
              compact: compact,
              canCreate: canCreate,
              onCreate: onCreate,
            ),
            const SizedBox(height: AppSpacing.lg),
            _SectionHeading(
              title: S.marketingOverview,
              subtitle: S.marketingHubSubtitle,
              icon: AppIcons.chartLineData01,
            ),
            const SizedBox(height: AppSpacing.sm),
            _MarketingMetrics(overview: state.overview),
            const SizedBox(height: AppSpacing.xl),
            _ChannelsSection(compact: compact),
            const SizedBox(height: AppSpacing.xl),
            _RecentCampaignsSection(
              campaigns: state.overview.recent,
              canCreate: canCreate,
              onCreate: onCreate,
            ),
            const SizedBox(height: AppSpacing.lg),
            const _AudienceSafetyNote(),
          ],
        );
      },
    );
  }
}

class _CampaignHero extends StatelessWidget {
  const _CampaignHero({
    required this.compact,
    required this.canCreate,
    required this.onCreate,
  });

  final bool compact;
  final bool canCreate;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xs,
          ),
          decoration: BoxDecoration(
            color: AppColor.whiteColor.withValues(alpha: .12),
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(
              color: AppColor.whiteColor.withValues(alpha: .2),
            ),
          ),
          child: Text(
            S.marketingHeroEyebrow,
            style: const TextStyle(
              color: AppColor.whiteColor,
              fontSize: AppFontSizes.size8_5,
              fontWeight: AppFontWeights.bold,
              letterSpacing: 1.1,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          S.marketingHeroTitle,
          maxLines: compact ? 3 : 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: AppColor.whiteColor,
            fontSize: compact ? AppFontSizes.size17 : AppFontSizes.size21,
            fontWeight: AppFontWeights.bold,
            height: AppTextHeights.line1_35,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Text(
            S.marketingHeroDescription,
            style: TextStyle(
              color: AppColor.whiteColor.withValues(alpha: .82),
              fontSize: AppFontSizes.size10_5,
              height: AppTextHeights.line1_5,
            ),
          ),
        ),
        if (canCreate) ...[
          const SizedBox(height: AppSpacing.lg),
          FilledButton.icon(
            key: const Key('marketing-hero-create'),
            onPressed: onCreate,
            icon: const AppIcon(AppIcons.add01, size: AppSizes.px16),
            label: Text(S.marketingNewCampaign),
            style: FilledButton.styleFrom(
              foregroundColor: AppColor.adminAccent,
              backgroundColor: AppColor.whiteColor,
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.sm,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
            ),
          ),
        ],
      ],
    );

    return Container(
      key: const Key('marketing-hero'),
      padding: EdgeInsets.all(compact ? AppSpacing.lg : AppSpacing.xl),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [
            AppColor.adminAccent,
            Color.lerp(AppColor.adminAccent, AppColor.adminHeading, .42)!,
          ],
        ),
        borderRadius: BorderRadius.circular(AppRadius.xl),
        boxShadow: adminIsDark(theme)
            ? const []
            : const [
                BoxShadow(
                  color: AppColor.inkWashSoft,
                  blurRadius: 24,
                  offset: Offset(0, 8),
                ),
              ],
      ),
      child: Stack(
        children: [
          PositionedDirectional(
            end: -14,
            top: -28,
            child: IgnorePointer(
              child: Icon(
                AppIcons.chartLineData01,
                size: compact ? 100 : 150,
                color: AppColor.whiteColor.withValues(alpha: .08),
              ),
            ),
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: compact ? double.infinity : 760,
              ),
              child: content,
            ),
          ),
        ],
      ),
    );
  }
}

class _MarketingMetrics extends StatelessWidget {
  const _MarketingMetrics({required this.overview});

  final MarketingOverview overview;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 920
            ? 6
            : constraints.maxWidth >= 600
            ? 3
            : 2;
        final width =
            (constraints.maxWidth - AppSpacing.sm * (columns - 1)) / columns;
        final metrics = <(String, int, IconData)>[
          (
            S.marketingTotalCampaigns,
            overview.totalCampaigns,
            AppIcons.promotion,
          ),
          (S.marketingActive, overview.activeCampaigns, AppIcons.playCircle),
          (
            S.marketingScheduled,
            overview.scheduledCampaigns,
            AppIcons.calendar01,
          ),
          (
            S.marketingCompleted,
            overview.completedCampaigns,
            AppIcons.checkmarkCircle01,
          ),
          (S.marketingRecipients, overview.totalRecipients, AppIcons.userGroup),
          (S.marketingSent, overview.totalSent, AppIcons.sent),
        ];
        return Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final metric in metrics)
              SizedBox(
                width: width,
                child: _MarketingMetricCard(
                  label: metric.$1,
                  value: '${metric.$2}',
                  icon: metric.$3,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _MarketingMetricCard extends StatelessWidget {
  const _MarketingMetricCard({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      height: 104,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: adminCardBorderColor(theme)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: adminMutedColor(theme),
                    fontSize: AppFontSizes.size9,
                    fontWeight: AppFontWeights.semiBold,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Container(
                width: AppSizes.px30,
                height: AppSizes.px30,
                decoration: BoxDecoration(
                  color: adminFlagBackground(
                    theme,
                    AppColor.adminAccent,
                    AppColor.adminAccentSurface,
                  ),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: AppIcon(
                  icon,
                  size: AppSizes.px16,
                  color: adminFlagForeground(theme, AppColor.adminAccent),
                ),
              ),
            ],
          ),
          const Spacer(),
          Text(
            value,
            key: Key('marketing-metric-$label'),
            style: TextStyle(
              color: adminHeadingColor(theme),
              fontSize: AppFontSizes.size21,
              fontWeight: AppFontWeights.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class _ChannelsSection extends StatelessWidget {
  const _ChannelsSection({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeading(
          title: S.marketingChannels,
          subtitle: S.marketingSocialIntro,
          icon: AppIcons.globe02,
        ),
        const SizedBox(height: AppSpacing.sm),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 900
                ? 3
                : constraints.maxWidth >= 520
                ? 2
                : 1;
            final width =
                (constraints.maxWidth - AppSpacing.sm * (columns - 1)) /
                columns;
            final channels = <_MarketingChannelData>[
              _MarketingChannelData(
                title: S.marketingChannelPush,
                subtitle: S.marketingChannelPushDescription,
                icon: AppIcons.notification01,
                available: true,
              ),
              _MarketingChannelData(
                title: S.marketingChannelEmail,
                subtitle: S.marketingChannelEmailDescription,
                icon: AppIcons.email,
                available: true,
              ),
              _MarketingChannelData(
                title: S.marketingChannelMeta,
                subtitle: S.marketingPlatformMetaDescription,
                icon: AppIcons.globe,
                available: false,
              ),
              _MarketingChannelData(
                title: S.marketingChannelTikTok,
                subtitle: S.marketingPlatformTikTokDescription,
                icon: AppIcons.smartPhone01,
                available: false,
              ),
              _MarketingChannelData(
                title: S.marketingChannelSnapchat,
                subtitle: S.marketingPlatformSnapchatDescription,
                icon: AppIcons.image01,
                available: false,
              ),
            ];
            return Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (var index = 0; index < channels.length; index++)
                  SizedBox(
                    key: Key('marketing-channel-$index'),
                    width: width,
                    child: _ChannelCard(channel: channels[index]),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: AppSpacing.sm),
        Container(
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: BoxDecoration(
            color: adminFlagBackground(
              theme,
              AppColor.adminInfo,
              AppColor.adminInfoSurface,
            ),
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppIcon(
                AppIcons.informationCircle,
                size: AppSizes.px16,
                color: adminFlagForeground(theme, AppColor.adminInfo),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      S.marketingSocialUnavailable,
                      style: TextStyle(
                        color: adminFlagForeground(theme, AppColor.adminInfo),
                        fontSize: AppFontSizes.size9,
                        fontWeight: AppFontWeights.bold,
                        height: AppTextHeights.line1_45,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      S.marketingSocialChannelsNote,
                      style: TextStyle(
                        color: adminFlagForeground(theme, AppColor.adminInfo),
                        fontSize: AppFontSizes.size8_5,
                        height: AppTextHeights.line1_45,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MarketingChannelData {
  const _MarketingChannelData({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.available,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool available;
}

class _ChannelCard extends StatelessWidget {
  const _ChannelCard({required this.channel});

  final _MarketingChannelData channel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final foreground = channel.available
        ? AppColor.adminAccent
        : adminMutedColor(theme);
    return Container(
      constraints: const BoxConstraints(minHeight: 100),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: adminCardBorderColor(theme)),
      ),
      child: Row(
        children: [
          Container(
            width: AppSizes.px40,
            height: AppSizes.px40,
            decoration: BoxDecoration(
              color: channel.available
                  ? adminFlagBackground(
                      theme,
                      AppColor.adminAccent,
                      AppColor.adminAccentSurface,
                    )
                  : adminTintedSurfaceColor(theme),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: AppIcon(
              channel.icon,
              size: AppSizes.px20,
              color: foreground,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  channel.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: adminHeadingColor(theme),
                    fontSize: AppFontSizes.size10_5,
                    fontWeight: AppFontWeights.bold,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  channel.subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: adminMutedColor(theme),
                    fontSize: AppFontSizes.size8_5,
                    height: AppTextHeights.line1_4,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: [
                    Container(
                      width: AppSizes.px6,
                      height: AppSizes.px6,
                      decoration: BoxDecoration(
                        color: channel.available
                            ? AppColor.trendPositive
                            : adminMutedColor(theme),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Flexible(
                      child: Text(
                        channel.available
                            ? S.marketingChannelAvailable
                            : S.marketingChannelNotConnected,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: foreground,
                          fontSize: AppFontSizes.size8,
                          fontWeight: AppFontWeights.semiBold,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RecentCampaignsSection extends StatelessWidget {
  const _RecentCampaignsSection({
    required this.campaigns,
    required this.canCreate,
    required this.onCreate,
  });

  final List<MarketingCampaign> campaigns;
  final bool canCreate;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeading(
          title: S.marketingRecentCampaigns,
          subtitle: S.marketingCampaignWorkspace,
          icon: AppIcons.promotion,
          trailing: campaigns.isNotEmpty
              ? TextButton(
                  onPressed: () =>
                      DefaultTabController.of(context).animateTo(1),
                  child: Text(S.marketingViewAll),
                )
              : null,
        ),
        const SizedBox(height: AppSpacing.sm),
        if (campaigns.isEmpty)
          _CampaignsEmptyCard(canCreate: canCreate, onCreate: onCreate)
        else
          ...campaigns
              .take(5)
              .map(
                (campaign) => Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: _CampaignCard(campaign: campaign),
                ),
              ),
      ],
    );
  }
}

class _CampaignsEmptyCard extends StatelessWidget {
  const _CampaignsEmptyCard({required this.canCreate, required this.onCreate});

  final bool canCreate;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: adminCardBorderColor(theme)),
      ),
      child: Row(
        children: [
          Container(
            width: AppSizes.px44,
            height: AppSizes.px44,
            decoration: BoxDecoration(
              color: adminFlagBackground(
                theme,
                AppColor.adminAccent,
                AppColor.adminAccentSurface,
              ),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: AppIcon(
              AppIcons.promotion,
              size: AppSizes.px20,
              color: adminFlagForeground(theme, AppColor.adminAccent),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  S.marketingNoRecentCampaigns,
                  style: TextStyle(
                    color: adminHeadingColor(theme),
                    fontSize: AppFontSizes.size10_5,
                    fontWeight: AppFontWeights.bold,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  S.marketingCampaignsEmptyDescription,
                  style: TextStyle(
                    color: adminMutedColor(theme),
                    fontSize: AppFontSizes.size9,
                    height: AppTextHeights.line1_45,
                  ),
                ),
              ],
            ),
          ),
          if (canCreate) ...[
            const SizedBox(width: AppSpacing.sm),
            OutlinedButton.icon(
              onPressed: onCreate,
              icon: const AppIcon(AppIcons.add01, size: AppSizes.px16),
              label: Text(S.marketingNewCampaign),
            ),
          ],
        ],
      ),
    );
  }
}

class _CampaignCard extends StatelessWidget {
  const _CampaignCard({required this.campaign, this.onTap});

  final MarketingCampaign campaign;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: adminCardBorderColor(theme)),
          ),
          child: Row(
            children: [
              Container(
                width: AppSizes.px40,
                height: AppSizes.px40,
                decoration: BoxDecoration(
                  color: adminFlagBackground(
                    theme,
                    AppColor.adminAccent,
                    AppColor.adminAccentSurface,
                  ),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: AppIcon(
                  _channelIcon(campaign.channel),
                  size: AppSizes.px20,
                  color: adminFlagForeground(theme, AppColor.adminAccent),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      campaign.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: adminHeadingColor(theme),
                        fontSize: AppFontSizes.size10_5,
                        fontWeight: AppFontWeights.bold,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xxs,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _MetadataPill(label: _channelLabel(campaign.channel)),
                        _MetadataPill(label: _purposeLabel(campaign.purpose)),
                        Text(
                          '${campaign.sentTotal} / ${campaign.recipientTotal} ${S.marketingSentMetric}',
                          style: TextStyle(
                            color: adminMutedColor(theme),
                            fontSize: AppFontSizes.size8_5,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              _statusBadge(theme, campaign.status),
              if (onTap != null) ...[
                const SizedBox(width: AppSpacing.xs),
                AppIcon(
                  AppIcons.arrowRight01,
                  size: AppSizes.px16,
                  color: adminMutedColor(theme),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MetadataPill extends StatelessWidget {
  const _MetadataPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: adminTintedSurfaceColor(theme),
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: adminBodyColor(theme),
          fontSize: AppFontSizes.size8,
          fontWeight: AppFontWeights.medium,
        ),
      ),
    );
  }
}

class _AudienceSafetyNote extends StatelessWidget {
  const _AudienceSafetyNote();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: adminFlagBackground(
          theme,
          AppColor.trendPositive,
          AppColor.trendPositiveSurface,
        ),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
          color: AppColor.trendPositive.withValues(alpha: .18),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppIcon(
            AppIcons.securityCheck,
            size: AppSizes.px20,
            color: adminFlagForeground(theme, AppColor.trendPositive),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  S.marketingAudienceSafetyTitle,
                  style: TextStyle(
                    color: adminFlagForeground(theme, AppColor.trendPositive),
                    fontSize: AppFontSizes.size10,
                    fontWeight: AppFontWeights.bold,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  S.marketingAudienceSafetyDescription,
                  style: TextStyle(
                    color: adminBodyColor(theme),
                    fontSize: AppFontSizes.size9,
                    height: AppTextHeights.line1_45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({
    required this.title,
    required this.subtitle,
    required this.icon,
    this.trailing,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Container(
          width: AppSizes.px34,
          height: AppSizes.px34,
          decoration: BoxDecoration(
            color: adminFlagBackground(
              theme,
              AppColor.adminAccent,
              AppColor.adminAccentSurface,
            ),
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
          child: AppIcon(
            icon,
            size: AppSizes.px16,
            color: adminFlagForeground(theme, AppColor.adminAccent),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: adminHeadingColor(theme),
                  fontSize: AppFontSizes.size12,
                  fontWeight: AppFontWeights.bold,
                ),
              ),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: adminMutedColor(theme),
                  fontSize: AppFontSizes.size8_5,
                ),
              ),
            ],
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: AppSpacing.xs),
          trailing!,
        ],
      ],
    );
  }
}

class _CampaignsTab extends StatelessWidget {
  const _CampaignsTab({
    required this.state,
    required this.cubit,
    required this.permissions,
  });

  final MarketingState state;
  final MarketingCubit cubit;
  final _HubBody permissions;

  @override
  Widget build(BuildContext context) {
    if (state.campaigns.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: _CampaignsEmptyCard(
          canCreate: permissions.canCreate,
          onCreate: () => showCampaignCreateDialog(context, cubit),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        _SectionHeading(
          title: S.marketingCampaignWorkspace,
          subtitle: S.marketingHubSubtitle,
          icon: AppIcons.promotion,
          trailing: permissions.canCreate
              ? OutlinedButton.icon(
                  onPressed: () => showCampaignCreateDialog(context, cubit),
                  icon: const AppIcon(AppIcons.add01, size: AppSizes.px16),
                  label: Text(S.marketingNewCampaign),
                )
              : null,
        ),
        const SizedBox(height: AppSpacing.md),
        ...state.campaigns.map(
          (campaign) => Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: _CampaignCard(
              campaign: campaign,
              onTap: () => showCampaignDetailSheet(
                context,
                cubit,
                campaign,
                permissions,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _AudienceTab extends StatelessWidget {
  const _AudienceTab({required this.cubit});

  final MarketingCubit cubit;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MarketingCubit, MarketingState>(
      bloc: cubit,
      builder: (context, state) {
        final eligible = state.campaigns
            .where(
              (campaign) =>
                  campaign.status == MarketingCampaignStatus.scheduled ||
                  campaign.status == MarketingCampaignStatus.processing,
            )
            .length;
        return ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            _AudienceSafetyNote(),
            const SizedBox(height: AppSpacing.md),
            _MarketingMetricCard(
              label: S.marketingScheduled,
              value: '$eligible',
              icon: AppIcons.userGroup,
            ),
          ],
        );
      },
    );
  }
}

class _ConsentTab extends StatefulWidget {
  const _ConsentTab({
    required this.state,
    required this.cubit,
    required this.canRead,
  });

  final MarketingState state;
  final MarketingCubit cubit;
  final bool canRead;

  @override
  State<_ConsentTab> createState() => _ConsentTabState();
}

class _ConsentTabState extends State<_ConsentTab> {
  final TextEditingController _userController = TextEditingController();

  @override
  void dispose() {
    _userController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.canRead) {
      return AdminEmptyState(
        icon: AppIcons.shield01,
        message: S.marketingConsentRequired,
      );
    }
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        _AudienceSafetyNote(),
        const SizedBox(height: AppSpacing.md),
        AdminSectionCard(
          title: S.marketingConsent,
          subtitle: S.marketingConsentIntro,
          leading: AppIcon(
            AppIcons.securityCheck,
            size: AppSizes.px18,
            color: adminFlagForeground(theme, AppColor.adminAccent),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _userController,
                decoration: InputDecoration(
                  labelText: S.marketingCustomerUserId,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: CustomBtn(
                  text: S.marketingLoadConsents,
                  onPressed: () {
                    final id = _userController.text.trim();
                    if (id.isNotEmpty) widget.cubit.loadConsents(id);
                  },
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        ...widget.state.consents.map(
          (consent) => Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: _ConsentCard(consent: consent),
          ),
        ),
      ],
    );
  }
}

class _ConsentCard extends StatelessWidget {
  const _ConsentCard({required this.consent});

  final ConsentState consent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = consent.isGranted
        ? AppColor.trendPositive
        : AppColor.trendNegative;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: adminCardBorderColor(theme)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${consent.channel} • ${consent.purpose}',
              style: TextStyle(
                color: adminHeadingColor(theme),
                fontSize: AppFontSizes.size10,
                fontWeight: AppFontWeights.semiBold,
              ),
            ),
          ),
          AdminStatusBadge(
            label: consent.isGranted ? S.marketingGranted : S.marketingRevoked,
            color: color,
          ),
        ],
      ),
    );
  }
}

class _DeliveryTab extends StatelessWidget {
  const _DeliveryTab({required this.state});

  final MarketingState state;

  @override
  Widget build(BuildContext context) {
    if (state.recipients.isEmpty && state.attempts.isEmpty) {
      return AdminEmptyState(
        icon: AppIcons.notification01,
        message: S.marketingNoDeliveryData,
        hint: S.marketingHintDelivery,
      );
    }
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        _SectionHeading(
          title: S.marketingDeliveryAttempts,
          subtitle: S.marketingHintDelivery,
          icon: AppIcons.sent,
        ),
        const SizedBox(height: AppSpacing.md),
        ...state.attempts.map(
          (attempt) => _DeliveryRow(
            title:
                '${attempt.channel} • ${S.marketingAttempt} ${attempt.attemptNumber}',
            detail:
                attempt.errorCode ?? attempt.providerStatus ?? attempt.status,
            status: attempt.status,
          ),
        ),
        if (state.recipients.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          _SectionHeading(
            title: S.marketingRecipients,
            subtitle: S.marketingAudienceSafetyDescription,
            icon: AppIcons.userGroup,
          ),
          const SizedBox(height: AppSpacing.sm),
          ...state.recipients.map(
            (recipient) => _DeliveryRow(
              title: recipient.userId,
              detail: '${recipient.channel} • ${recipient.purpose}',
              status: recipient.dispatchStatus,
            ),
          ),
        ],
      ],
    );
  }
}

class _DeliveryRow extends StatelessWidget {
  const _DeliveryRow({
    required this.title,
    required this.detail,
    required this.status,
  });

  final String title;
  final String detail;
  final String status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: adminCardBorderColor(theme)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: adminHeadingColor(theme),
                    fontSize: AppFontSizes.size10,
                    fontWeight: AppFontWeights.bold,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  detail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: adminMutedColor(theme),
                    fontSize: AppFontSizes.size8_5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          AdminStatusBadge(label: status, color: AppColor.adminInfo),
        ],
      ),
    );
  }
}

class _TemplatesTab extends StatelessWidget {
  const _TemplatesTab();

  @override
  Widget build(BuildContext context) {
    return AdminEmptyState(
      icon: AppIcons.clipboard,
      message: S.marketingTemplatesNote,
      hint: S.marketingHintTemplate,
    );
  }
}

class _ToolsTab extends StatelessWidget {
  const _ToolsTab();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tools = <(String, String, IconData)>[
      (S.coupons, S.marketingCouponsToolDescription, AppIcons.ticket01),
      (S.banners, S.marketingBannersToolDescription, AppIcons.image01),
      (S.loyalty, S.marketingLoyaltyToolDescription, AppIcons.gift),
      (S.emailDesign, S.marketingEmailToolDescription, AppIcons.email),
      (S.reviews, S.marketingReviewsToolDescription, AppIcons.star),
    ];
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        _SectionHeading(
          title: S.marketingTools,
          subtitle: S.marketingSocialChannelsNote,
          icon: AppIcons.tune,
        ),
        const SizedBox(height: AppSpacing.md),
        ...tools.map(
          (tool) => Container(
            margin: const EdgeInsets.only(bottom: AppSpacing.sm),
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: adminCardBorderColor(theme)),
            ),
            child: Row(
              children: [
                AppIcon(
                  tool.$3,
                  size: AppSizes.px20,
                  color: adminFlagForeground(theme, AppColor.adminAccent),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tool.$1,
                        style: TextStyle(
                          color: adminHeadingColor(theme),
                          fontSize: AppFontSizes.size10,
                          fontWeight: AppFontWeights.bold,
                        ),
                      ),
                      Text(
                        tool.$2,
                        style: TextStyle(
                          color: adminMutedColor(theme),
                          fontSize: AppFontSizes.size8_5,
                        ),
                      ),
                    ],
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

IconData _channelIcon(String channel) => switch (channel.toLowerCase()) {
  'email' => AppIcons.email,
  'push' => AppIcons.notification01,
  _ => AppIcons.globe,
};

String _channelLabel(String channel) => switch (channel.toLowerCase()) {
  'email' => S.marketingChannelEmail,
  'push' => S.marketingChannelPushShort,
  _ => channel,
};

String _purposeLabel(String purpose) => switch (purpose.toLowerCase()) {
  'promotions' => S.marketingPurposePromotions,
  'offers' => S.marketingPurposeOffers,
  'loyalty_marketing' => S.marketingPurposeLoyalty,
  _ => purpose,
};

Widget _statusBadge(ThemeData theme, MarketingCampaignStatus status) {
  final (label, color) = switch (status) {
    MarketingCampaignStatus.draft => (
      S.marketingStatusDraft,
      AppColor.greyColor,
    ),
    MarketingCampaignStatus.pendingReview => (
      S.marketingStatusPendingReview,
      AppColor.adminWarning,
    ),
    MarketingCampaignStatus.approved => (
      S.marketingStatusApproved,
      AppColor.adminInfo,
    ),
    MarketingCampaignStatus.scheduled => (
      S.marketingStatusScheduled,
      AppColor.statusIndigo,
    ),
    MarketingCampaignStatus.processing => (
      S.marketingStatusProcessing,
      AppColor.tintVioletInk,
    ),
    MarketingCampaignStatus.completed => (
      S.marketingStatusCompleted,
      AppColor.trendPositive,
    ),
    MarketingCampaignStatus.failed => (
      S.marketingStatusFailed,
      AppColor.trendNegative,
    ),
    MarketingCampaignStatus.cancelled => (
      S.marketingStatusCancelled,
      AppColor.quietNeutralInk,
    ),
    MarketingCampaignStatus.unknown => (
      S.marketingStatusUnknown,
      AppColor.greyColor,
    ),
  };
  return AdminStatusBadge(
    label: label,
    color: adminFlagForeground(theme, color),
  );
}
