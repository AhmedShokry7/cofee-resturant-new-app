import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/core/services/supabase_service.dart';
import 'package:admin_app/features/carts/data/models/admin_cart.dart';
import 'package:admin_app/features/marketing/domain/entities/marketing_entities.dart';
import 'package:admin_app/features/marketing/data/repositories/marketing_workspace_repository.dart';
import 'package:admin_app/features/marketing/presentation/manager/marketing_cubit.dart';
import 'package:admin_app/features/marketing/presentation/manager/marketing_state.dart';
import 'package:admin_app/features/marketing/presentation/widgets/marketing_campaign_builder.dart';
import 'package:admin_app/shared/widgets/admin_create_button.dart';
import 'package:admin_app/shared/widgets/admin_surface.dart';
import 'package:admin_app/shared/widgets/admin_state_view.dart';
import 'package:admin_app/shared/widgets/admin_status_badge.dart';
import 'package:admin_app/shared/widgets/app_icon.dart';

/// New, self-contained Marketing Workspace. It uses the existing campaign
/// repository and lifecycle RPCs, while replacing the former tabbed UI.
class MarketingWorkspacePage extends StatelessWidget {
  const MarketingWorkspacePage({
    super.key,
    this.canCreate = false,
    this.canReview = false,
    this.canSchedule = false,
    this.canSend = false,
    this.canReadConsent = false,
    this.canManageAudience = false,
    this.canManageIntegrations = false,
    this.canManageAutomation = false,
    this.canReadAnalytics = false,
    this.canReadAbandonedCarts = false,
    this.cubit,
  });

  final bool canCreate;
  final bool canReview;
  final bool canSchedule;
  final bool canSend;
  final bool canReadConsent;
  final bool canManageAudience;
  final bool canManageIntegrations;
  final bool canManageAutomation;
  final bool canReadAnalytics;
  final bool canReadAbandonedCarts;
  final MarketingCubit? cubit;

  @override
  Widget build(BuildContext context) => BlocProvider.value(
    value: cubit ?? MarketingCubit(),
    child: _WorkspaceBody(
      canCreate: canCreate,
      canReview: canReview,
      canSchedule: canSchedule,
      canSend: canSend,
      canReadConsent: canReadConsent,
      canManageAudience: canManageAudience,
      canManageIntegrations: canManageIntegrations,
      canManageAutomation: canManageAutomation,
      canReadAnalytics: canReadAnalytics,
      canReadAbandonedCarts: canReadAbandonedCarts,
    ),
  );
}

class _WorkspaceBody extends StatefulWidget {
  const _WorkspaceBody({
    required this.canCreate,
    required this.canReview,
    required this.canSchedule,
    required this.canSend,
    required this.canReadConsent,
    required this.canManageAudience,
    required this.canManageIntegrations,
    required this.canManageAutomation,
    required this.canReadAnalytics,
    required this.canReadAbandonedCarts,
  });

  final bool canCreate;
  final bool canReview;
  final bool canSchedule;
  final bool canSend;
  final bool canReadConsent;
  final bool canManageAudience;
  final bool canManageIntegrations;
  final bool canManageAutomation;
  final bool canReadAnalytics;
  final bool canReadAbandonedCarts;

  @override
  State<_WorkspaceBody> createState() => _WorkspaceBodyState();
}

class _WorkspaceBodyState extends State<_WorkspaceBody> {
  late final MarketingCubit _cubit;
  String _destination = 'overview';
  String _query = '';

  _MarketingNavEntry get _activeEntry => _marketingNav.firstWhere(
    (entry) => entry.id == _destination,
    orElse: () => _marketingNav.first,
  );

  @override
  void initState() {
    super.initState();
    _cubit = context.read<MarketingCubit>();
    if (_cubit.state.status == MarketingLoadStatus.initial) _cubit.load();
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<MarketingCubit, MarketingState>(
    builder: (context, state) {
      if (state.status == MarketingLoadStatus.loading) {
        return const AdminLoadingView();
      }
      if (state.status == MarketingLoadStatus.failure) {
        return AdminFailureView(
          message: state.error ?? 'Marketing data unavailable',
          onRetry: _cubit.refresh,
        );
      }
      final compact = MediaQuery.sizeOf(context).width < 980;
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!compact)
            _WorkspaceNav(
              selected: _destination,
              onSelect: (id) => setState(() => _destination = id),
            ),
          Expanded(
            child: Column(
              children: [
                _WorkspaceHeader(
                  entry: _activeEntry,
                  query: _query,
                  onQuery: (value) => setState(() => _query = value),
                  onRefresh: _cubit.refresh,
                  onCreate: widget.canCreate
                      ? () => showMarketingCampaignBuilder(context, _cubit)
                      : null,
                ),
                if (compact)
                  _CompactNav(
                    selected: _destination,
                    onSelect: (id) => setState(() => _destination = id),
                  ),
                Expanded(
                  child: switch (_destination) {
                    'overview' => _Overview(
                      state: state,
                      onCampaigns: () =>
                          setState(() => _destination = 'campaigns'),
                      onIntegrations: () =>
                          setState(() => _destination = 'integrations_settings'),
                      canReadAnalytics: widget.canReadAnalytics,
                      onCreate: widget.canCreate
                          ? () => showMarketingCampaignBuilder(context, _cubit)
                          : null,
                    ),
                    'campaigns' => _CampaignManager(
                      campaigns: state.campaigns
                          .where(
                            (c) => c.name.toLowerCase().contains(
                              _query.toLowerCase(),
                            ),
                          )
                          .toList(),
                      canCreate: widget.canCreate,
                      canReview: widget.canReview,
                      canSchedule: widget.canSchedule,
                      cubit: _cubit,
                      onCreate: () =>
                          showMarketingCampaignBuilder(context, _cubit),
                    ),
                    'approvals' => _CampaignManager(
                      campaigns: state.campaigns
                          .where(
                            (c) =>
                                c.status ==
                                MarketingCampaignStatus.pendingReview,
                          )
                          .toList(),
                      canCreate: false,
                      canReview: widget.canReview,
                      canSchedule: false,
                      cubit: _cubit,
                      onCreate: () {},
                    ),
                    'scheduled' || 'publishing_queue' => _CampaignManager(
                      campaigns: state.campaigns
                          .where(
                            (c) =>
                                c.status == MarketingCampaignStatus.scheduled ||
                                c.status == MarketingCampaignStatus.processing,
                          )
                          .toList(),
                      canCreate: false,
                      canReview: false,
                      canSchedule: widget.canSchedule,
                      cubit: _cubit,
                      onCreate: () {},
                    ),
                    'calendar' => _CampaignCalendar(campaigns: state.campaigns),
                    'content_calendar' => _ContentCalendarWorkspace(
                      campaigns: state.campaigns,
                      canCreate: widget.canCreate,
                      cubit: _cubit,
                      onOpenIntegration: () =>
                          setState(() => _destination = 'integrations'),
                    ),
                    'analytics_reports' ||
                    'analytics' ||
                    'conversion' ||
                    'attribution' ||
                    'acquisition' ||
                    'retention' ||
                    'ad_analytics' => _MarketingAnalytics(
                      campaigns: state.campaigns,
                      canRead: widget.canReadAnalytics,
                    ),
                    'audience_customers' ||
                    'audiences' ||
                    'segmentation' ||
                    'customer_insights' ||
                    'reactivation' ||
                    'loyalty_marketing' ||
                    'subscription_marketing' => _AudienceWorkspace(
                      canManage: widget.canManageAudience,
                    ),
                    'automation_recovery' => _AutomationRecoveryWorkspace(
                      canManage: widget.canManageAutomation,
                      canReadCarts: widget.canReadAbandonedCarts,
                    ),
                    'abandoned_carts' => _AbandonedCartWorkspace(
                      canRead: widget.canReadAbandonedCarts,
                    ),
                    'automations' ||
                    'journeys' ||
                    'workflow_builder' ||
                    'automation_templates' ||
                    'execution_history' => _AutomationWorkspace(
                      destination: _destination,
                      canManage: widget.canManageAutomation,
                    ),
                    'advertising' => _IntegrationWorkspace(
                      destination: 'paid_campaigns',
                      canManage: widget.canManageIntegrations,
                    ),
                    'integrations_settings' => _IntegrationsSettingsWorkspace(
                      canManage: widget.canManageIntegrations,
                      canReadConsent: widget.canReadConsent,
                      canCreate: widget.canCreate,
                      canReview: widget.canReview,
                      canSchedule: widget.canSchedule,
                    ),
                    'integrations' ||
                    'platforms' ||
                    'direct_channels' ||
                    'connected_accounts' ||
                    'integration_setup' ||
                    'tracking_integrations' ||
                    'integration_health' ||
                    'ad_accounts' ||
                    'paid_campaigns' ||
                    'ad_creatives' ||
                    'ad_budgets' => _IntegrationWorkspace(
                      destination: _destination,
                      canManage: widget.canManageIntegrations,
                    ),
                    'consent' => _ConsentWorkspace(
                      canRead: widget.canReadConsent,
                      cubit: _cubit,
                    ),
                    'content' ||
                    'social_composer' ||
                    'email_designer' ||
                    'push_composer' ||
                    'whatsapp_composer' ||
                    'media_library' ||
                    'brand_assets' ||
                    'content_templates' => _ContentWorkspace(
                      destination: _destination,
                      canCreate: widget.canCreate,
                      cubit: _cubit,
                      onOpenIntegration: () =>
                          setState(() => _destination = 'integrations'),
                    ),
                    'settings' ||
                    'permissions' ||
                    'audit_logs' ||
                    'ai_copilot' ||
                    'customer_acquisition' ||
                    'customer_retention' => _OperationsWorkspace(
                      destination: _destination,
                      canManage: widget.canCreate,
                      canReadConsent: widget.canReadConsent,
                      canCreate: widget.canCreate,
                      canReview: widget.canReview,
                      canSchedule: widget.canSchedule,
                    ),
                    _ => _CampaignManager(
                      campaigns: state.campaigns,
                      canCreate: widget.canCreate,
                      canReview: widget.canReview,
                      canSchedule: widget.canSchedule,
                      cubit: _cubit,
                      onCreate: () =>
                          showMarketingCampaignBuilder(context, _cubit),
                    ),
                  },
                ),
              ],
            ),
          ),
        ],
      );
    },
  );
}

class _MarketingNavEntry {
  const _MarketingNavEntry(
    this.id,
    this.groupEn,
    this.groupAr,
    this.en,
    this.ar,
    this.icon,
  );
  final String id;
  final String groupEn;
  final String groupAr;
  final String en;
  final String ar;
  final IconData icon;
}

const _marketingNav = <_MarketingNavEntry>[
  _MarketingNavEntry(
    'overview',
    'Marketing',
    'التسويق',
    'Marketing Command Center',
    'مركز القيادة التسويقية',
    AppIcons.chartLineData01,
  ),
  _MarketingNavEntry(
    'campaigns',
    'Marketing',
    'التسويق',
    'Marketing campaigns',
    'الحملات التسويقية',
    AppIcons.promotion,
  ),
  _MarketingNavEntry(
    'content_calendar',
    'Marketing',
    'التسويق',
    'Content Studio & Calendar',
    'استوديو المحتوى والتقويم',
    AppIcons.calendar01,
  ),
  _MarketingNavEntry(
    'audience_customers',
    'Marketing',
    'التسويق',
    'Audience & Customers',
    'الجمهور والعملاء',
    AppIcons.userGroup,
  ),
  _MarketingNavEntry(
    'automation_recovery',
    'Marketing',
    'التسويق',
    'Automation & Recovery',
    'الأتمتة والاسترجاع',
    AppIcons.layers01,
  ),
  _MarketingNavEntry(
    'advertising',
    'Marketing',
    'التسويق',
    'Paid Advertising',
    'الإعلانات المدفوعة',
    AppIcons.money01,
  ),
  _MarketingNavEntry(
    'analytics_reports',
    'Marketing',
    'التسويق',
    'Analytics & Reports',
    'التحليلات والتقارير',
    AppIcons.chartLineData01,
  ),
  _MarketingNavEntry(
    'integrations_settings',
    'Marketing',
    'التسويق',
    'Integrations & Settings',
    'التكاملات والإعدادات',
    AppIcons.link01,
  ),
];

class _WorkspaceNav extends StatelessWidget {
  const _WorkspaceNav({required this.selected, required this.onSelect});
  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: 204,
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: BorderDirectional(
          end: BorderSide(color: adminCardBorderColor(theme)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 18, 12, 15),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AppColor.adminAccent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const AppIcon(
                    AppIcons.promotion,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _ar ? 'نيو كوفي' : 'NEW COFFEE',
                        style: TextStyle(
                          color: adminHeadingColor(theme),
                          fontWeight: AppFontWeights.bold,
                          fontSize: 12,
                        ),
                      ),
                      Text(
                        _ar ? 'مساحة التسويق' : 'MARKETING WORKSPACE',
                        style: TextStyle(
                          color: adminMutedColor(theme),
                          fontSize: 8,
                          letterSpacing: .8,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsetsDirectional.fromSTEB(8, 2, 8, 8),
              children: [
                for (final entry in _marketingNav)
                  _NavItem(
                    data: entry,
                    selected: selected == entry.id,
                    onTap: () => onSelect(entry.id),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: adminTintedSurfaceColor(theme),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const AppIcon(AppIcons.informationCircle, size: 16),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      _ar
                          ? 'البيانات المعروضة مرتبطة بحملات قاعدة البيانات الحالية.'
                          : 'Metrics reflect campaign records from the connected database.',
                      style: TextStyle(
                        fontSize: 9,
                        color: adminMutedColor(theme),
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CompactNav extends StatelessWidget {
  const _CompactNav({required this.selected, required this.onSelect});
  final String selected;
  final ValueChanged<String> onSelect;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 20, 4),
    child: DropdownButtonFormField<String>(
      initialValue: selected,
      isExpanded: true,
      decoration: InputDecoration(
        isDense: true,
        labelText: _ar ? 'قسم مساحة التسويق' : 'Marketing workspace section',
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(9)),
      ),
      items: [
        for (final entry in _marketingNav)
          DropdownMenuItem(
            value: entry.id,
            child: Text(
              '${_ar ? entry.groupAr : entry.groupEn}  ·  ${_ar ? entry.ar : entry.en}',
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: (value) {
        if (value != null) onSelect(value);
      },
    ),
  );
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.data,
    required this.selected,
    required this.onTap,
  });
  final _MarketingNavEntry data;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final foreground = selected ? AppColor.adminAccent : adminMutedColor(theme);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(10, 2, 10, 2),
      child: Material(
        color: selected
            ? adminFlagBackground(
                theme,
                AppColor.adminAccent,
                AppColor.adminAccentSurface,
              )
            : Colors.transparent,
        borderRadius: BorderRadius.circular(9),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(9),
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: 10,
              vertical: 10,
            ),
            child: Row(
              children: [
                AppIcon(data.icon, size: 17, color: foreground),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _ar ? data.ar : data.en,
                    style: TextStyle(
                      color: selected ? foreground : adminHeadingColor(theme),
                      fontSize: 11,
                      fontWeight: selected
                          ? AppFontWeights.bold
                          : AppFontWeights.medium,
                    ),
                  ),
                ),
                if (selected)
                  Container(
                    width: 5,
                    height: 5,
                    decoration: const BoxDecoration(
                      color: AppColor.adminAccent,
                      shape: BoxShape.circle,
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

class _WorkspaceHeader extends StatelessWidget {
  const _WorkspaceHeader({
    required this.entry,
    required this.query,
    required this.onQuery,
    required this.onRefresh,
    required this.onCreate,
  });
  final _MarketingNavEntry entry;
  final String query;
  final ValueChanged<String> onQuery;
  final VoidCallback onRefresh;
  final VoidCallback? onCreate;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final compact = MediaQuery.sizeOf(context).width < 600;
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(24, 16, 24, 15),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(bottom: BorderSide(color: adminCardBorderColor(theme))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (compact)
            Row(
              children: [
                Text(
                  _ar ? 'التسويق' : 'Marketing',
                  style: TextStyle(color: adminMutedColor(theme), fontSize: 10),
                ),
                const Spacer(),
                IconButton(
                  tooltip: _ar ? 'تحديث' : 'Refresh',
                  onPressed: onRefresh,
                  icon: const AppIcon(AppIcons.refresh, size: 17),
                ),
                if (onCreate != null)
                  IconButton(
                    tooltip: S.marketingNewCampaign,
                    onPressed: onCreate,
                    icon: const AppIcon(AppIcons.add01, size: 18),
                  ),
              ],
            )
          else
            Row(
              children: [
                Text(
                  _ar ? 'التسويق' : 'Marketing',
                  style: TextStyle(color: adminMutedColor(theme), fontSize: 10),
                ),
                const AppIcon(AppIcons.arrowRight01, size: 13),
                Text(
                  _ar ? entry.groupAr : entry.groupEn,
                  style: TextStyle(
                    color: adminHeadingColor(theme),
                    fontSize: 10,
                    fontWeight: AppFontWeights.semiBold,
                  ),
                ),
                const Spacer(),
                IconButton(
                  tooltip: _ar ? 'تحديث' : 'Refresh',
                  onPressed: onRefresh,
                  icon: const AppIcon(AppIcons.refresh, size: 17),
                ),
                if (onCreate != null)
                  AdminCreateButton(
                    label: S.marketingNewCampaign,
                    onPressed: onCreate!,
                  ),
              ],
            ),
          const SizedBox(height: 7),
          Row(
            children: [
              Expanded(
                child: Text(
                  _ar ? entry.ar : entry.en,
                  style: TextStyle(
                    color: adminHeadingColor(theme),
                    fontSize: 22,
                    fontWeight: AppFontWeights.bold,
                  ),
                ),
              ),
              if (entry.id == 'campaigns')
                SizedBox(
                  width: 260,
                  child: TextField(
                    onChanged: onQuery,
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: _ar ? 'ابحث عن حملة' : 'Search campaigns',
                      prefixIcon: const Icon(Icons.search, size: 18),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(9),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            _headerDescription(entry.id),
            style: TextStyle(color: adminMutedColor(theme), fontSize: 10),
          ),
        ],
      ),
    );
  }
}

class _Overview extends StatefulWidget {
  const _Overview({
    required this.state,
    required this.onCampaigns,
    required this.onIntegrations,
    required this.canReadAnalytics,
    required this.onCreate,
  });
  final MarketingState state;
  final VoidCallback onCampaigns;
  final VoidCallback onIntegrations;
  final bool canReadAnalytics;
  final VoidCallback? onCreate;

  @override
  State<_Overview> createState() => _OverviewState();
}

class _OverviewState extends State<_Overview> {
  late Future<Map<String, dynamic>> _eventMetrics;

  @override
  void initState() {
    super.initState();
    _loadMetrics();
  }

  void _loadMetrics() {
    _eventMetrics = widget.canReadAnalytics
        ? MarketingWorkspaceRepository().loadEventMetrics()
        : Future<Map<String, dynamic>>.value(const {});
  }

  @override
  void didUpdateWidget(covariant _Overview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.canReadAnalytics != widget.canReadAnalytics) {
      _loadMetrics();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = widget.state;
    final overview = state.overview;
    final pending = state.campaigns
        .where((c) => c.status == MarketingCampaignStatus.pendingReview)
        .length;
    final scheduled =
        state.campaigns
            .where((campaign) => campaign.scheduledFor != null)
            .toList()
          ..sort((a, b) => a.scheduledFor!.compareTo(b.scheduledFor!));
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final compact = width < 780;
        final columns = width >= 1400
            ? 6
            : width >= 920
            ? 3
            : 2;
        final gap = 1.0;
        final metricWidth = (width - (columns - 1) * gap) / columns;
        return ListView(
          padding: EdgeInsets.all(compact ? 14 : 22),
          children: [
            Container(
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                border: Border.all(color: adminCardBorderColor(theme)),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Wrap(
                spacing: 1,
                runSpacing: 1,
                children: [
                  SizedBox(
                    width: metricWidth,
                    child: _OverviewKpi(
                      label: _ar ? 'إيراد منسوب' : 'Attributed revenue',
                      value: _ar ? 'غير متاح' : 'Unavailable',
                      note: _ar
                          ? 'تتبع الشراء المنسوب غير جاهز'
                          : 'Purchase attribution is not ready',
                      icon: AppIcons.money01,
                      unavailable: true,
                    ),
                  ),
                  SizedBox(
                    width: metricWidth,
                    child: _OverviewKpi(
                      label: _ar ? 'معدل التحويل' : 'Conversion rate',
                      value: '—',
                      note: _ar
                          ? 'تحتاج مسارًا مكتملًا'
                          : 'Requires a complete funnel',
                      icon: AppIcons.chartLineData01,
                      unavailable: true,
                    ),
                  ),
                  SizedBox(
                    width: metricWidth,
                    child: _OverviewKpi(
                      label: _ar ? 'حملات نشطة' : 'Active campaigns',
                      value: '${overview.activeCampaigns}',
                      note: _ar ? 'من سجل الحملات' : 'From campaign records',
                      icon: AppIcons.playCircle,
                    ),
                  ),
                  SizedBox(
                    width: metricWidth,
                    child: _OverviewKpi(
                      label: _ar ? 'حجم الجمهور' : 'Audience size',
                      value: '—',
                      note: _ar
                          ? 'لا يوجد عدد موحد موثوق'
                          : 'No verified combined count',
                      icon: AppIcons.userGroup,
                      unavailable: true,
                    ),
                  ),
                  SizedBox(
                    width: metricWidth,
                    child: _OverviewKpi(
                      label: _ar ? 'سلات مستعادة' : 'Recovered carts',
                      value: '—',
                      note: _ar
                          ? 'محرك الاسترجاع غير مفعل'
                          : 'Recovery execution is not active',
                      icon: AppIcons.shoppingCart01,
                      unavailable: true,
                    ),
                  ),
                  SizedBox(
                    width: metricWidth,
                    child: _OverviewKpi(
                      label: _ar ? 'عائد الإنفاق' : 'Marketing return',
                      value: '—',
                      note: _ar
                          ? 'لا توجد مزامنة إنفاق'
                          : 'No verified spend sync',
                      icon: AppIcons.chartLineData01,
                      unavailable: true,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, rowConstraints) {
                final wide = rowConstraints.maxWidth >= 900;
                final journey = _Panel(
                  title: _ar ? 'مسار التحويل' : 'Customer conversion path',
                  trailing: IconButton(
                    tooltip: _ar ? 'تحديث التحليلات' : 'Refresh analytics',
                    onPressed: widget.canReadAnalytics
                        ? () => setState(_loadMetrics)
                        : null,
                    icon: const AppIcon(AppIcons.refresh, size: 16),
                  ),
                  child: _EventJourney(
                    future: _eventMetrics,
                    canRead: widget.canReadAnalytics,
                  ),
                );
                final channelPerformance = _Panel(
                  title: _ar ? 'أداء القنوات' : 'Channel performance',
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _ar
                              ? 'لا توجد قنوات مرتبطة ببيانات أداء حتى الآن.'
                              : 'No channels are connected to performance data yet.',
                          style: TextStyle(
                            color: adminHeadingColor(theme),
                            fontSize: 11,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _ar
                              ? 'اربط مصدرًا لعرض الإرسال والتحويل والإيراد المنسوب.'
                              : 'Connect a source to report delivery, conversion, and attributed revenue.',
                          style: TextStyle(
                            color: adminMutedColor(theme),
                            fontSize: 10,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextButton.icon(
                          onPressed: widget.onIntegrations,
                          icon: const AppIcon(AppIcons.link01, size: 15),
                          label: Text(_ar ? 'إعداد القنوات' : 'Set up channels'),
                        ),
                      ],
                    ),
                  ),
                );
                final actions = _Panel(
                  title: _ar ? 'ما يحتاج انتباهك' : 'Needs your attention',
                  child: Column(
                    children: [
                      _OverviewAction(
                        icon: AppIcons.time01,
                        title: _ar ? 'مراجعات معلقة' : 'Reviews pending',
                        value: '$pending',
                        onTap: widget.onCampaigns,
                      ),
                      _OverviewAction(
                        icon: AppIcons.calendar01,
                        title: _ar ? 'منشورات قادمة' : 'Upcoming campaigns',
                        value: '${scheduled.length}',
                        onTap: widget.onCampaigns,
                      ),
                      _OverviewAction(
                        icon: AppIcons.sent,
                        title: _ar
                            ? 'رسائل مسجلة كمرسلة'
                            : 'Messages marked sent',
                        value: '${overview.totalSent}',
                        onTap: widget.onCampaigns,
                      ),
                      _OverviewAction(
                        icon: AppIcons.promotion,
                        title: _ar ? 'إجمالي الحملات' : 'Campaign records',
                        value: '${overview.totalCampaigns}',
                        onTap: widget.onCampaigns,
                      ),
                      _OverviewAction(
                        icon: AppIcons.link01,
                        title: _ar ? 'تكاملات غير موثقة' : 'Provider setup',
                        value: _ar ? 'يلزم الإعداد' : 'Setup required',
                        muted: true,
                        onTap: null,
                      ),
                    ],
                  ),
                );
                return wide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 2, child: journey),
                          const SizedBox(width: 12),
                          Expanded(child: channelPerformance),
                        ],
                      )
                    : Column(
                        children: [
                          journey,
                          const SizedBox(height: 12),
                          channelPerformance,
                          const SizedBox(height: 12),
                          actions,
                        ],
                      );
              },
            ),
            const SizedBox(height: 16),
            _Panel(
              title: _ar ? 'الحملات الأخيرة' : 'Recent campaigns',
              trailing: TextButton(
                onPressed: widget.onCampaigns,
                child: Text(_ar ? 'عرض الكل' : 'View all'),
              ),
              child: state.campaigns.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Center(
                        child: Text(
                          _ar
                              ? 'لا توجد حملات حتى الآن. ابدأ بإنشاء مسودة.'
                              : 'No campaigns yet. Start by creating a draft.',
                          style: TextStyle(color: adminMutedColor(theme)),
                        ),
                      ),
                    )
                  : Column(
                      children: state.campaigns
                          .take(5)
                          .map((campaign) => _CampaignRow(campaign: campaign))
                          .toList(),
                    ),
            ),
            if (widget.onCreate != null) ...[
              const SizedBox(height: 16),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: AdminCreateButton(
                  label: S.marketingNewCampaign,
                  onPressed: widget.onCreate!,
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _OverviewKpi extends StatelessWidget {
  const _OverviewKpi({
    required this.label,
    required this.value,
    required this.note,
    required this.icon,
    this.unavailable = false,
  });

  final String label;
  final String value;
  final String note;
  final IconData icon;
  final bool unavailable;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      constraints: const BoxConstraints(minHeight: 88),
      padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 12, 9),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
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
                  style: TextStyle(color: adminMutedColor(theme), fontSize: 10),
                ),
              ),
              AppIcon(
                icon,
                size: 15,
                color: unavailable
                    ? adminMutedColor(theme)
                    : AppColor.adminAccent,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: unavailable
                  ? adminMutedColor(theme)
                  : adminHeadingColor(theme),
              fontSize: unavailable ? 15 : 21,
              fontWeight: AppFontWeights.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            note,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: adminMutedColor(theme), fontSize: 9),
          ),
        ],
      ),
    );
  }
}

class _EventJourney extends StatelessWidget {
  const _EventJourney({required this.future, required this.canRead});
  final Future<Map<String, dynamic>> future;
  final bool canRead;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (!canRead) {
      return _InlineNotice(
        text: _ar
            ? 'تحتاج صلاحية قراءة تحليلات التسويق لعرض هذا المسار.'
            : 'Marketing analytics permission is required to view this path.',
      );
    }
    return FutureBuilder<Map<String, dynamic>>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.all(22),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return _InlineNotice(
            text: _ar
                ? 'تعذر تحميل أحداث العملاء. تحقق من ترحيل التسويق والصلاحية.'
                : 'Customer events are unavailable. Check the migration and permission.',
          );
        }
        final raw = snapshot.data?['events'];
        final events = raw is Map ? raw : const <String, dynamic>{};
        final steps = <(String, String)>[
          ('product_viewed', _ar ? 'عرضوا منتجًا' : 'Viewed a product'),
          ('product_added_to_cart', _ar ? 'أضافوا للسلة' : 'Added to cart'),
          ('checkout_started', _ar ? 'بدأوا الدفع' : 'Started checkout'),
          ('purchase_completed', _ar ? 'أكملوا الشراء' : 'Completed purchase'),
        ];
        final counts = [
          for (final step in steps) _safeMetricInt(events[step.$1]),
        ];
        final maximum = counts.fold<int>(0, (a, b) => a > b ? a : b);
        if (maximum == 0) {
          return _InlineNotice(
            text: _ar
                ? 'لم تصل أحداث لهذا المسار بعد. ستظهر النتائج بعد وصول تتبع التطبيق.'
                : 'No events have reached this path yet. Results will appear when app tracking is connected.',
          );
        }
        return Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 16, 14),
          child: Column(
            children: [
              for (var index = 0; index < steps.length; index++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 145,
                        child: Text(
                          steps[index].$2,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: adminMutedColor(theme),
                            fontSize: 10,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: LinearProgressIndicator(
                            value: counts[index] / maximum,
                            minHeight: 7,
                            backgroundColor: adminTintedSurfaceColor(theme),
                            color: AppColor.adminAccent,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      SizedBox(
                        width: 44,
                        child: Text(
                          '${counts[index]}',
                          textAlign: TextAlign.end,
                          style: TextStyle(
                            color: adminHeadingColor(theme),
                            fontSize: 11,
                            fontWeight: AppFontWeights.semiBold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 7),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  _ar
                      ? 'أعداد أحداث فعلية؛ قد يتجاوز الحدث عدد العملاء الفريدين.'
                      : 'Actual event counts; one customer can generate multiple events.',
                  style: TextStyle(color: adminMutedColor(theme), fontSize: 9),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

int _safeMetricInt(Object? value) =>
    value is num ? value.toInt().clamp(0, 1 << 30).toInt() : 0;

class _OverviewAction extends StatelessWidget {
  const _OverviewAction({
    required this.icon,
    required this.title,
    required this.value,
    this.muted = false,
    this.onTap,
  });
  final IconData icon;
  final String title;
  final String value;
  final bool muted;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 14, 12),
        child: Row(
          children: [
            AppIcon(
              icon,
              size: 16,
              color: muted ? adminMutedColor(theme) : AppColor.adminAccent,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                style: TextStyle(color: adminHeadingColor(theme), fontSize: 10),
              ),
            ),
            Text(
              value,
              style: TextStyle(
                color: muted
                    ? adminMutedColor(theme)
                    : adminHeadingColor(theme),
                fontSize: 10,
                fontWeight: AppFontWeights.semiBold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value, required this.icon});
  final String label;
  final int value;
  final IconData icon;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: 176,
      height: 96,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border.all(color: adminCardBorderColor(theme)),
        borderRadius: BorderRadius.circular(10),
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
                  style: TextStyle(
                    color: adminMutedColor(theme),
                    fontSize: 9,
                    height: 1.3,
                  ),
                ),
              ),
              AppIcon(icon, size: 16, color: AppColor.adminAccent),
            ],
          ),
          const Spacer(),
          Text(
            '$value',
            style: TextStyle(
              color: adminHeadingColor(theme),
                  fontSize: 16,
              fontWeight: AppFontWeights.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class _CampaignManager extends StatefulWidget {
  const _CampaignManager({
    required this.campaigns,
    required this.canCreate,
    required this.canReview,
    required this.canSchedule,
    required this.cubit,
    required this.onCreate,
  });
  final List<MarketingCampaign> campaigns;
  final bool canCreate;
  final bool canReview;
  final bool canSchedule;
  final MarketingCubit cubit;
  final VoidCallback onCreate;

  @override
  State<_CampaignManager> createState() => _CampaignManagerState();
}

class _CampaignManagerState extends State<_CampaignManager> {
  String _status = 'all';
  String _channel = 'all';

  List<MarketingCampaign> get _filtered => widget.campaigns
      .where((campaign) {
        final statusMatches =
            _status == 'all' || campaignStatusName(campaign.status) == _status;
        final channelMatches =
            _channel == 'all' || campaign.channel == _channel;
        return statusMatches && channelMatches;
      })
      .toList(growable: false);

  List<String> get _channels =>
      widget.campaigns
          .map((campaign) => campaign.channel)
          .where((channel) => channel.trim().isNotEmpty)
          .toSet()
          .toList()
        ..sort();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (widget.canCreate)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AdminCreateButton(
              label: S.marketingNewCampaign,
              onPressed: widget.onCreate,
            ),
          ),
        const SizedBox(height: 12),
        _Panel(
          title: _ar ? 'تصفية الحملات' : 'Filter campaigns',
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final filter in <(String, String, String)>[
                        ('all', 'الكل', 'All'),
                        ('draft', 'مسودات', 'Drafts'),
                        ('pending_review', 'بانتظار المراجعة', 'In review'),
                        ('approved', 'معتمدة', 'Approved'),
                        ('scheduled', 'مجدولة', 'Scheduled'),
                        ('processing', 'نشطة', 'Active'),
                        ('completed', 'مكتملة', 'Completed'),
                        ('failed', 'فشلت', 'Failed'),
                      ]) ...[
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 6),
                          child: ChoiceChip(
                            label: Text(_ar ? filter.$2 : filter.$3),
                            selected: _status == filter.$1,
                            onSelected: (_) =>
                                setState(() => _status = filter.$1),
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    SizedBox(
                      width: 220,
                      child: DropdownButtonFormField<String>(
                        initialValue: _channel,
                        isExpanded: true,
                        decoration: InputDecoration(
                          isDense: true,
                          labelText: _ar ? 'القناة' : 'Channel',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        items: [
                          DropdownMenuItem(
                            value: 'all',
                            child: Text(_ar ? 'كل القنوات' : 'All channels'),
                          ),
                          for (final channel in _channels)
                            DropdownMenuItem(
                              value: channel,
                              child: Text(channel.toUpperCase()),
                            ),
                        ],
                        onChanged: (value) =>
                            setState(() => _channel = value ?? 'all'),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      _ar
                          ? '${_filtered.length} حملة'
                          : '${_filtered.length} campaigns',
                      style: TextStyle(
                        color: adminMutedColor(theme),
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        _Panel(
          title: _ar ? 'الحملات' : 'Campaigns',
          child: _filtered.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: Text(
                      widget.campaigns.isEmpty
                          ? (_ar
                                ? 'لا توجد حملات بعد. أنشئ مسودة للبدء.'
                                : 'No campaigns yet. Create a draft to begin.')
                          : (_ar
                                ? 'لا توجد حملات تطابق هذه التصفية.'
                                : 'No campaigns match these filters.'),
                      style: TextStyle(color: adminMutedColor(theme)),
                    ),
                  ),
                )
              : Column(
                  children: [
                    for (final campaign in _filtered)
                      _CampaignRow(
                        campaign: campaign,
                        showActions: true,
                        canReview: widget.canReview,
                        canSchedule: widget.canSchedule,
                        cubit: widget.cubit,
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

String campaignStatusName(MarketingCampaignStatus status) => switch (status) {
  MarketingCampaignStatus.draft => 'draft',
  MarketingCampaignStatus.pendingReview => 'pending_review',
  MarketingCampaignStatus.approved => 'approved',
  MarketingCampaignStatus.scheduled => 'scheduled',
  MarketingCampaignStatus.processing => 'processing',
  MarketingCampaignStatus.completed => 'completed',
  MarketingCampaignStatus.failed => 'failed',
  MarketingCampaignStatus.cancelled => 'cancelled',
  MarketingCampaignStatus.unknown => 'unknown',
};

class _Panel extends StatelessWidget {
  const _Panel({required this.title, required this.child, this.trailing});
  final String title;
  final Widget child;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border.all(color: adminCardBorderColor(theme)),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 10, 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      color: adminHeadingColor(theme),
                      fontSize: 12,
                      fontWeight: AppFontWeights.bold,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
          Divider(height: 1, color: adminCardBorderColor(theme)),
          child,
        ],
      ),
    );
  }
}

class _CampaignRow extends StatelessWidget {
  const _CampaignRow({
    required this.campaign,
    this.showActions = false,
    this.canReview = false,
    this.canSchedule = false,
    this.cubit,
  });
  final MarketingCampaign campaign;
  final bool showActions;
  final bool canReview;
  final bool canSchedule;
  final MarketingCubit? cubit;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = switch (campaign.status) {
      MarketingCampaignStatus.draft => S.marketingStatusDraft,
      MarketingCampaignStatus.pendingReview => S.marketingStatusPendingReview,
      MarketingCampaignStatus.approved => S.marketingStatusApproved,
      MarketingCampaignStatus.scheduled => S.marketingStatusScheduled,
      MarketingCampaignStatus.processing => S.marketingStatusProcessing,
      MarketingCampaignStatus.completed => S.marketingStatusCompleted,
      MarketingCampaignStatus.failed => S.marketingStatusFailed,
      MarketingCampaignStatus.cancelled => S.marketingStatusCancelled,
      MarketingCampaignStatus.unknown => S.marketingStatusUnknown,
    };
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 13, 12, 13),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: adminCardBorderColor(theme))),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: adminFlagBackground(
                theme,
                AppColor.adminAccent,
                AppColor.adminAccentSurface,
              ),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const AppIcon(
              AppIcons.promotion,
              size: 16,
              color: AppColor.adminAccent,
            ),
          ),
          const SizedBox(width: 12),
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
                    fontSize: 11,
                    fontWeight: AppFontWeights.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${campaign.channel.toUpperCase()}  ·  ${campaign.sentTotal}/${campaign.recipientTotal} ${_ar ? 'تم إرسالها' : 'sent'}',
                  style: TextStyle(color: adminMutedColor(theme), fontSize: 9),
                ),
              ],
            ),
          ),
          AdminStatusBadge(label: status, color: _statusColor(campaign.status)),
          if (showActions &&
              canReview &&
              campaign.status == MarketingCampaignStatus.pendingReview)
            PopupMenuButton<String>(
              tooltip: _ar ? 'إجراءات المراجعة' : 'Review actions',
              onSelected: (value) {
                if (value == 'approve') cubit?.approve(campaign.id);
                if (value == 'draft') cubit?.returnToDraft(campaign.id);
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'approve',
                  child: Text(_ar ? 'اعتماد' : 'Approve'),
                ),
                PopupMenuItem(
                  value: 'draft',
                  child: Text(_ar ? 'إرجاع للمسودة' : 'Return to draft'),
                ),
              ],
              child: const Padding(
                padding: EdgeInsets.all(8),
                child: AppIcon(AppIcons.moreHorizontal, size: 18),
              ),
            ),
          if (showActions &&
              canSchedule &&
              campaign.status == MarketingCampaignStatus.approved)
            IconButton(
              tooltip: _ar ? 'جدولة' : 'Schedule',
              onPressed: () => _chooseSchedule(context, cubit!, campaign),
              icon: const AppIcon(AppIcons.calendar01, size: 17),
            ),
        ],
      ),
    );
  }
}

Color _statusColor(MarketingCampaignStatus status) => switch (status) {
  MarketingCampaignStatus.completed ||
  MarketingCampaignStatus.approved => AppColor.trendPositive,
  MarketingCampaignStatus.failed => AppColor.trendNegative,
  MarketingCampaignStatus.pendingReview ||
  MarketingCampaignStatus.scheduled => AppColor.adminWarning,
  _ => AppColor.greyColor,
};

bool get _ar => AppLocale.instance.isArabic;

String _headerDescription(String id) => switch (id) {
  'overview' =>
    _ar
        ? 'الأداء والنشاط التسويقي من السجلات الفعلية.'
        : 'Marketing performance and activity from verified records.',
  'campaigns' =>
    _ar
        ? 'إدارة المسودات والموافقات والجدولة.'
        : 'Manage campaign drafts, reviews and schedules.',
  'approvals' =>
    _ar
        ? 'الحملات التي تنتظر قرار المراجع.'
        : 'Campaigns waiting for reviewer action.',
  'calendar' =>
    _ar
        ? 'مواعيد النشر المستخرجة من الحملات المجدولة.'
        : 'Publication dates derived from scheduled campaigns.',
  'abandoned_carts' =>
    _ar
        ? 'سلال مؤهلة حسب نشاط آخر 24 ساعة وقواعد الفرع.'
        : 'Eligible carts based on 24-hour inactivity and branch scope.',
  'audiences' || 'segmentation' =>
    _ar
        ? 'أنشئ شرائح ديناميكية بقواعد محفوظة على الخادم.'
        : 'Build dynamic segments with server-stored conditions.',
  'integrations' || 'integration_setup' || 'platforms' || 'direct_channels' =>
    _ar
        ? 'إعدادات المزودين محفوظة دون كشف بيانات الاعتماد.'
        : 'Provider setup metadata without exposing credentials.',
  'automations' ||
  'workflow_builder' ||
  'journeys' => _ar ? 'مسودات سير العمل وقوالبها؛ التفعيل يحتاج محرك تنفيذ.' : 'Workflow drafts and templates; activation requires the execution worker.',
  'analytics' || 'conversion' || 'attribution' =>
    _ar
        ? 'أحداث التطبيق والتحويلات المسجلة فعليًا.'
        : 'First-party events and verified conversions recorded so far.',
  _ =>
    _ar
        ? 'مساحة تشغيل التسويق وإعداداته.'
        : 'Marketing operations and configuration workspace.',
};

class _CampaignCalendar extends StatelessWidget {
  const _CampaignCalendar({required this.campaigns});
  final List<MarketingCampaign> campaigns;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final items = campaigns.where((c) => c.scheduledFor != null).toList()
      ..sort((a, b) => a.scheduledFor!.compareTo(b.scheduledFor!));
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        _Panel(
          title: _ar ? 'جدول النشر' : 'Publishing calendar',
          child: items.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(28),
                  child: Center(
                    child: Text(
                      _ar
                          ? 'لا توجد حملات بموعد نشر محفوظ.'
                          : 'No campaign has a saved publication time.',
                      style: TextStyle(color: adminMutedColor(theme)),
                    ),
                  ),
                )
              : Column(
                  children: [
                    for (final item in items) _CalendarItem(campaign: item),
                  ],
                ),
        ),
        const SizedBox(height: 12),
        Text(
          _ar
              ? 'تعرض هذه القائمة مواعيد الحملات المخزنة في قاعدة البيانات. أحداث التواصل الاجتماعي غير متاحة حتى ربط المزود.'
              : 'This agenda reads scheduled campaign timestamps from the database. Social publication events remain unavailable until a provider is connected.',
          style: TextStyle(color: adminMutedColor(theme), fontSize: 10),
        ),
      ],
    );
  }
}

class _CalendarItem extends StatelessWidget {
  const _CalendarItem({required this.campaign});
  final MarketingCampaign campaign;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dt = campaign.scheduledFor!.toLocal();
    final stamp =
        '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}  ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 12),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: AppColor.adminAccentSurface,
              borderRadius: BorderRadius.circular(9),
            ),
            child: const AppIcon(
              AppIcons.calendar01,
              color: AppColor.adminAccent,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  campaign.name,
                  style: TextStyle(
                    color: adminHeadingColor(theme),
                    fontWeight: AppFontWeights.bold,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  stamp,
                  style: TextStyle(color: adminMutedColor(theme), fontSize: 9),
                ),
              ],
            ),
          ),
          AdminStatusBadge(
            label: S.marketingStatusScheduled,
            color: AppColor.adminWarning,
          ),
        ],
      ),
    );
  }
}

class _MarketingAnalytics extends StatefulWidget {
  const _MarketingAnalytics({required this.campaigns, required this.canRead});
  final List<MarketingCampaign> campaigns;
  final bool canRead;
  @override
  State<_MarketingAnalytics> createState() => _MarketingAnalyticsState();
}

class _MarketingAnalyticsState extends State<_MarketingAnalytics> {
  Future<Map<String, dynamic>>? _metrics;
  @override
  void initState() {
    super.initState();
    if (widget.canRead) {
      _metrics = MarketingWorkspaceRepository().loadEventMetrics();
    }
  }

  @override
  void didUpdateWidget(covariant _MarketingAnalytics oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.canRead && !oldWidget.canRead) {
      _metrics = MarketingWorkspaceRepository().loadEventMetrics();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (!widget.canRead) {
      return Center(
        child: Text(
          'marketing.analytics.read',
          style: TextStyle(color: theme.colorScheme.error),
        ),
      );
    }
    final sent = widget.campaigns.fold<int>(0, (n, c) => n + c.sentTotal);
    final recipients = widget.campaigns.fold<int>(
      0,
      (n, c) => n + c.recipientTotal,
    );
    final deliveryRate = recipients == 0 ? null : sent / recipients;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _Metric(
              label: _ar ? 'الحملات المسجلة' : 'Recorded campaigns',
              value: widget.campaigns.length,
              icon: AppIcons.promotion,
            ),
            _Metric(
              label: _ar ? 'رسائل مسجلة كمرسلة' : 'Messages marked sent',
              value: sent,
              icon: AppIcons.sent,
            ),
            _Metric(
              label: _ar ? 'مستلمون ضمن اللقطات' : 'Snapshot recipients',
              value: recipients,
              icon: AppIcons.userGroup,
            ),
          ],
        ),
        const SizedBox(height: 16),
        _Panel(
          title: _ar ? 'أحداث الطرف الأول' : 'First-party events',
          child: FutureBuilder<Map<String, dynamic>>(
            future: _metrics,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Padding(
                  padding: EdgeInsets.all(22),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (snapshot.hasError) {
                return _InlineNotice(
                  text: _ar
                      ? 'تعذر تحميل تحليلات الأحداث. تأكد من تطبيق ترحيل Marketing Cloud ومنح marketing.analytics.read.'
                      : 'Event analytics are unavailable. Apply the Marketing Cloud migration and grant marketing.analytics.read.',
                );
              }
              final events = Map<String, dynamic>.from(
                snapshot.data?['events'] as Map? ?? const {},
              );
              return Column(
                children: [
                  if (events.isEmpty)
                    _InlineNotice(
                      text: _ar
                          ? 'لم تُسجل أحداث تسويق بعد. لن تظهر إيرادات منسوبة قبل استقبال أحداث شراء موثقة.'
                          : 'No marketing events have been recorded. Attributed revenue remains unavailable until verified purchase events arrive.',
                    ),
                  for (final entry in events.entries)
                    _DataLine(
                      label: _eventLabel(entry.key),
                      value: '${entry.value}',
                    ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 14),
        _Panel(
          title: _ar ? 'كفاءة التسليم' : 'Delivery efficiency',
          child: Column(
            children: [
              _DataLine(
                label: _ar ? 'معدل التسليم المسجل' : 'Recorded delivery rate',
                value: deliveryRate == null
                    ? '—'
                    : '${(deliveryRate * 100).toStringAsFixed(1)}%',
              ),
              _DataLine(
                label: _ar ? 'إيرادات الإعلانات وROAS' : 'Ad spend and ROAS',
                value: _ar
                    ? 'غير متاح: لا توجد مزامنة إعلانية موثقة'
                    : 'Unavailable: no verified advertising sync',
              ),
              _DataLine(
                label: _ar
                    ? 'تكلفة اكتساب العميل'
                    : 'Customer acquisition cost',
                value: _ar ? 'غير متاح: لا توجد بيانات إنفاق وإسناد' : 'Unavailable: spend and attribution data are not connected',
              ),
            ],
          ),
        ),
      ],
    );
  }
}

String _eventLabel(String type) => switch (type) {
  'app_opened' => _ar ? 'فتح التطبيق' : 'App opens',
  'category_viewed' => _ar ? 'عرض قسم' : 'Category views',
  'cart_updated' => _ar ? 'تحديث السلة' : 'Cart updates',
  'registration_completed' => _ar ? 'تسجيل مكتمل' : 'Registrations',
  'product_viewed' => _ar ? 'عرض منتج' : 'Product views',
  'product_added_to_cart' => _ar ? 'إضافة للسلة' : 'Cart additions',
  'product_removed_from_cart' => _ar ? 'إزالة من السلة' : 'Cart removals',
  'checkout_started' => _ar ? 'بدء الدفع' : 'Checkouts started',
  'cart_abandoned' => _ar ? 'سلال مهجورة' : 'Abandoned carts',
  'purchase_completed' => _ar ? 'مشتريات مؤكدة' : 'Verified purchases',
  'coupon_redeemed' => _ar ? 'استرداد قسائم' : 'Coupon redemptions',
  'subscription_activated' =>
    _ar ? 'اشتراكات مفعلة' : 'Subscriptions activated',
  'campaign_opened' => _ar ? 'فتح حملة' : 'Campaign opens',
  'campaign_clicked' => _ar ? 'نقرات حملة' : 'Campaign clicks',
  'notification_opened' => _ar ? 'فتح إشعار' : 'Notification opens',
  _ => type,
};

class _DataLine extends StatelessWidget {
  const _DataLine({required this.label, required this.value});
  final String label, value;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 11, 16, 11),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(color: adminMutedColor(theme), fontSize: 10),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: adminHeadingColor(theme),
              fontSize: 11,
              fontWeight: AppFontWeights.semiBold,
            ),
          ),
        ],
      ),
    );
  }
}

class _InlineNotice extends StatelessWidget {
  const _InlineNotice({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(18),
      child: Text(
        text,
        style: TextStyle(
          color: adminMutedColor(theme),
          fontSize: 10,
          height: 1.5,
        ),
      ),
    );
  }
}

class _AudienceWorkspace extends StatefulWidget {
  const _AudienceWorkspace({required this.canManage});
  final bool canManage;
  @override
  State<_AudienceWorkspace> createState() => _AudienceWorkspaceState();
}

class _AudienceWorkspaceState extends State<_AudienceWorkspace> {
  final _repo = MarketingWorkspaceRepository();
  final _name = TextEditingController();
  final List<_SegmentRule> _rules = [_SegmentRule()];
  String _logic = 'and';
  late Future<List<Map<String, dynamic>>> _segments;
  bool _saving = false;
  bool _previewing = false;
  int? _previewCount;
  @override
  void initState() {
    super.initState();
    _segments = _repo.loadSegments();
  }

  @override
  void dispose() {
    _name.dispose();
    for (final rule in _rules) {
      rule.value.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        _Panel(
          title: _ar ? 'منشئ الشرائح الديناميكية' : 'Dynamic segment builder',
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _name,
                  decoration: InputDecoration(
                    labelText: _ar ? 'اسم الشريحة' : 'Segment name',
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: SizedBox(
                    width: 180,
                    child: DropdownButtonFormField<String>(
                      initialValue: _logic,
                      decoration: InputDecoration(
                        labelText: _ar ? 'مطابقة الشروط' : 'Match conditions',
                        border: const OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: [
                        DropdownMenuItem(
                          value: 'and',
                          child: SizedBox(
                            width: 72,
                            child: Text(
                              _ar ? 'كل الشروط (AND)' : 'All conditions (AND)',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        DropdownMenuItem(
                          value: 'or',
                          child: SizedBox(
                            width: 72,
                            child: Text(
                              _ar ? 'أي شرط (OR)' : 'Any condition (OR)',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                      onChanged: (value) => setState(() {
                        _logic = value ?? _logic;
                        _previewCount = null;
                      }),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                for (var index = 0; index < _rules.length; index++) ...[
                  if (index > 0)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(bottom: 8),
                      child: Text(
                        _logic == 'and'
                            ? (_ar ? 'و (AND)' : 'AND')
                            : (_ar ? 'أو (OR)' : 'OR'),
                        style: TextStyle(
                          color: adminMutedColor(theme),
                          fontSize: 10,
                        ),
                      ),
                    ),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _rules[index].field,
                          decoration: InputDecoration(
                            labelText: _ar ? 'الحقل' : 'Field',
                            border: const OutlineInputBorder(),
                            isDense: true,
                          ),
                          items: [
                            for (final field in _segmentFields)
                              DropdownMenuItem(
                                value: field,
                                child: SizedBox(
                                  width: 68,
                                  child: Text(
                                    _segmentFieldLabel(field),
                                    overflow: TextOverflow.ellipsis,
                                    maxLines: 1,
                                  ),
                                ),
                              ),
                          ],
                          onChanged: (v) => setState(() {
                            final rule = _rules[index];
                            rule.field = v ?? rule.field;
                            rule.operator = _defaultSegmentOperator(rule.field);
                            rule.value.text = _defaultSegmentValue(rule.field);
                            _previewCount = null;
                          }),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 145,
                        child: DropdownButtonFormField<String>(
                          initialValue: _rules[index].operator,
                          decoration: InputDecoration(
                            labelText: _ar ? 'المقارنة' : 'Operator',
                            border: const OutlineInputBorder(),
                            isDense: true,
                          ),
                          items: [
                            for (final op in _segmentOperators(
                              _rules[index].field,
                            ))
                              DropdownMenuItem(value: op, child: Text(op)),
                          ],
                          onChanged: (v) => setState(() {
                            _rules[index].operator =
                                v ?? _rules[index].operator;
                            _previewCount = null;
                          }),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 150,
                        child: TextFormField(
                          controller: _rules[index].value,
                          decoration: InputDecoration(
                            labelText: _ar ? 'القيمة' : 'Value',
                            border: const OutlineInputBorder(),
                            isDense: true,
                          ),
                          onChanged: (_) =>
                              setState(() => _previewCount = null),
                        ),
                      ),
                      if (_rules.length > 1)
                        IconButton(
                          tooltip: _ar ? 'حذف الشرط' : 'Remove condition',
                          onPressed: () => setState(() {
                            _rules.removeAt(index).value.dispose();
                            _previewCount = null;
                          }),
                          icon: const Icon(Icons.close, size: 17),
                        ),
                    ],
                  ),
                ],
                if (_rules.length < 32)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton.icon(
                      onPressed: () => setState(() {
                        _rules.add(_SegmentRule());
                        _previewCount = null;
                      }),
                      icon: const Icon(Icons.add, size: 16),
                      label: Text(_ar ? 'إضافة شرط' : 'Add condition'),
                    ),
                  ),
                const SizedBox(height: 12),
                Text(
                  _previewCount == null
                      ? (_ar
                            ? 'المعاينة تُحسب مباشرة من ملفات العملاء والطلبات المكتملة وموافقات التسويق.'
                            : 'Preview is calculated from customer profiles, completed orders, and marketing consent records.')
                      : (_ar
                            ? 'العملاء المطابقون: $_previewCount'
                            : 'Matching customers: $_previewCount'),
                  style: TextStyle(color: adminMutedColor(theme), fontSize: 11),
                ),
                if (widget.canManage)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: OutlinedButton.icon(
                        onPressed: _previewing ? null : _preview,
                        icon: _previewing
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.groups_outlined, size: 17),
                        label: Text(
                          _ar ? 'معاينة حجم الشريحة' : 'Preview audience size',
                        ),
                      ),
                    ),
                  ),
                if (widget.canManage)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: FilledButton.icon(
                        onPressed: _saving ? null : _save,
                        icon: _saving
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.save_outlined, size: 17),
                        label: Text(_ar ? 'حفظ الشريحة' : 'Save segment'),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        _Panel(
          title: _ar ? 'الشرائح المحفوظة' : 'Saved segments',
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: _segments,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Padding(
                  padding: EdgeInsets.all(20),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (snapshot.hasError) {
                return _InlineNotice(
                  text: _ar
                      ? 'تعذر تحميل الشرائح؛ تحقق من ترحيل قاعدة البيانات وصلاحيات marketing.audience.read.'
                      : 'Segments could not be loaded. Verify the migration and marketing.audience.read permission.',
                );
              }
              final rows = snapshot.data ?? [];
              if (rows.isEmpty) {
                return _InlineNotice(
                  text: _ar
                      ? 'لا توجد شرائح محفوظة بعد.'
                      : 'No saved segments yet.',
                );
              }
              return Column(
                children: [
                  for (final row in rows)
                    _DataLine(
                      label: '${row['name'] ?? ''}',
                      value: '${row['segment_type'] ?? 'dynamic'}',
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) return;
    setState(() => _saving = true);
    try {
      await _repo.saveSegment(
        name: _name.text.trim(),
        description: '',
        definition: _definition,
      );
      _name.clear();
      _segments = _repo.loadSegments();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _ar ? 'تعذر حفظ الشريحة. تحقق من صلاحية إدارة الجمهور.' : 'Could not save segment. Check audience management permission.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _preview() async {
    setState(() => _previewing = true);
    try {
      final count = await _repo.previewSegment(_definition);
      if (mounted) setState(() => _previewCount = count);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _ar
                  ? 'تعذرت معاينة الشريحة بهذه القاعدة.'
                  : 'Could not preview this segment rule.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _previewing = false);
    }
  }

  Map<String, dynamic> get _definition => {
    'version': 1,
    'logic': _logic,
    'conditions': [
      for (final rule in _rules)
        {
          'field': rule.field,
          'operator': rule.operator,
          'value': _segmentBooleanFields.contains(rule.field)
              ? rule.value.text.toLowerCase() == 'true'
              : _segmentNumericFields.contains(rule.field)
              ? num.tryParse(rule.value.text) ?? rule.value.text
              : rule.value.text,
        },
    ],
  };
}

class _SegmentRule {
  _SegmentRule() : value = TextEditingController(text: '60');
  String field = 'inactive_days';
  String operator = 'gte';
  final TextEditingController value;
}

const _segmentFields = <String>[
  'registered_at',
  'last_order_at',
  'order_count',
  'total_spent',
  'average_order_value',
  'branch_id',
  'product_id',
  'category_id',
  'loyalty_points',
  'subscription_status',
  'coupon_used',
  'abandoned_cart',
  'marketing_consent',
  'inactive_days',
];
const _segmentNumericFields = <String>{
  'order_count',
  'total_spent',
  'average_order_value',
  'loyalty_points',
  'inactive_days',
  'registered_at',
  'last_order_at',
};
const _segmentBooleanFields = <String>{
  'coupon_used',
  'abandoned_cart',
  'marketing_consent',
};
String _defaultSegmentOperator(String field) =>
    field == 'registered_at' || field == 'last_order_at'
    ? 'within_days'
    : _segmentBooleanFields.contains(field) ||
          field == 'branch_id' ||
          field == 'product_id' ||
          field == 'category_id' ||
          field == 'subscription_status'
    ? 'eq'
    : 'gte';
String _defaultSegmentValue(String field) =>
    _segmentBooleanFields.contains(field)
    ? 'true'
    : field == 'subscription_status'
    ? 'active'
    : _segmentNumericFields.contains(field)
    ? '60'
    : '';
List<String> _segmentOperators(String field) =>
    field == 'registered_at' || field == 'last_order_at'
    ? const ['within_days', 'not_within_days']
    : field == 'branch_id' ||
          field == 'product_id' ||
          field == 'category_id' ||
          field == 'subscription_status'
    ? const ['eq', 'neq']
    : _segmentBooleanFields.contains(field)
    ? const ['eq']
    : const ['eq', 'gte', 'lte'];
String _segmentFieldLabel(String field) {
  final labels = <String, (String, String)>{
    'registered_at': ('تاريخ التسجيل', 'Registration date'),
    'last_order_at': ('آخر طلب', 'Last order date'),
    'order_count': ('عدد الطلبات', 'Order count'),
    'total_spent': ('إجمالي الإنفاق', 'Total spend'),
    'average_order_value': ('متوسط قيمة الطلب', 'Average order value'),
    'branch_id': ('الفرع المفضل (معرّف)', 'Preferred branch (ID)'),
    'product_id': ('اشترى منتجًا (معرّف)', 'Purchased product (ID)'),
    'category_id': ('اشترى من فئة (معرّف)', 'Purchased category (ID)'),
    'loyalty_points': ('رصيد نقاط الولاء', 'Loyalty points'),
    'subscription_status': ('حالة الاشتراك', 'Subscription status'),
    'coupon_used': ('استخدم قسيمة', 'Used a coupon'),
    'abandoned_cart': ('لديه سلة متروكة', 'Has abandoned cart'),
    'marketing_consent': ('موافقة التسويق', 'Marketing consent'),
    'inactive_days': ('أيام عدم النشاط', 'Days inactive'),
  };
  final pair = labels[field]!;
  return _ar ? pair.$1 : pair.$2;
}

class _AbandonedCartWorkspace extends StatefulWidget {
  const _AbandonedCartWorkspace({required this.canRead});
  final bool canRead;
  @override
  State<_AbandonedCartWorkspace> createState() =>
      _AbandonedCartWorkspaceState();
}

class _AbandonedCartWorkspaceState extends State<_AbandonedCartWorkspace> {
  late Future<List<AdminCart>> _carts;
  String _query = '';
  @override
  void initState() {
    super.initState();
    _carts = MarketingWorkspaceRepository().loadAbandonedCarts();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.canRead) {
      return Center(
        child: Text(
          'marketing.abandoned_carts.read',
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      );
    }
    final theme = Theme.of(context);
    return FutureBuilder<List<AdminCart>>(
      future: _carts,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Text(
                _ar
                    ? 'تعذر تحميل السلال. يتطلب ذلك ترحيل Marketing Cloud وصلاحية التسويق في نطاق الفرع.'
                    : 'Cart data is unavailable. Apply the Marketing Cloud migration and verify branch-scoped marketing access.',
              ),
            ),
          );
        }
        final all = snapshot.data ?? [];
        final carts = all
            .where(
              (c) =>
                  ('${c.customerName ?? ''} ${c.items.map((i) => i.productNameFor(AppLocale.instance.language)).join(' ')}')
                      .toLowerCase()
                      .contains(_query.toLowerCase()),
            )
            .toList();
        final abandoned = all.where((c) => c.status == 'abandoned').length;
        final value = all.fold<double>(0, (s, c) => s + c.total);
        return ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _Metric(
                  label: _ar ? 'سلال مؤهلة' : 'Eligible carts',
                  value: all.length,
                  icon: AppIcons.shoppingCart01,
                ),
                _Metric(
                  label: _ar ? 'سلال خاملة 24 ساعة' : 'Inactive 24 hours',
                  value: abandoned,
                  icon: AppIcons.time01,
                ),
                Container(
                  width: 190,
                  height: 96,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    border: Border.all(color: adminCardBorderColor(theme)),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _ar ? 'إجمالي قيمة السلال' : 'Total cart value',
                        style: TextStyle(
                          color: adminMutedColor(theme),
                          fontSize: 9,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        value.toStringAsFixed(2),
                        style: TextStyle(
                          color: adminHeadingColor(theme),
                          fontSize: 20,
                          fontWeight: AppFontWeights.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _Panel(
              title: _ar
                  ? 'السلال المؤهلة للاسترداد'
                  : 'Eligible recovery carts',
              trailing: SizedBox(
                width: 230,
                child: TextField(
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: _ar ? 'بحث' : 'Search carts',
                    prefixIcon: const Icon(Icons.search, size: 17),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),
              child: carts.isEmpty
                  ? _InlineNotice(
                      text: _ar
                          ? 'لا توجد سلال مطابقة أو لا توجد بيانات بعد.'
                          : 'No matching carts or no cart data yet.',
                    )
                  : Column(
                      children: [
                        for (final cart in carts)
                          _CartMarketingRow(
                            cart: cart,
                            onTap: () => showDialog<void>(
                              context: context,
                              builder: (_) => _CartMarketingDetails(cart: cart),
                            ),
                          ),
                      ],
                    ),
            ),
            const SizedBox(height: 12),
            Text(
              _ar
                  ? 'التذكيرات الآلية لا تُفعّل هنا. يجب إضافة موافقة تسويقية مناسبة وتكوين مزود ورسالة قبل الإرسال.'
                  : 'Recovery messages are not activated here. A channel-specific consent, configured provider and approved message are required before sending.',
              style: TextStyle(
                color: adminMutedColor(theme),
                fontSize: 10,
                height: 1.45,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _CartMarketingRow extends StatelessWidget {
  const _CartMarketingRow({required this.cart, required this.onTap});
  final AdminCart cart;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    cart.customerName?.trim().isNotEmpty == true
                        ? cart.customerName!
                        : (_ar ? 'عميل' : 'Customer'),
                    style: TextStyle(
                      color: adminHeadingColor(theme),
                      fontWeight: AppFontWeights.bold,
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${cart.branchNameFor(AppLocale.instance.language)} · ${cart.items.length} ${_ar ? 'منتجات' : 'items'}',
                    style: TextStyle(
                      color: adminMutedColor(theme),
                      fontSize: 9,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              cart.total.toStringAsFixed(2),
              style: TextStyle(
                color: adminHeadingColor(theme),
                fontSize: 11,
                fontWeight: AppFontWeights.semiBold,
              ),
            ),
            const SizedBox(width: 12),
            AdminStatusBadge(
              label: cart.status == 'abandoned'
                  ? (_ar ? 'متروكة' : 'Abandoned')
                  : (_ar ? 'نشطة' : 'Active'),
              color: cart.status == 'abandoned'
                  ? AppColor.adminWarning
                  : AppColor.adminAccent,
            ),
          ],
        ),
      ),
    );
  }
}

class _CartMarketingDetails extends StatelessWidget {
  const _CartMarketingDetails({required this.cart});
  final AdminCart cart;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 620),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      cart.customerName ?? (_ar ? 'عميل' : 'Customer'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  _DataLine(
                    label: _ar ? 'الفرع' : 'Branch',
                    value: cart.branchNameFor(AppLocale.instance.language),
                  ),
                  _DataLine(
                    label: _ar ? 'آخر نشاط' : 'Last activity',
                    value: cart.updatedAt?.toLocal().toString() ?? '—',
                  ),
                  for (final item in cart.items)
                    _DataLine(
                      label:
                          '${item.productNameFor(AppLocale.instance.language)} × ${item.quantity}',
                      value: item.lineTotal.toStringAsFixed(2),
                    ),
                  const Divider(),
                  _DataLine(
                    label: _ar ? 'قيمة السلة' : 'Cart value',
                    value: cart.total.toStringAsFixed(2),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                _ar
                    ? 'لم تُسجل محاولات استرداد حتى الآن.'
                    : 'No recovery attempts are recorded yet.',
                style: TextStyle(color: adminMutedColor(theme), fontSize: 10),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MarketingProvider {
  const _MarketingProvider(
    this.code,
    this.nameEn,
    this.nameAr,
    this.category,
    this.capabilities,
    this.requirements,
  );
  final String code, nameEn, nameAr, category;
  final List<String> capabilities;
  final String requirements;
}

const _providers = <_MarketingProvider>[
  _MarketingProvider(
    'facebook_pages',
    'Facebook Pages',
    'صفحات فيسبوك',
    'social',
    ['Account discovery', 'Page publishing'],
    'META_APP_ID, META_APP_SECRET, page permissions, app review',
  ),
  _MarketingProvider(
    'instagram',
    'Instagram Professional',
    'إنستغرام للأعمال',
    'social',
    ['Professional account discovery', 'Media publishing'],
    'Meta Business account, linked Facebook Page, Instagram content publishing approval',
  ),
  _MarketingProvider('meta_ads', 'Meta Ads', 'إعلانات ميتا', 'ads', [
    'Ad account discovery',
    'Paused campaign drafts',
    'Insights',
  ], 'Meta Business verification, ads permissions, billing setup'),
  _MarketingProvider('tiktok', 'TikTok', 'تيك توك', 'social', [
    'Account discovery',
    'Video publishing',
  ], 'TikTok developer app, approved Content Posting API scopes'),
  _MarketingProvider('tiktok_ads', 'TikTok Ads', 'إعلانات تيك توك', 'ads', [
    'Ad accounts',
    'Campaign drafts',
    'Insights',
  ], 'TikTok Ads Manager and approved Marketing API access'),
  _MarketingProvider('snapchat', 'Snapchat', 'سناب شات', 'social', [
    'Account discovery',
  ], 'Snap Kit / Public Profile approval'),
  _MarketingProvider(
    'snapchat_ads',
    'Snapchat Ads',
    'إعلانات سناب شات',
    'ads',
    ['Ad account discovery', 'Campaign drafts', 'Insights'],
    'Snapchat Business account and Marketing API approval',
  ),
  _MarketingProvider('google_ads', 'Google Ads', 'إعلانات جوجل', 'ads', [
    'Accounts',
    'Campaign drafts',
    'Conversion reporting',
  ], 'Google Ads developer token and OAuth client approval'),
  _MarketingProvider(
    'google_business_profile',
    'Google Business Profile',
    'ملف النشاط التجاري من جوجل',
    'social',
    ['Location discovery', 'Profile updates'],
    'Verified business profile and approved API project',
  ),
  _MarketingProvider('youtube', 'YouTube', 'يوتيوب', 'social', [
    'Channel discovery',
    'Video uploads',
  ], 'Google OAuth consent screen and YouTube Data API quota'),
  _MarketingProvider('x', 'X', 'إكس', 'social', [
    'Account status',
  ], 'X developer project and approved API tier'),
  _MarketingProvider('linkedin', 'LinkedIn', 'لينكدإن', 'social', [
    'Organization discovery',
  ], 'LinkedIn app review and organization permissions'),
  _MarketingProvider(
    'whatsapp_business',
    'WhatsApp Business',
    'واتساب للأعمال',
    'direct',
    ['Approved templates', 'Message delivery'],
    'Meta business verification, WABA, phone number and approved templates',
  ),
  _MarketingProvider('email', 'Email Marketing', 'التسويق بالبريد', 'direct', [
    'Existing send-email backend',
    'Delivery webhooks',
  ], 'Resend API key and verified sender domain on server'),
  _MarketingProvider('sms', 'SMS', 'الرسائل النصية', 'direct', [
    'Provider adapter contract',
  ], 'Official SMS provider account and server-side credentials'),
  _MarketingProvider(
    'firebase_push',
    'Firebase Push',
    'إشعارات Firebase',
    'direct',
    ['Existing send-push backend'],
    'Firebase project, FCM service account in Edge Function secrets',
  ),
  _MarketingProvider(
    'in_app',
    'In-App Messaging',
    'رسائل داخل التطبيق',
    'direct',
    ['Campaign-linked app notifications'],
    'Customer app placements and event acknowledgment',
  ),
  _MarketingProvider(
    'firebase_analytics',
    'Firebase Analytics',
    'تحليلات Firebase',
    'tracking',
    ['App events'],
    'Firebase Analytics enabled in customer applications',
  ),
  _MarketingProvider(
    'google_analytics_4',
    'Google Analytics 4',
    'تحليلات جوجل 4',
    'tracking',
    ['Web/app events'],
    'GA4 property and Measurement Protocol secret on server',
  ),
  _MarketingProvider(
    'meta_conversions',
    'Meta Conversions API',
    'واجهة تحويلات ميتا',
    'tracking',
    ['Server-side purchase events'],
    'Meta dataset, access token in Vault, consent review',
  ),
  _MarketingProvider(
    'tiktok_events',
    'TikTok Events API',
    'واجهة أحداث تيك توك',
    'tracking',
    ['Server-side events'],
    'TikTok pixel and Events API token in Vault',
  ),
  _MarketingProvider(
    'snapchat_conversions',
    'Snapchat Conversions',
    'تحويلات سناب شات',
    'tracking',
    ['Server-side events'],
    'Snap pixel and Conversions API token in Vault',
  ),
  _MarketingProvider(
    'google_ads_conversions',
    'Google Ads Conversions',
    'تحويلات إعلانات جوجل',
    'tracking',
    ['Verified purchase imports'],
    'Google Ads conversion action and OAuth approval',
  ),
];

class _AutomationRecoveryWorkspace extends StatelessWidget {
  const _AutomationRecoveryWorkspace({
    required this.canManage,
    required this.canReadCarts,
  });

  final bool canManage;
  final bool canReadCarts;

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    child: Column(
      children: [
        Material(
          color: Theme.of(context).scaffoldBackgroundColor,
          child: TabBar(
            tabs: [
              Tab(text: _ar ? 'الرحلات التلقائية' : 'Journeys'),
              Tab(text: _ar ? 'السلات المتروكة' : 'Abandoned carts'),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            children: [
              _AutomationWorkspace(
                destination: 'automations',
                canManage: canManage,
              ),
              _AbandonedCartWorkspace(canRead: canReadCarts),
            ],
          ),
        ),
      ],
    ),
  );
}

class _IntegrationWorkspace extends StatefulWidget {
  const _IntegrationWorkspace({
    required this.destination,
    required this.canManage,
  });
  final String destination;
  final bool canManage;
  @override
  State<_IntegrationWorkspace> createState() => _IntegrationWorkspaceState();
}

class _IntegrationWorkspaceState extends State<_IntegrationWorkspace> {
  late Future<List<Map<String, dynamic>>> _connections;
  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() =>
      _connections = MarketingWorkspaceRepository().loadProviderConnections();
  List<_MarketingProvider> get _visibleProviders => _providers.where((p) {
    if (widget.destination == 'ad_accounts' ||
        widget.destination == 'paid_campaigns' ||
        widget.destination == 'ad_creatives' ||
        widget.destination == 'ad_budgets') {
      return p.category == 'ads';
    }
    if (widget.destination == 'tracking_integrations') {
      return p.category == 'tracking';
    }
    if (widget.destination == 'direct_channels') return p.category == 'direct';
    if (widget.destination == 'platforms') return p.category == 'social';
    return true;
  }).toList();
  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _connections,
      builder: (context, snapshot) {
        final connections = snapshot.data ?? const <Map<String, dynamic>>[];
        return ListView(
          padding: const EdgeInsets.all(24),
          children: [
            if (snapshot.hasError)
              _InlineNotice(
                text: _ar
                    ? 'تعذر قراءة سجل إعدادات المزودين؛ طبّق ترحيل Marketing Cloud.'
                    : 'Provider setup records are unavailable. Apply the Marketing Cloud migration.',
              ),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _Metric(
                  label: _ar ? 'مزودون في الدليل' : 'Providers in catalog',
                  value: _visibleProviders.length,
                  icon: AppIcons.globe02,
                ),
                _Metric(
                  label: _ar
                      ? 'حسابات متصلة ومتحققة'
                      : 'Verified connected accounts',
                  value: connections
                      .where((c) => c['status'] == 'connected_verified')
                      .length,
                  icon: AppIcons.checkmarkBadge01,
                ),
                _Metric(
                  label: _ar ? 'تحتاج بيانات اعتماد' : 'Awaiting credentials',
                  value: connections
                      .where(
                        (c) =>
                            c['status'] == 'awaiting_credentials' ||
                            c['status'] == 'not_configured',
                      )
                      .length,
                  icon: AppIcons.lock,
                ),
              ],
            ),
            const SizedBox(height: 16),
            for (final provider in _visibleProviders)
              _ProviderRow(
                provider: provider,
                connection: connections
                    .where((c) => c['provider_code'] == provider.code)
                    .firstOrNull,
                canManage: widget.canManage,
                onSetup: () => _setup(context, provider),
              ),
          ],
        );
      },
    );
  }

  Future<void> _setup(BuildContext context, _MarketingProvider provider) async {
    final label = TextEditingController();
    final notes = TextEditingController();
    final ar = _ar;
    try {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(
            '${ar ? 'إعداد' : 'Setup'} · ${ar ? provider.nameAr : provider.nameEn}',
          ),
          content: SizedBox(
            width: 480,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  ar ? 'المتطلبات' : 'Prerequisites',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                Text(
                  '• ${provider.requirements}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: label,
                  decoration: InputDecoration(
                    labelText: ar
                        ? 'اسم النشاط أو الحساب'
                        : 'Business or account label',
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: notes,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: ar
                        ? 'ملاحظات الإعداد (لا تضع أسرارًا هنا)'
                        : 'Setup notes (do not enter secrets here)',
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(ar ? 'إغلاق' : 'Close'),
            ),
            FilledButton(
              onPressed: widget.canManage
                  ? () async {
                      try {
                        await SupabaseService.client
                            .schema('marketing')
                            .rpc(
                              'configure_provider_setup',
                              params: {
                                'p_provider_code': provider.code,
                                'p_business_label': label.text.trim(),
                                'p_setup_notes': notes.text.trim(),
                              },
                            );
                        if (context.mounted) {
                          Navigator.pop(dialogContext);
                          setState(_reload);
                        }
                      } catch (_) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                ar
                                    ? 'تعذر حفظ إعداد المزود.'
                                    : 'Provider setup could not be saved.',
                              ),
                            ),
                          );
                        }
                      }
                    }
                  : null,
              child: Text(ar ? 'حفظ المتطلبات' : 'Save prerequisites'),
            ),
          ],
        ),
      );
    } finally {
      label.dispose();
      notes.dispose();
    }
  }
}

class _IntegrationsSettingsWorkspace extends StatelessWidget {
  const _IntegrationsSettingsWorkspace({
    required this.canManage,
    required this.canReadConsent,
    required this.canCreate,
    required this.canReview,
    required this.canSchedule,
  });

  final bool canManage, canReadConsent, canCreate, canReview, canSchedule;

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 3,
    child: Column(
      children: [
        Material(
          color: Theme.of(context).scaffoldBackgroundColor,
          child: TabBar(
            tabs: [
              Tab(text: _ar ? 'القنوات' : 'Channels'),
              Tab(text: _ar ? 'الموافقات' : 'Consent'),
              Tab(text: _ar ? 'إعدادات مساحة التسويق' : 'Workspace settings'),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            children: [
              _IntegrationWorkspace(
                destination: 'integrations',
                canManage: canManage,
              ),
              _ConsentWorkspace(
                canRead: canReadConsent,
                cubit: context.read<MarketingCubit>(),
              ),
              _OperationsWorkspace(
                destination: 'settings',
                canManage: canManage,
                canReadConsent: canReadConsent,
                canCreate: canCreate,
                canReview: canReview,
                canSchedule: canSchedule,
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _ProviderRow extends StatelessWidget {
  const _ProviderRow({
    required this.provider,
    required this.connection,
    required this.canManage,
    required this.onSetup,
  });
  final _MarketingProvider provider;
  final Map<String, dynamic>? connection;
  final bool canManage;
  final VoidCallback onSetup;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = '${connection?['status'] ?? 'not_configured'}';
    final label = switch (status) {
      'connected_verified' => _ar ? 'متصل ومتحقق' : 'Connected and verified',
      'connected_limited' =>
        _ar ? 'متصل بصلاحيات محدودة' : 'Connected with limited permissions',
      'awaiting_credentials' =>
        _ar ? 'بانتظار بيانات الاعتماد' : 'Awaiting credentials',
      'awaiting_approval' =>
        _ar ? 'بانتظار موافقة المنصة' : 'Awaiting platform approval',
      'temporarily_unavailable' =>
        _ar ? 'غير متاح مؤقتًا' : 'Temporarily unavailable',
      _ => _ar ? 'غير مُعد' : 'Not configured',
    };
    final color = status == 'connected_verified'
        ? AppColor.trendPositive
        : status == 'temporarily_unavailable'
        ? AppColor.trendNegative
        : AppColor.adminWarning;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border.all(color: adminCardBorderColor(theme)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: adminFlagBackground(
                theme,
                AppColor.adminAccent,
                AppColor.adminAccentSurface,
              ),
              borderRadius: BorderRadius.circular(9),
            ),
            child: AppIcon(
              provider.category == 'ads'
                  ? AppIcons.promotion
                  : provider.category == 'direct'
                  ? AppIcons.smartPhone01
                  : provider.category == 'tracking'
                  ? AppIcons.securityCheck
                  : AppIcons.globe02,
              size: 20,
              color: AppColor.adminAccent,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _ar ? provider.nameAr : provider.nameEn,
                  style: TextStyle(
                    color: adminHeadingColor(theme),
                    fontSize: 11,
                    fontWeight: AppFontWeights.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  provider.capabilities.join(' · '),
                  style: TextStyle(color: adminMutedColor(theme), fontSize: 9),
                ),
                if (connection?['account_label'] != null)
                  Text(
                    '${connection?['account_label']}',
                    style: TextStyle(
                      color: adminMutedColor(theme),
                      fontSize: 9,
                    ),
                  ),
              ],
            ),
          ),
          AdminStatusBadge(label: label, color: color),
          const SizedBox(width: 8),
          OutlinedButton(
            onPressed: canManage ? onSetup : null,
            child: Text(_ar ? 'متطلبات الربط' : 'Setup'),
          ),
        ],
      ),
    );
  }
}

class _AutomationWorkspace extends StatefulWidget {
  const _AutomationWorkspace({
    required this.destination,
    required this.canManage,
  });
  final String destination;
  final bool canManage;
  @override
  State<_AutomationWorkspace> createState() => _AutomationWorkspaceState();
}

class _AutomationWorkspaceState extends State<_AutomationWorkspace> {
  late Future<List<Map<String, dynamic>>> _workflows;
  bool _saving = false;
  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() => _workflows = MarketingWorkspaceRepository().loadWorkflows();
  static const templates = <String>[
    'Abandoned cart recovery',
    'Welcome journey',
    'First order incentive',
    'Customer reactivation',
    'Loyalty milestone',
    'Subscription renewal',
    'Post purchase feedback',
    'Ramadan offers',
    'Eid offers',
  ];
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        _Panel(
          title: _ar ? 'قوالب بدء التشغيل' : 'Starter workflow templates',
          child: Column(
            children: [
              for (final template in templates)
                _DataLine(
                  label: _ar ? _templateAr(template) : template,
                  value: _ar ? 'مسودة فقط' : 'Draft only',
                ),
            ],
          ),
        ),
        if (widget.canManage)
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 16),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilledButton.icon(
                onPressed: _saving
                    ? null
                    : () => _createDraft('Abandoned cart recovery'),
                icon: _saving
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.add, size: 17),
                label: Text(
                  _ar
                      ? 'إنشاء مسودة استرداد سلة'
                      : 'Create cart recovery draft',
                ),
              ),
            ),
          ),
        _Panel(
          title: _ar ? 'سير العمل المحفوظ' : 'Saved workflows',
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: _workflows,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Padding(
                  padding: EdgeInsets.all(18),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (snapshot.hasError) {
                return _InlineNotice(
                  text: _ar
                      ? 'تعذر تحميل مسودات سير العمل.'
                      : 'Workflow drafts are unavailable.',
                );
              }
              final list = snapshot.data ?? [];
              if (list.isEmpty) {
                return _InlineNotice(
                  text: _ar
                      ? 'لا توجد مسودات حتى الآن.'
                      : 'No workflow drafts yet.',
                );
              }
              return Column(
                children: [
                  for (final w in list)
                    _DataLine(
                      label: '${w['name']}',
                      value: '${w['status']} · v${w['current_version']}',
                    ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        Text(
          _ar
              ? 'القوالب معطلة افتراضيًا. لا توجد مهام آلية قيد الإرسال؛ يتطلب التنفيذ عامل Edge/Cron مع مراجعة الأمان والموافقة.'
              : 'Templates are disabled by default. No automation is dispatching messages; durable Edge/Cron execution and approval remain prerequisites.',
          style: TextStyle(
            color: adminMutedColor(theme),
            fontSize: 10,
            height: 1.45,
          ),
        ),
      ],
    );
  }

  Future<void> _createDraft(String name) async {
    setState(() => _saving = true);
    try {
      await SupabaseService.client
          .schema('marketing')
          .rpc(
            'save_workflow_draft',
            params: {
              'p_id': null,
              'p_name': name,
              'p_description': 'Disabled starter workflow draft',
              'p_definition': {
                'nodes': [
                  {'id': 'trigger', 'type': 'cart_abandoned', 'config': {}},
                  {
                    'id': 'wait',
                    'type': 'delay',
                    'config': {'hours': 24},
                  },
                  {
                    'id': 'send',
                    'type': 'send_push',
                    'config': {'requires_consent': true},
                  },
                  {'id': 'exit', 'type': 'exit', 'config': {}},
                ],
                'edges': [
                  {'source': 'trigger', 'target': 'wait'},
                  {'source': 'wait', 'target': 'send'},
                  {'source': 'send', 'target': 'exit'},
                ],
              },
            },
          );
      _reload();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _ar ? 'تعذر حفظ المسودة.' : 'Could not save workflow draft.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

String _templateAr(String value) => switch (value) {
  'Abandoned cart recovery' => 'استرداد السلة المتروكة',
  'Welcome journey' => 'رحلة الترحيب',
  'First order incentive' => 'حافز الطلب الأول',
  'Customer reactivation' => 'إعادة تنشيط العملاء',
  'Loyalty milestone' => 'إنجاز ولاء',
  'Subscription renewal' => 'تجديد الاشتراك',
  'Post purchase feedback' => 'تقييم ما بعد الشراء',
  'Ramadan offers' => 'عروض رمضان',
  'Eid offers' => 'عروض العيد',
  _ => value,
};

class _ContentWorkspace extends StatelessWidget {
  const _ContentWorkspace({
    required this.destination,
    required this.canCreate,
    required this.cubit,
    required this.onOpenIntegration,
  });
  final String destination;
  final bool canCreate;
  final MarketingCubit cubit;
  final VoidCallback onOpenIntegration;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ar = _ar;
    final title = ar ? 'مسودة محتوى الحملة' : 'Campaign content draft';
    final supported =
        destination == 'email_designer' ||
        destination == 'push_composer' ||
        destination == 'content';
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        _Panel(
          title: title,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  supported
                      ? (ar
                            ? 'مسودة متعددة اللغات'
                            : 'Bilingual campaign draft')
                      : (ar
                            ? 'يتطلب هذا المحرر اتصال مزود'
                            : 'This composer requires a connected provider'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  supported
                      ? (ar
                            ? 'يُحفظ المحتوى كنسخة مسودة للحملة. النشر لن يبدأ حتى المراجعة والجدولة.'
                            : 'Content is saved as a campaign draft version. Nothing publishes until review and scheduling.')
                      : (ar
                            ? 'لا يوجد ناشر موثق لهذه القناة حاليًا. أكمل إعداد التكامل لعرض متطلبات المنصة بدقة.'
                            : 'No verified publisher exists for this channel yet. Configure the provider to see its actual requirements.'),
                  style: TextStyle(
                    color: adminMutedColor(theme),
                    fontSize: 10,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 14),
                if (supported && canCreate)
                  AdminCreateButton(
                    label: ar ? 'كتابة مسودة' : 'Compose draft',
                    onPressed: () =>
                        showMarketingCampaignBuilder(context, cubit),
                  ),
                if (!supported)
                  OutlinedButton.icon(
                    onPressed: onOpenIntegration,
                    icon: const Icon(Icons.link, size: 17),
                    label: Text(
                      ar ? 'فتح مركز التكاملات' : 'Open integration center',
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (destination == 'media_library' || destination == 'brand_assets')
          const SizedBox(height: 12),
        if (destination == 'media_library' || destination == 'brand_assets')
          _Panel(
            title: ar ? 'مكتبة وسائط الحملة' : 'Campaign media assets',
            child: _InlineNotice(
              text: ar
                  ? 'يلزم ربط سياسة التخزين ومجلد الوسائط قبل رفع الأصول أو حذفها بأمان.'
                  : 'Storage bucket permissions and campaign asset references must be implemented before uploads or safe deletion are enabled.',
            ),
          ),
      ],
    );
  }
}

class _ContentCalendarWorkspace extends StatelessWidget {
  const _ContentCalendarWorkspace({
    required this.campaigns,
    required this.canCreate,
    required this.cubit,
    required this.onOpenIntegration,
  });

  final List<MarketingCampaign> campaigns;
  final bool canCreate;
  final MarketingCubit cubit;
  final VoidCallback onOpenIntegration;

  @override
  Widget build(BuildContext context) {
    final ar = _ar;
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          Material(
            color: Theme.of(context).scaffoldBackgroundColor,
            child: TabBar(
              tabs: [
                Tab(text: ar ? 'المحتوى' : 'Content'),
                Tab(text: ar ? 'التقويم' : 'Calendar'),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                _ContentWorkspace(
                  destination: 'content',
                  canCreate: canCreate,
                  cubit: cubit,
                  onOpenIntegration: onOpenIntegration,
                ),
                _CampaignCalendar(campaigns: campaigns),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ConsentWorkspace extends StatefulWidget {
  const _ConsentWorkspace({required this.canRead, required this.cubit});
  final bool canRead;
  final MarketingCubit cubit;
  @override
  State<_ConsentWorkspace> createState() => _ConsentWorkspaceState();
}

class _ConsentWorkspaceState extends State<_ConsentWorkspace> {
  final _userId = TextEditingController();
  @override
  void dispose() {
    _userId.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<MarketingCubit, MarketingState>(
        builder: (context, state) {
          final theme = Theme.of(context);
          return ListView(
            padding: const EdgeInsets.all(24),
            children: [
              _Panel(
                title: _ar ? 'موافقات التسويق' : 'Marketing consents',
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        _ar
                            ? 'البحث بمعرف عميل محدد. لا تُعرض بيانات اتصال العميل في هذه الشاشة.'
                            : 'Look up consent for a specific customer ID. Contact details are not shown here.',
                        style: TextStyle(
                          color: adminMutedColor(theme),
                          fontSize: 10,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _userId,
                              decoration: InputDecoration(
                                labelText: _ar ? 'معرف العميل' : 'Customer ID',
                                border: const OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            onPressed: widget.canRead
                                ? () => widget.cubit.loadConsents(
                                    _userId.text.trim(),
                                  )
                                : null,
                            child: Text(_ar ? 'تحميل' : 'Load'),
                          ),
                        ],
                      ),
                      if (!widget.canRead)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Text(
                            'marketing.consent.read',
                            style: TextStyle(color: theme.colorScheme.error),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (state.consents.isNotEmpty)
                _Panel(
                  title: _ar
                      ? 'الحالة حسب القناة والغرض'
                      : 'Status by channel and purpose',
                  child: Column(
                    children: [
                      for (final c in state.consents)
                        _DataLine(
                          label: '${c.channel} · ${c.purpose}',
                          value: c.status,
                        ),
                    ],
                  ),
                ),
            ],
          );
        },
      );
}

class _OperationsWorkspace extends StatelessWidget {
  const _OperationsWorkspace({
    required this.destination,
    required this.canManage,
    required this.canReadConsent,
    required this.canCreate,
    required this.canReview,
    required this.canSchedule,
  });
  final String destination;
  final bool canManage, canReadConsent, canCreate, canReview, canSchedule;
  @override
  Widget build(BuildContext context) {
    final ar = _ar;
    final navEntry = _marketingNav
        .where((entry) => entry.id == destination)
        .firstOrNull;
    final title = navEntry == null
        ? (ar ? 'إعدادات التسويق' : 'Marketing settings')
        : (ar ? navEntry.ar : navEntry.en);
    if (destination == 'audit_logs') {
      return FutureBuilder<List<Map<String, dynamic>>>(
        future: SupabaseService.client
            .schema('marketing')
            .from('audit_logs')
            .select()
            .order('created_at', ascending: false)
            .limit(100)
            .then(
              (r) => (r as List)
                  .whereType<Map>()
                  .map(Map<String, dynamic>.from)
                  .toList(),
            ),
        builder: (context, snapshot) => ListView(
          padding: const EdgeInsets.all(24),
          children: [
            _Panel(
              title: title,
              child: snapshot.connectionState != ConnectionState.done
                  ? const Padding(
                      padding: EdgeInsets.all(20),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  : snapshot.hasError
                  ? _InlineNotice(
                      text: ar
                          ? 'سجل التدقيق غير متاح.'
                          : 'Audit log unavailable.',
                    )
                  : snapshot.data!.isEmpty
                  ? _InlineNotice(
                      text: ar
                          ? 'لا توجد تغييرات مسجلة بعد.'
                          : 'No marketing changes are recorded yet.',
                    )
                  : Column(
                      children: [
                        for (final row in snapshot.data!)
                          _DataLine(
                            label: '${row['action']} · ${row['target_type']}',
                            value: '${row['created_at']}',
                          ),
                      ],
                    ),
            ),
          ],
        ),
      );
    }
    if (destination == 'permissions') {
      return ListView(
        padding: const EdgeInsets.all(24),
        children: [
          _Panel(
            title: title,
            child: Column(
              children: [
                _DataLine(
                  label: 'marketing.create',
                  value: canCreate
                      ? (ar ? 'مسموح' : 'Granted')
                      : (ar ? 'غير مسموح' : 'Not granted'),
                ),
                _DataLine(
                  label: 'marketing.review',
                  value: canReview
                      ? (ar ? 'مسموح' : 'Granted')
                      : (ar ? 'غير مسموح' : 'Not granted'),
                ),
                _DataLine(
                  label: 'marketing.schedule',
                  value: canSchedule
                      ? (ar ? 'مسموح' : 'Granted')
                      : (ar ? 'غير مسموح' : 'Not granted'),
                ),
                _DataLine(
                  label: 'marketing.consent.read',
                  value: canReadConsent
                      ? (ar ? 'مسموح' : 'Granted')
                      : (ar ? 'غير مسموح' : 'Not granted'),
                ),
              ],
            ),
          ),
        ],
      );
    }
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        _Panel(
          title: title,
          child: Column(
            children: [
              _DataLine(
                label: ar ? 'المنطقة الزمنية للأعمال' : 'Business timezone',
                value: 'Asia/Riyadh',
              ),
              _DataLine(
                label: ar ? 'حماية الأسرار' : 'Credential security',
                value: ar
                    ? 'Edge Functions / Vault فقط'
                    : 'Edge Functions / Vault only',
              ),
              _DataLine(
                label: ar ? 'حالة التفعيل الآلي' : 'Automation activation',
                value: ar
                    ? 'موقوف حتى نشر محرك التنفيذ'
                    : 'Disabled until execution worker is deployed',
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _InlineNotice(
          text: destination == 'ai_copilot'
              ? (ar
                    ? 'المساعد سيبقى مسودة فقط. يلزم ربط موفر الذكاء المعتمد بسياق المنتجات والعروض قبل توليد محتوى يعتمد على بيانات حقيقية.'
                    : 'The copilot must remain draft-only. Connect the approved AI provider with product and offer context before generating business-specific content.')
              : (ar
                    ? 'تظهر هنا إعدادات مساحة التسويق الحالية. صلاحيات الإدارة تُدار من نظام الأدوار العام.'
                    : 'Marketing workspace configuration is shown here. Administrative permissions are controlled by the shared role system.'),
        ),
      ],
    );
  }
}

Future<void> _chooseSchedule(
  BuildContext context,
  MarketingCubit cubit,
  MarketingCampaign campaign,
) async {
  final now = DateTime.now();
  final date = await showDatePicker(
    context: context,
    initialDate: now.add(const Duration(days: 1)),
    firstDate: now,
    lastDate: now.add(const Duration(days: 365)),
  );
  if (date == null || !context.mounted) return;
  final time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(now.add(const Duration(hours: 1))),
  );
  if (time == null || !context.mounted) return;
  final when = DateTime(
    date.year,
    date.month,
    date.day,
    time.hour,
    time.minute,
  );
  if (!when.isAfter(DateTime.now())) return;
  await cubit.schedule(campaign.id, when);
}
