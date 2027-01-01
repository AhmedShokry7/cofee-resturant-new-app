import 'package:admin_app/features/admin_assistant/presentation/widgets/local_settings.dart';
import 'package:admin_app/features/admin_assistant/local/controller.dart';
import 'package:admin_app/features/admin_assistant/local/models.dart';
import 'package:admin_app/core/feedback/admin_toastification.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/auth/admin_session.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/constants/app_images.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/features/admin_assistant/data/admin_assistant_report_exporter.dart';
import 'package:admin_app/features/admin_assistant/presentation/widgets/admin_assistant_product_chart.dart';
import 'package:admin_app/features/admin_assistant/presentation/manager/admin_assistant_cubit.dart';
import 'package:admin_app/shared/widgets/admin_avatar_image.dart';
import 'package:admin_app/shared/widgets/app_icon.dart';

class AdminAssistantPanel extends StatefulWidget {
  const AdminAssistantPanel({
    super.key,
    this.session,
    this.isExpanded = false,
    this.onExpand,
    required this.onClose,
  });

  final AdminSession? session;
  final bool isExpanded;
  final VoidCallback? onExpand;
  final VoidCallback onClose;

  @override
  State<AdminAssistantPanel> createState() => _AdminAssistantPanelState();
}

class _AdminAssistantPanelState extends State<AdminAssistantPanel> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _conversationSearch = TextEditingController();

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    _conversationSearch.dispose();
    super.dispose();
  }

  void _send() {
    final text = _input.text;
    if (text.trim().isEmpty) return;
    _input.clear();
    _sendText(text);
  }

  void _sendText(String text) {
    context.read<AdminAssistantCubit>().send(text);
  }

  void _scrollToLatest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: AppMotion.normal,
          curve: AppMotion.standard,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isArabic = Directionality.of(context) == TextDirection.rtl;
    return Material(
      color: theme.colorScheme.surface,
      elevation: 18,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: double.infinity,
        height: double.infinity,
        child: Column(
          children: [
            _header(theme),
            _scopeNotice(theme),
            Expanded(
              child: widget.isExpanded
                  ? Row(
                      children: [
                        _conversationSidebar(theme, isArabic),
                        VerticalDivider(
                          width: 1,
                          color: theme.colorScheme.outlineVariant,
                        ),
                        Expanded(child: _chatContent(theme, isArabic)),
                      ],
                    )
                  : _chatContent(theme, isArabic),
            ),
            _composer(theme),
          ],
        ),
      ),
    );
  }

  Widget _chatContent(ThemeData theme, bool isArabic) =>
      BlocListener<AdminAssistantCubit, AdminAssistantState>(
        listenWhen: (previous, current) =>
            previous.messages.length != current.messages.length,
        listener: (context, state) => _scrollToLatest(),
        child: BlocBuilder<AdminAssistantCubit, AdminAssistantState>(
          builder: (context, state) {
            if (state.messages.isEmpty) return _welcome(theme, isArabic);
            return ListView(
              controller: _scroll,
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                for (final (index, message) in state.messages.indexed)
                  _message(
                    message,
                    theme,
                    isLatest: index == state.messages.length - 1,
                  ),
                if (state.authoritativeExecutionTasks.isNotEmpty)
                  _authoritativeExecutionTasksCard(
                    state.authoritativeExecutionTasks,
                    theme,
                    isArabic,
                  ),
                if (state.authoritativeAgentTaskRuns.isNotEmpty)
                  _authoritativeAgentTaskRunsCard(
                    state.authoritativeAgentTaskRuns,
                    theme,
                    isArabic,
                  ),
                if (state.executionReceipts.isNotEmpty)
                  ExpansionTile(
                    title: Text(
                      isArabic
                          ? 'إيصالات التنفيذ المحفوظة'
                          : 'Saved execution receipts',
                    ),
                    children: [
                      for (final receipt in state.executionReceipts)
                        _executionReceiptCard(receipt, theme),
                    ],
                  ),
                if (state.isSending)
                  StreamBuilder<Phase>(
                    stream: LocalAi.instance.stream,
                    initialData: LocalAi.instance.state,
                    builder: (context, snapshot) =>
                        _typing(theme, snapshot.data ?? Phase.idle, isArabic),
                  ),
                if (state.hasError) _error(theme, state.failure),
              ],
            );
          },
        ),
      );

  Widget _conversationSidebar(ThemeData theme, bool isArabic) => SizedBox(
    width: 270,
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton.tonalIcon(
            onPressed: () =>
                context.read<AdminAssistantCubit>().newConversation(),
            icon: const AppIcon(AppIcons.add01, size: 16),
            label: Text(isArabic ? 'محادثة جديدة' : 'New conversation'),
          ),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            controller: _conversationSearch,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              isDense: true,
              prefixIcon: const Icon(Icons.search, size: 18),
              hintText: isArabic ? 'ابحث في المحادثات' : 'Search chats',
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Expanded(
            child: BlocBuilder<AdminAssistantCubit, AdminAssistantState>(
              builder: (context, state) {
                final needle = _conversationSearch.text.trim().toLowerCase();
                final conversations = state.conversations.where((item) {
                  if (needle.isEmpty) return true;
                  return item.title.toLowerCase().contains(needle) ||
                      item.messages.any(
                        (message) =>
                            message.text.toLowerCase().contains(needle),
                      );
                });
                if (conversations.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          state.historyUnavailable
                              ? (isArabic
                                    ? 'تعذر تحميل المحادثات المحفوظة'
                                    : 'Saved conversations could not be loaded')
                              : (isArabic
                                    ? 'لا توجد محادثات بعد'
                                    : 'No conversations yet'),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        if (state.isRestoringHistory)
                          const Padding(
                            padding: EdgeInsets.only(top: AppSpacing.sm),
                            child: SizedBox(
                              width: 140,
                              child: LinearProgressIndicator(),
                            ),
                          )
                        else if (state.historyUnavailable)
                          TextButton(
                            onPressed: () => context
                                .read<AdminAssistantCubit>()
                                .retryConversationRestore(),
                            child: Text(isArabic ? 'إعادة المحاولة' : 'Retry'),
                          ),
                      ],
                    ),
                  );
                }
                return ListView(
                  children: [
                    for (final conversation in conversations)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                        child: ListTile(
                          dense: true,
                          selected:
                              conversation.id == state.activeConversationId,
                          enabled:
                              !state.isSending && !state.hasPendingConfirmation,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppRadius.md),
                          ),
                          title: Text(
                            conversation.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            conversation.messages.isEmpty
                                ? ''
                                : conversation.messages.last.text,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: IconButton(
                            tooltip: isArabic
                                ? 'حذف المحادثة'
                                : 'Delete conversation',
                            onPressed:
                                state.isSending || state.hasPendingConfirmation
                                ? null
                                : () => _confirmDeleteConversation(
                                    conversation.id,
                                    isArabic,
                                  ),
                            icon: const Icon(Icons.delete_outline, size: 18),
                          ),
                          onTap: () => context
                              .read<AdminAssistantCubit>()
                              .selectConversation(conversation.id),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
          BlocBuilder<AdminAssistantCubit, AdminAssistantState>(
            builder: (context, state) =>
                state.isRestoringHistory && state.conversations.isNotEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.xs,
                    ),
                    child: LinearProgressIndicator(
                      semanticsLabel: isArabic
                          ? 'جارٍ تحديث المحادثات المحفوظة'
                          : 'Refreshing saved conversations',
                    ),
                  )
                : state.historyUnavailable && state.conversations.isNotEmpty
                ? TextButton(
                    onPressed: () => context
                        .read<AdminAssistantCubit>()
                        .retryConversationRestore(),
                    child: Text(
                      isArabic
                          ? 'تعذر تحميل المحادثات المحفوظة · إعادة المحاولة'
                          : 'Saved history unavailable · Retry',
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          BlocBuilder<AdminAssistantCubit, AdminAssistantState>(
            builder: (context, state) => state.hasPendingConfirmation
                ? Text(
                    isArabic ? 'أكمل مراجعة العملية قبل تبديل المحادثة.' : 'Resolve the pending approval before switching chats.',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.tertiary,
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    ),
  );

  Widget _header(ThemeData theme) => Container(
    color: theme.colorScheme.surface,
    padding: const EdgeInsetsDirectional.fromSTEB(
      AppSpacing.lg,
      AppSpacing.md,
      AppSpacing.sm,
      AppSpacing.md,
    ),
    child: Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: AppColor.adminAccentSurface,
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Center(
            child: Image.asset(
              AppImages.aiBot,
              width: 32,
              height: 32,
              fit: BoxFit.contain,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                S.adminAssistantTitle,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: AppFontWeights.bold,
                ),
              ),
              Text(
                S.adminAssistantSubtitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const DeviceSettingsButton(),
        if (widget.onExpand != null)
          IconButton(
            tooltip: widget.isExpanded
                ? (Directionality.of(context) == TextDirection.rtl
                      ? 'تصغير المساعد'
                      : 'Restore assistant')
                : (Directionality.of(context) == TextDirection.rtl
                      ? 'توسيع لمساحة العمل'
                      : 'Expand to workspace'),
            onPressed: widget.onExpand,
            icon: AppIcon(
              widget.isExpanded ? AppIcons.zoomOutArea : AppIcons.zoomInArea,
              size: 17,
            ),
          ),
        IconButton(
          tooltip: S.close,
          onPressed: widget.onClose,
          icon: const AppIcon(AppIcons.cancel01, size: 17),
        ),
      ],
    ),
  );

  Widget _scopeNotice(ThemeData theme) => Container(
    width: double.infinity,
    padding: const EdgeInsetsDirectional.fromSTEB(
      AppSpacing.md,
      AppSpacing.sm,
      AppSpacing.md,
      AppSpacing.sm,
    ),
    color: theme.colorScheme.surfaceContainerHighest,
    child: Text(
      S.adminAssistantScopeNotice,
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    ),
  );

  Widget _welcome(ThemeData theme, bool isArabic) => Center(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(
            AppImages.aiBot,
            width: 56,
            height: 56,
            fit: BoxFit.contain,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            S.adminAssistantWelcome,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.5,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          _suggestionGrid(isArabic),
        ],
      ),
    ),
  );

  Widget _suggestionGrid(bool isArabic) => LayoutBuilder(
    builder: (context, constraints) {
      final labels = isArabic
          ? [
              'وصف منتج',
              'قارن لاتيه وكابتشينو',
              'مبيعات اليوم؟',
              'مواد منخفضة المخزون؟',
            ]
          : [
              'Product description',
              'Compare latte & cappuccino',
              'Today’s sales?',
              'Low stock materials?',
            ];
      final columns = constraints.maxWidth >= 330 ? 2 : 1;
      final gap = AppSpacing.sm;
      final width = columns == 1
          ? constraints.maxWidth
          : (constraints.maxWidth - gap) / columns;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final label in labels)
            SizedBox(width: width, child: _suggestion(label)),
        ],
      );
    },
  );

  Widget _suggestion(String text) {
    final colors = Theme.of(context).colorScheme;
    return OutlinedButton(
      onPressed: () {
        _input.text = text;
        _send();
      },
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(38),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        foregroundColor: colors.brightness == Brightness.dark
            ? colors.onSurface
            : colors.primary,
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis),
    );
  }

  Future<void> _confirmDeleteConversation(String id, bool arabic) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(arabic ? 'حذف المحادثة؟' : 'Delete conversation?'),
        content: Text(
          arabic
              ? 'ستُحذف هذه المحادثة المحفوظة نهائيًا.'
              : 'This saved conversation will be permanently deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(arabic ? 'إلغاء' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(arabic ? 'حذف' : 'Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final deleted = await context
        .read<AdminAssistantCubit>()
        .deleteConversation(id);
    if (!mounted || deleted) return;
    ScaffoldMessenger.of(context).showAppToast(
      SnackBar(
        content: Text(
          arabic ? 'تعذر حذف المحادثة' : 'Could not delete conversation',
        ),
      ),
    );
  }

  Widget _message(
    AdminAssistantMessage message,
    ThemeData theme, {
    required bool isLatest,
  }) {
    final user = message.isUser;
    return Align(
      alignment: user
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: user
          ? Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Flexible(child: _messageBubble(message.text, user, theme)),
                const SizedBox(width: AppSpacing.sm),
                AdminAvatarImage(
                  url: widget.session?.avatarUrl,
                  size: 32,
                  fallbackText: widget.session == null
                      ? null
                      : _initials(widget.session!.fullName),
                ),
              ],
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                ClipOval(
                  child: Image.asset(
                    AppImages.aiBot,
                    width: 32,
                    height: 32,
                    fit: BoxFit.contain,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _messageBubble(message.text, user, theme),
                      if (message.taskProgress case final progress?)
                        _taskProgressCard(progress, theme),
                      if (message.taskProgress?.state ==
                              'pending_confirmation' &&
                          message.actionPreview == null)
                        Padding(
                          padding: const EdgeInsets.all(AppSpacing.sm),
                          child: Text(
                            Directionality.of(context) == TextDirection.rtl
                                ? 'معاينة الموافقة السابقة غير قابلة للاستعادة. اطلب معاينة جديدة قبل التأكيد.'
                                : 'The earlier approval preview cannot be resumed. Request a fresh preview before confirming.',
                            style: TextStyle(color: theme.colorScheme.error),
                          ),
                        ),
                      if (message.actionPreview case final preview?)
                        _actionPreviewCard(
                          preview,
                          theme,
                          actionable: isLatest,
                        ),
                      if (message.executionReceipt case final receipt?)
                        _executionReceiptCard(receipt, theme),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  String _initials(String fullName) {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    final words = parts.where((part) => part.isNotEmpty).take(2);
    final initials = words.map((word) => word.substring(0, 1)).join();
    return initials.isEmpty ? '?' : initials;
  }

  Widget _taskProgressCard(
    AdminAssistantTaskProgress progress,
    ThemeData theme,
  ) {
    final arabic = Directionality.of(context) == TextDirection.rtl;
    final heading = arabic
        ? 'تقدّم أبلغ عنه المساعد'
        : 'Assistant-reported progress';
    final toolLabels = arabic
        ? const <String, String>{
            'search_orders': 'البحث في الطلبات',
            'search_customers': 'البحث عن العملاء',
            'get_customer_orders': 'قراءة طلبات العميل',
            'get_customer_metrics': 'مؤشرات نشاط العملاء',
            'get_order_metrics': 'مؤشرات الطلبات',
            'get_product_performance': 'أداء المنتجات والمبيعات',
            'get_product_stock': 'مخزون المنتجات بالفرع',
            'get_product_options': 'خيارات ومعدّلات المنتج',
            'get_payment_metrics': 'مؤشرات المدفوعات',
            'get_dining_summary': 'ملخص الحجوزات والطاولات',
            'get_kitchen_metrics': 'مؤشرات طابور المطبخ',
            'get_kitchen_board': 'لوحة طلبات المطبخ',
            'list_kitchen_branches': 'فروع المطبخ المسموح بها',
            'get_review_metrics': 'مؤشرات تقييمات المنتجات',
            'get_product_review_performance': 'أداء التقييمات حسب المنتج',
            'provider_unavailable': 'توقف مزوّد النموذج',
            'tool_call_limit': 'بلوغ حد العمليات',
            'agent_iteration_limit': 'بلوغ حد جولات التخطيط',
            'get_coupon_report': 'تقرير الكوبونات',
            'get_loyalty_overview': 'ملخص برنامج الولاء',
            'get_abandoned_cart_metrics': 'مؤشرات السلال المتروكة',
            'get_subscription_metrics': 'مؤشرات الاشتراكات',
            'get_hr_workforce_summary': 'ملخص القوى العاملة',
            'get_marketing_campaign_metrics': 'مؤشرات الحملات التسويقية',
            'get_notification_metrics': 'مؤشرات الإشعارات',
            'get_financial_reconciliation': 'المطابقة المالية',
            'search_banners': 'البحث في البنرات',
            'search_audience_segments': 'البحث في شرائح الجمهور',
            'list_managed_settings_branches': 'الفروع المسموح بإدارتها',
            'get_branch_pickup_schedule': 'جدول استلام الطلبات',
            'get_inventory_metrics': 'مؤشرات المخزون',
            'search_inventory_materials': 'البحث في مواد المخزون',
            'get_inventory_movement_metrics': 'حركة المخزون',
            'search_catalog': 'البحث في المنتجات والتصنيفات',
            'search_categories': 'البحث في التصنيفات',
            'prepare_order_action': 'تجهيز معاينة الطلب',
            'prepare_product_creation': 'تجهيز معاينة المنتج',
            'prepare_product_update': 'تجهيز تعديل المنتج',
            'prepare_category_creation': 'تجهيز التصنيف',
            'prepare_category_update': 'معاينة تعديل التصنيف',
            'prepare_category_state': 'معاينة حالة التصنيف',
            'prepare_branch_discount': 'معاينة خصم الفرع',
            'prepare_branch_availability': 'معاينة إتاحة المنتج بالفرع',
            'prepare_kitchen_ticket_status': 'معاينة حالة تذكرة المطبخ',
            'prepare_branch_product_price': 'معاينة سعر المنتج بالفرع',
            'prepare_option_price_override': 'معاينة سعر خيار لهذا المنتج',
          }
        : const <String, String>{
            'search_orders': 'Search orders',
            'search_customers': 'Search customers',
            'get_customer_orders': 'Read customer orders',
            'get_customer_metrics': 'Customer activity metrics',
            'get_order_metrics': 'Order metrics',
            'get_product_performance': 'Product sales performance',
            'get_product_stock': 'Product stock by branch',
            'get_product_options': 'Product options and modifiers',
            'get_payment_metrics': 'Payment metrics',
            'get_dining_summary': 'Dining and reservation summary',
            'get_kitchen_metrics': 'Kitchen queue metrics',
            'get_kitchen_board': 'Kitchen order board',
            'list_kitchen_branches': 'Available kitchen branches',
            'get_review_metrics': 'Product review metrics',
            'get_product_review_performance': 'Reviews by product',
            'provider_unavailable': 'Model provider stopped',
            'tool_call_limit': 'Operation limit reached',
            'agent_iteration_limit': 'Planning round limit reached',
            'get_coupon_report': 'Coupon report',
            'get_loyalty_overview': 'Loyalty program overview',
            'get_abandoned_cart_metrics': 'Abandoned cart metrics',
            'get_subscription_metrics': 'Subscription health metrics',
            'get_hr_workforce_summary': 'Workforce summary',
            'get_marketing_campaign_metrics': 'Marketing campaign metrics',
            'get_notification_metrics': 'Notification metrics',
            'get_financial_reconciliation': 'Financial reconciliation',
            'search_banners': 'Search banners',
            'search_audience_segments': 'Search audience segments',
            'list_managed_settings_branches': 'Managed settings branches',
            'get_branch_pickup_schedule': 'Pickup schedule',
            'get_inventory_metrics': 'Inventory metrics',
            'search_inventory_materials': 'Search inventory materials',
            'get_inventory_movement_metrics': 'Inventory movement metrics',
            'search_catalog': 'Search products and categories',
            'search_categories': 'Search categories',
            'prepare_order_action': 'Prepare order preview',
            'prepare_product_creation': 'Prepare product preview',
            'prepare_product_update': 'Prepare product update',
            'prepare_category_creation': 'Prepare category preview',
            'prepare_category_update': 'Preview category update',
            'prepare_category_state': 'Preview category status',
            'prepare_branch_discount': 'Preview branch discount',
            'prepare_branch_availability': 'Preview branch availability',
            'prepare_kitchen_ticket_status': 'Preview kitchen ticket status',
            'prepare_branch_product_price': 'Preview branch product price',
            'prepare_option_price_override':
                'Preview modifier price for this product',
          };
    return Container(
      margin: const EdgeInsetsDirectional.only(
        start: 40,
        bottom: AppSpacing.sm,
      ),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        border: Border.all(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                progress.state == 'blocked'
                    ? Icons.error_outline
                    : progress.state == 'pending_confirmation'
                    ? Icons.pending_outlined
                    : Icons.task_alt,
                size: 17,
                color: progress.state == 'blocked'
                    ? theme.colorScheme.error
                    : theme.colorScheme.primary,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  heading,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: AppFontWeights.bold,
                  ),
                ),
              ),
              if (progress.iterations > 0)
                Text(
                  arabic
                      ? '${progress.iterations} جولات'
                      : '${progress.iterations} rounds',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
          if (progress.executions.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            for (final step in progress.executions)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Icon(
                      step.succeeded
                          ? Icons.check_circle_outline
                          : Icons.cancel_outlined,
                      size: 15,
                      color: step.succeeded
                          ? theme.colorScheme.primary
                          : theme.colorScheme.error,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        toolLabels[step.tool] ?? step.tool,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: AppSpacing.xs),
          Text(
            arabic
                ? 'هذا وصف لمسار المساعد، ولا يثبت وحده تنفيذ عملية محفوظة.'
                : 'This is the assistant task trace. It does not by itself prove a saved business operation.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (progress.taskId case final taskId?) ...[
            const SizedBox(height: AppSpacing.xs),
            SelectableText(
              arabic
                  ? 'مسار محادثة محفوظ · ليس إثبات تنفيذ · $taskId'
                  : 'Saved conversation trace · not execution proof · $taskId',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton.icon(
              key: const ValueKey('admin_assistant_task_details'),
              onPressed: () =>
                  _showTaskInspector(progress, toolLabels, theme, arabic),
              icon: const Icon(Icons.open_in_new, size: 16),
              label: Text(arabic ? 'تفاصيل المهمة' : 'Task details'),
            ),
          ),
          if (progress.results.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            for (final result in progress.results)
              _structuredResultCard(result, toolLabels, theme, arabic),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Wrap(
                spacing: AppSpacing.xs,
                children: [
                  TextButton.icon(
                    onPressed: () => _exportTaskReport(progress, arabic),
                    icon: const Icon(Icons.download_outlined, size: 17),
                    label: Text(arabic ? 'تصدير Excel' : 'Export Excel'),
                  ),
                  TextButton.icon(
                    onPressed: () =>
                        _exportTaskReport(progress, arabic, format: 'csv'),
                    icon: const Icon(Icons.table_view_outlined, size: 17),
                    label: const Text('CSV'),
                  ),
                  TextButton.icon(
                    onPressed: () =>
                        _exportTaskReport(progress, arabic, format: 'pdf'),
                    icon: const Icon(Icons.picture_as_pdf_outlined, size: 17),
                    label: const Text('PDF'),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _showTaskInspector(
    AdminAssistantTaskProgress progress,
    Map<String, String> toolLabels,
    ThemeData theme,
    bool arabic,
  ) => showDialog<void>(
    context: context,
    builder: (dialogContext) {
      final stateLabel = switch (progress.state) {
        'completed' => arabic ? 'مكتملة' : 'Completed',
        'partially_completed' =>
          arabic ? 'مكتملة جزئيًا' : 'Partially completed',
        'blocked' => arabic ? 'متعذرة' : 'Blocked',
        'pending_confirmation' =>
          arabic ? 'بانتظار الموافقة' : 'Awaiting approval',
        _ => arabic ? 'قيد المراجعة' : 'In progress',
      };
      final reasonLabel = switch (progress.recoveryReason) {
        'provider_rate_limited' =>
          arabic ? 'حدّ المزوّد عدد الطلبات' : 'Provider rate limit',
        'provider_timeout' =>
          arabic ? 'انتهت مهلة المزوّد' : 'Provider timed out',
        'provider_network_error' =>
          arabic ? 'تعذر الاتصال بالمزوّد' : 'Provider network error',
        'invalid_provider_response' =>
          arabic ? 'استجابة النموذج غير صالحة' : 'Invalid model response',
        'invalid_provider_tool_call' =>
          arabic ? 'طلب العملية غير صالح' : 'Invalid tool request',
        'invalid_structured_plan' =>
          arabic ? 'خطة التنفيذ غير صالحة' : 'Invalid task plan',
        'structured_plan_empty' =>
          arabic ? 'لم تتضمن الخطة خطوات' : 'The plan had no steps',
        'model_omitted_tool_call' =>
          arabic ? 'لم يحدد النموذج عملية' : 'Model omitted an operation',
        'deterministic_recovery_unclassified' =>
          arabic ? 'تم استخدام استرداد محدود' : 'Bounded recovery was used',
        _ => null,
      };
      final sourceLabels = arabic
          ? const <String, String>{
              'native_tool_call': 'استدعاء أداة من النموذج',
              'structured_model': 'خطة منظّمة من النموذج',
              'deterministic_recovery': 'استرداد محدد مسبقًا',
            }
          : const <String, String>{
              'native_tool_call': 'Model tool call',
              'structured_model': 'Structured model plan',
              'deterministic_recovery': 'Deterministic recovery',
            };
      return AlertDialog(
        key: const ValueKey('admin_assistant_task_inspector'),
        title: Text(arabic ? 'تفاصيل المهمة' : 'Task details'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560, maxHeight: 560),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    progress.state == 'blocked'
                        ? Icons.error_outline
                        : progress.state == 'pending_confirmation'
                        ? Icons.pending_outlined
                        : Icons.task_alt,
                    color: progress.state == 'blocked'
                        ? theme.colorScheme.error
                        : theme.colorScheme.primary,
                  ),
                  title: Text(arabic ? 'الحالة' : 'Status'),
                  subtitle: Text(stateLabel),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.loop),
                  title: Text(arabic ? 'جولات التخطيط' : 'Planning rounds'),
                  subtitle: Text('${progress.iterations}'),
                ),
                if (progress.taskId case final taskId?)
                  SelectableText(
                    arabic
                        ? 'أثر محادثة من العميل، وليس إثبات تنفيذ: $taskId'
                        : 'Client conversation trace, not execution proof: $taskId',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                if (progress.retryAfterSeconds case final seconds?)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.sm),
                    child: Text(
                      arabic
                          ? 'مدة إعادة المحاولة المقترحة: $seconds ثانية'
                          : 'Suggested retry delay: $seconds seconds',
                    ),
                  ),
                if (reasonLabel != null)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.sm),
                    child: Text(
                      '${arabic ? 'سبب الاسترداد' : 'Recovery reason'}: $reasonLabel',
                    ),
                  ),
                if (progress.planningSources.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    arabic ? 'مصادر التخطيط' : 'Planning sources',
                    style: theme.textTheme.titleSmall,
                  ),
                  for (final source in progress.planningSources)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.account_tree_outlined),
                      title: Text(sourceLabels[source] ?? source),
                    ),
                ],
                const SizedBox(height: AppSpacing.md),
                Text(
                  arabic ? 'خطوات العمليات' : 'Operation steps',
                  style: theme.textTheme.titleSmall,
                ),
                if (progress.executions.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xs),
                    child: Text(
                      arabic ? 'لا توجد خطوات مسجلة.' : 'No steps recorded.',
                    ),
                  )
                else
                  for (final (index, step) in progress.executions.indexed)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        step.succeeded
                            ? Icons.check_circle_outline
                            : Icons.cancel_outlined,
                        color: step.succeeded
                            ? theme.colorScheme.primary
                            : theme.colorScheme.error,
                      ),
                      title: Text(
                        toolLabels[step.tool] ?? step.tool,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '${arabic ? 'الخطوة' : 'Step'} ${index + 1} · '
                        '${step.succeeded ? (arabic ? 'نجحت' : 'Succeeded') : (arabic ? 'لم تنجح' : 'Did not succeed')}',
                      ),
                    ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  arabic
                      ? 'بطاقات النتائج: ${progress.results.length}'
                      : 'Result cards: ${progress.results.length}',
                  style: theme.textTheme.titleSmall,
                ),
                for (final result in progress.results)
                  _structuredResultCard(result, toolLabels, theme, arabic),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(arabic ? 'إغلاق' : 'Close'),
          ),
        ],
      );
    },
  );

  Widget _authoritativeExecutionTasksCard(
    List<Map<String, dynamic>> tasks,
    ThemeData theme,
    bool arabic,
  ) => ExpansionTile(
    key: const ValueKey('admin_assistant_authoritative_tasks'),
    leading: const Icon(Icons.verified_user_outlined),
    title: Text(
      arabic ? 'حالة التنفيذ المحفوظة على الخادم' : 'Server execution state',
    ),
    subtitle: Text(
      arabic
          ? 'مصدر مستقل عن آثار المحادثة'
          : 'Separate from conversation traces',
    ),
    children: [
      for (final task in tasks)
        _authoritativeExecutionTaskTile(task, theme, arabic),
    ],
  );

  Widget _authoritativeAgentTaskRunsCard(
    List<Map<String, dynamic>> tasks,
    ThemeData theme,
    bool arabic,
  ) => ExpansionTile(
    key: const ValueKey('admin_assistant_server_agent_task_runs'),
    leading: const Icon(Icons.account_tree_outlined),
    title: Text(
      arabic ? 'خطة التنفيذ ونقاط حفظ الخادم' : 'Server plan checkpoints',
    ),
    subtitle: Text(
      arabic
          ? 'الخطوات والنتيجة التي حفظها الخادم'
          : 'Server checkpointed steps and answer',
    ),
    children: [
      for (final task in tasks)
        _authoritativeAgentTaskRunTile(task, theme, arabic),
    ],
  );

  Widget _authoritativeAgentTaskRunTile(
    Map<String, dynamic> task,
    ThemeData theme,
    bool arabic,
  ) {
    final taskId = task['task_id'] as String;
    final state = '${task['state'] ?? 'unknown'}';
    final steps = (task['steps'] as List? ?? const [])
        .whereType<Map>()
        .map(Map<String, dynamic>.from)
        .toList(growable: false);
    final resultCards = (task['result_cards'] as List? ?? const [])
        .whereType<Map>()
        .map(Map<String, dynamic>.from)
        .toList(growable: false);
    final canCancel = state == 'running' || state == 'pending_confirmation';
    final canResume =
        state != 'cancelled' &&
        task['request_message_ordinal'] is int &&
        steps.isNotEmpty &&
        steps.every((step) => step['risk'] == 'read_only') &&
        steps.any(
          (step) => const {
            'planned',
            'running',
            'failed',
            'blocked',
          }.contains(step['state']),
        );
    String stateLabel(String value) => switch (value) {
      'running' => arabic ? 'جارٍ التنفيذ' : 'Running',
      'pending_confirmation' =>
        arabic ? 'بانتظار تأكيد صريح' : 'Awaiting explicit confirmation',
      'completed' => arabic ? 'مكتمل' : 'Completed',
      'partially_completed' => arabic ? 'مكتمل جزئيًا' : 'Partially completed',
      'blocked' => arabic ? 'متعذر' : 'Blocked',
      'cancelled' => arabic ? 'ملغى' : 'Cancelled',
      _ => arabic ? 'غير معروف' : 'Unknown',
    };

    return ExpansionTile(
      key: ValueKey('admin_assistant_server_agent_run_$taskId'),
      title: Text(
        '${stateLabel(state)} · ${steps.length} ${arabic ? 'خطوات' : 'steps'}',
      ),
      subtitle: SelectableText('Task ID: $taskId'),
      children: [
        if (task['result_text'] is String &&
            (task['result_text'] as String).trim().isNotEmpty)
          Padding(
            padding: const EdgeInsetsDirectional.only(
              start: AppSpacing.md,
              end: AppSpacing.md,
              top: AppSpacing.sm,
            ),
            child: SelectableText(task['result_text'] as String),
          ),
        for (final card in resultCards)
          ListTile(
            dense: true,
            leading: const Icon(Icons.insights_outlined),
            title: Text('${card['tool'] ?? (arabic ? 'نتيجة' : 'Result')}'),
            subtitle: SelectableText('${card['result'] ?? ''}'),
          ),
        for (final step in steps)
          ListTile(
            dense: true,
            leading: Icon(
              step['receipt_verified'] == true
                  ? Icons.verified_outlined
                  : Icons.task_alt_outlined,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            title: Text(
              '${step['tool'] ?? 'tool'} · ${stateLabel('${step['state'] ?? 'unknown'}')}',
            ),
            subtitle: Text(
              step['receipt_verified'] == true
                  ? (arabic
                        ? 'تحقق إيصال العملية من قاعدة البيانات'
                        : 'Database execution receipt verified')
                  : step['risk'] == 'write_preview' &&
                        step['state'] == 'pending_confirmation'
                  ? (arabic
                        ? 'لم تنفذ العملية حتى الآن'
                        : 'The business operation has not run yet')
                  : (arabic
                        ? 'نقطة حفظ خادمية'
                        : 'Server execution checkpoint'),
            ),
          ),
        if (canCancel)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(
                end: AppSpacing.md,
                bottom: AppSpacing.sm,
              ),
              child: TextButton.icon(
                key: ValueKey('admin_assistant_cancel_agent_run_$taskId'),
                onPressed: () async {
                  final cubit = context.read<AdminAssistantCubit>();
                  final success = await cubit.cancelAuthoritativeAgentTaskRun(
                    taskId,
                  );
                  if (!mounted || success) return;
                  final isRtl = Directionality.of(context) == TextDirection.rtl;
                  ScaffoldMessenger.of(context).showAppToast(
                    SnackBar(
                      content: Text(
                        isRtl
                            ? 'لا يمكن إلغاء الخطوة أثناء تنفيذها أو قبل التحقق من إيصال العملية.'
                            : 'The plan cannot be cancelled while a step is active or a receipt needs verification.',
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.cancel_outlined),
                label: Text(arabic ? 'إلغاء الخطة' : 'Cancel plan'),
              ),
            ),
          ),
        if (canResume)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(
                end: AppSpacing.md,
                bottom: AppSpacing.sm,
              ),
              child: TextButton.icon(
                key: ValueKey('admin_assistant_resume_agent_run_$taskId'),
                onPressed: () async {
                  final cubit = context.read<AdminAssistantCubit>();
                  final success = await cubit.resumeAuthoritativeAgentTaskRun(
                    task,
                  );
                  if (!mounted || success) return;
                  final isRtl = Directionality.of(context) == TextDirection.rtl;
                  ScaffoldMessenger.of(context).showAppToast(
                    SnackBar(
                      content: Text(
                        isRtl
                            ? 'تعذّر استئناف الخطة المحفوظة؛ تحقّق من صلاحية الرسالة وحالة الخطوات.'
                            : 'The saved plan could not resume. Check the saved request and step state.',
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.play_arrow_outlined),
                label: Text(
                  arabic ? 'استئناف خطوات القراءة' : 'Resume read steps',
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _authoritativeExecutionTaskTile(
    Map<String, dynamic> task,
    ThemeData theme,
    bool arabic,
  ) {
    final taskId = task['task_id'] as String;
    final state = '${task['state'] ?? 'unknown'}';
    final receiptVerified = task['receipt_verified'] == true;
    final sourceConsumed = task['source_consumed'] == true;
    final stateLabel = switch (state) {
      'pending_confirmation' when sourceConsumed =>
        arabic
            ? 'سُجل التأكيد · يجري التحقق من الإيصال'
            : 'Confirmation recorded · verifying the receipt',
      'pending_confirmation' =>
        arabic
            ? 'بانتظار التأكيد · لم يُنفذ بعد'
            : 'Awaiting confirmation · not executed',
      'completed' when receiptVerified =>
        arabic
            ? 'مكتمل · تحقق إيصال العملية'
            : 'Completed · execution receipt verified',
      'completed' =>
        arabic
            ? 'مكتمل دون إيصال متاح'
            : 'Completed without an available receipt',
      'cancelled' => arabic ? 'ملغى' : 'Cancelled',
      'expired' => arabic ? 'منتهي الصلاحية' : 'Expired',
      'partially_completed' => arabic ? 'مكتمل جزئيًا' : 'Partially completed',
      'blocked' => arabic ? 'متعذر' : 'Blocked',
      _ => arabic ? 'غير معروف' : 'Unknown',
    };
    final operation = '${task['source_operation'] ?? ''}';
    return ListTile(
      key: ValueKey('admin_assistant_server_task_$taskId'),
      leading: Icon(
        receiptVerified ? Icons.verified_outlined : Icons.task_alt_outlined,
        color: receiptVerified
            ? theme.colorScheme.primary
            : theme.colorScheme.onSurfaceVariant,
      ),
      title: Text(operation),
      subtitle: SelectableText('$stateLabel\nTask ID: $taskId'),
      isThreeLine: true,
      trailing: state == 'pending_confirmation'
          ? TextButton(
              key: ValueKey(
                sourceConsumed
                    ? 'admin_assistant_recover_server_task_$taskId'
                    : 'admin_assistant_cancel_server_task_$taskId',
              ),
              onPressed: () async {
                final cubit = context.read<AdminAssistantCubit>();
                final success = sourceConsumed
                    ? await cubit.retryAuthoritativeTaskRecovery(taskId)
                    : await cubit.cancelAuthoritativeExecutionTask(taskId);
                if (!mounted || success) return;
                final isRtl = Directionality.of(context) == TextDirection.rtl;
                ScaffoldMessenger.of(context).showAppToast(
                  SnackBar(
                    content: Text(
                      isRtl
                          ? 'تعذّر تحديث حالة المهمة على الخادم.'
                          : 'The server could not update this task state.',
                    ),
                  ),
                );
              },
              child: Text(
                sourceConsumed
                    ? (arabic ? 'تحقق مجددًا' : 'Verify again')
                    : (arabic ? 'إلغاء' : 'Cancel'),
              ),
            )
          : null,
    );
  }

  Widget _executionReceiptCard(Map<String, dynamic> receipt, ThemeData theme) {
    final arabic = Directionality.of(context) == TextDirection.rtl;
    final saved = receipt['id'] is String;
    final operation = '${receipt['operation'] ?? ''}';
    final labels = arabic
        ? const <String, String>{
            'order_status': 'حالة الطلب',
            'campaign_draft': 'مسودة حملة',
            'branch_discount': 'خصم الفرع',
            'branch_availability': 'توفر المنتج في الفرع',
            'kitchen_ticket_status': 'حالة تذكرة المطبخ',
            'branch_price': 'سعر المنتج في الفرع',
            'option_price_override': 'سعر خيار المنتج',
            'category_state': 'حالة التصنيف',
            'category_creation': 'إنشاء تصنيف',
            'category_update': 'تحديث تصنيف',
            'banner_state': 'حالة البنر',
            'delivery_zone_update': 'منطقة التوصيل',
            'coupon_draft': 'مسودة كوبون',
            'coupon_state': 'حالة الكوبون',
            'product_creation': 'إنشاء منتج',
            'product_update': 'تحديث منتج',
          }
        : const <String, String>{
            'order_status': 'Order status',
            'campaign_draft': 'Campaign draft',
            'branch_discount': 'Branch discount',
            'branch_availability': 'Branch availability',
            'kitchen_ticket_status': 'Kitchen ticket status',
            'branch_price': 'Branch price',
            'option_price_override': 'Product option price',
            'category_state': 'Category state',
            'category_creation': 'Category creation',
            'category_update': 'Category update',
            'banner_state': 'Banner state',
            'delivery_zone_update': 'Delivery zone update',
            'coupon_draft': 'Coupon draft',
            'coupon_state': 'Coupon state',
            'product_creation': 'Product creation',
            'product_update': 'Product update',
          };
    return Card(
      color: theme.colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              saved
                  ? (arabic ? 'إيصال تنفيذ محفوظ' : 'Saved execution receipt')
                  : (arabic
                        ? 'تحقق في هذه الجلسة'
                        : 'Verified in this session'),
            ),
            Text('${labels[operation] ?? operation}: ${receipt['record']}'),
            Text('${arabic ? 'الحالة' : 'Status'}: ${receipt['status']}'),
            if (receipt['task_id'] case final String taskId)
              SelectableText('${arabic ? 'معرّف المهمة' : 'Task ID'}: $taskId'),
            if (!saved)
              Text(
                arabic
                    ? 'لم يُحفظ هذا الإيصال في سجل المحادثة. راجع السجل الأصلي عند استئناف العمل.'
                    : 'This receipt was not saved to conversation history. Check the source record after reconnecting.',
              ),
            if (!saved &&
                (receipt['source_preview_id'] is String ||
                    receipt['source_approval_token'] is String))
              TextButton.icon(
                onPressed: () async {
                  final stored = await context
                      .read<AdminAssistantCubit>()
                      .retryExecutionReceipt(receipt);
                  if (!stored && mounted) {
                    ScaffoldMessenger.of(context).showAppToast(
                      SnackBar(
                        content: Text(
                          arabic
                              ? 'تعذر حفظ الإيصال الآن. أعد المحاولة بعد استعادة الاتصال.'
                              : 'The receipt could not be saved. Retry after reconnecting.',
                        ),
                      ),
                    );
                  }
                },
                icon: const Icon(AppIcons.refresh, size: 16),
                label: Text(
                  arabic ? 'إعادة حفظ الإيصال' : 'Retry saving receipt',
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _exportTaskReport(
    AdminAssistantTaskProgress progress,
    bool arabic, {
    String format = 'excel',
  }) async {
    try {
      final cards = [
        for (final result in progress.results)
          {
            'tool': result.tool,
            'component': result.component,
            'data': result.data,
          },
      ];
      final saved = switch (format) {
        'csv' => await AdminAssistantReportExporter.saveCsv(cards),
        'pdf' => await AdminAssistantReportExporter.savePdf(cards),
        _ => await AdminAssistantReportExporter.save(cards),
      };
      if (!mounted || !saved) return;
      ScaffoldMessenger.of(context).showAppToast(
        SnackBar(content: Text(arabic ? 'تم حفظ التقرير' : 'Report saved')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showAppToast(
        SnackBar(
          content: Text(arabic ? 'تعذر حفظ التقرير' : 'Could not save report'),
        ),
      );
    }
  }

  Widget _structuredResultCard(
    AdminAssistantResultCard result,
    Map<String, String> toolLabels,
    ThemeData theme,
    bool arabic,
  ) {
    final metrics = result.data['metrics'];
    final metricMap = metrics is Map ? metrics : const <String, dynamic>{};
    final rowData = <Map<String, dynamic>>[];
    void addRows(Object? value) {
      if (value is List) {
        rowData.addAll(
          value.whereType<Map>().map(Map<String, dynamic>.from).take(8),
        );
      }
    }

    addRows(result.data['rows']);
    addRows(result.data['products']);
    addRows(result.data['categories']);
    addRows(result.data['totals_by_currency']);
    final fieldLabels = arabic
        ? const <String, String>{
            'orders': 'الطلبات',
            'active_customers': 'العملاء النشطون',
            'repeat_customers': 'العملاء المتكررون',
            'spend': 'الإنفاق',
            'comparison_active_customers': 'النشطون في الفترة السابقة',
            'comparison_repeat_customers': 'المتكررون في الفترة السابقة',
            'comparison_orders': 'الطلبات في الفترة السابقة',
            'current_spend': 'الإنفاق في الفترة الحالية',
            'comparison_spend': 'الإنفاق في الفترة السابقة',
            'cancelled_orders': 'الطلبات الملغاة',
            'completed_orders': 'الطلبات المكتملة',
            'average_completed_minutes': 'متوسط مدة الطلب (دقيقة)',
            'transactions': 'المعاملات',
            'tables': 'الطاولات',
            'available': 'متاحة',
            'occupied': 'مشغولة',
            'reserved': 'محجوزة',
            'reservations_today': 'حجوزات اليوم',
            'upcoming': 'الحجوزات القادمة',
            'members': 'أعضاء الولاء',
            'members_with_points': 'أعضاء لديهم نقاط',
            'points_outstanding': 'النقاط الحالية',
            'points_earned': 'النقاط المكتسبة',
            'points_redeemed': 'النقاط المستبدلة',
            'redemptions': 'عمليات الاستبدال',
            'active_rewards': 'المكافآت النشطة',
            'total_rewards': 'إجمالي المكافآت',
            'out_of_stock_rewards': 'مكافآت نفد مخزونها',
            'rule_active': 'برنامج الولاء نشط',
            'eligible_carts': 'السلال المؤهلة',
            'stale_carts': 'السلال المتروكة حسب المدة',
            'min_age_hours': 'المدة بالساعات',
            'active': 'النشطة',
            'expiring_30_days': 'تنتهي خلال 30 يومًا',
            'expired': 'المنتهية',
            'cancelled': 'الملغاة',
            'pending_payment': 'بانتظار الدفع',
            'auto_renew_active': 'التجديد التلقائي النشط',
            'created_30_days': 'أُنشئت خلال 30 يومًا',
            'unused_cups_active': 'أكواب غير مستخدمة بالاشتراكات النشطة',
            'campaigns_total': 'إجمالي الحملات',
            'draft': 'مسودات',
            'pending_review': 'بانتظار المراجعة',
            'approved': 'معتمدة',
            'scheduled': 'مجدولة',
            'processing': 'قيد الإرسال',
            'completed': 'مكتملة',
            'failed': 'فشلت',
            'channel': 'القناة',
            'purpose': 'الغرض',
            'recipient_total': 'إجمالي المستلمين',
            'sent_total': 'تم الإرسال',
            'failed_total': 'فشل الإرسال',
            'failed_delivery_total': 'إجمالي فشل التسليم',
            'unknown_delivery_total': 'نتيجة تسليم غير معروفة',
            'unknown_total': 'نتيجة غير معروفة',
            'total': 'الإجمالي',
            'probation': 'فترة التجربة',
            'on_leave': 'في إجازة',
            'terminated': 'انتهت خدماتهم',
            'unread': 'غير المقروءة',
            'today': 'اليوم',
            'this_month': 'هذا الشهر',
            'admin_sent': 'أرسلها المسؤولون',
            'admin_sent_month': 'إشعارات المسؤولين هذا الشهر',
            'campaigns': 'الحملات',
            'order_status': 'حالة الطلب',
            'promo': 'ترويجية',
            'system': 'النظام',
            'loyalty': 'الولاء',
            'subscription': 'الاشتراكات',
            'customers_total': 'إجمالي العملاء',
            'push_enabled_customers': 'العملاء المفعّل لديهم الدفع',
            'reachable_customers': 'عملاء يمكن الوصول إليهم',
            'devices_total': 'الأجهزة المسجلة',
            'push_sent_30d': 'تم تسليمها خلال 30 يومًا',
            'push_failed_30d': 'فشلت خلال 30 يومًا',
            'push_skipped_30d': 'تم تجاوزها خلال 30 يومًا',
            'push_invalid_token_30d': 'رموز غير صالحة خلال 30 يومًا',
            'push_success_rate': 'نسبة نجاح الإرسال ٪',
            'paid_count': 'الطلبات المدفوعة',
            'paid_total': 'إجمالي المدفوعات',
            'missing_invoice_count': 'طلبات بلا فاتورة',
            'invoice_not_ready_count': 'فواتير غير جاهزة',
            'invoice_failed_count': 'فواتير فاشلة',
            'payment_invoice_mismatch_count': 'اختلافات الدفع والفواتير',
            'net_taxable_sales': 'صافي المبيعات الخاضعة',
            'net_vat': 'صافي ضريبة القيمة المضافة',
            'refund_confirmed_amount': 'المبالغ المستردة المؤكدة',
            'title_ar': 'العنوان بالعربية',
            'title_en': 'العنوان بالإنجليزية',
            'display_location': 'موضع العرض',
            'target_type': 'نوع الرابط',
            'is_published': 'منشور',
            'linked_product_count': 'المنتجات المرتبطة',
            'linked_category_count': 'التصنيفات المرتبطة',
            'out': 'نفد المخزون',
            'low': 'مخزون منخفض',
            'stock_value': 'قيمة المخزون',
            'branches': 'الفروع',
            'receipts': 'استلامات',
            'issues': 'صرف',
            'waste': 'هالك',
            'counts': 'جرد',
            'received_value': 'قيمة الاستلامات',
            'issued_value': 'قيمة الصرف',
            'waste_value': 'قيمة الهالك',
            'code': 'الرمز',
            'order_number': 'رقم الطلب',
            'status': 'الحالة',
            'payment_status': 'حالة الدفع',
            'grand_total': 'الإجمالي',
            'currency_code': 'العملة',
            'placed_at': 'التاريخ',
            'branch_name_ar': 'الفرع',
            'branch_name_en': 'الفرع',
            'name_ar': 'الاسم',
            'name_en': 'الاسم',
            'full_name': 'العميل',
            'orders_count': 'عدد الطلبات',
            'total_spent': 'إجمالي الإنفاق',
            'category': 'التصنيف',
            'unit': 'الوحدة',
            'unit_cost': 'تكلفة الوحدة',
            'quantity_on_hand': 'الكمية المتاحة',
            'discount_given': 'إجمالي الخصم',
            'redemptions_count': 'مرات الاستخدام',
            'unique_customers': 'عملاء مختلفون',
            'base_price': 'السعر',
            'price_delta': 'فرق السعر',
            'option_group_ar': 'مجموعة الخيارات',
            'option_group_en': 'Option group',
            'selection_type': 'نوع الاختيار',
            'is_required': 'مطلوب',
            'is_default': 'افتراضي',
            'is_price_override': 'سعر خاص بهذا المنتج',
            'group_count': 'عدد مجموعات الخيارات',
            'value_count': 'عدد الاختيارات',
            'product_name_ar': 'المنتج',
            'product_name_en': 'Product',
            'truncated': 'النتيجة محدودة',
            'units_sold': 'الوحدات المباعة',
            'line_sales': 'مبيعات الأصناف',
            'product_rows': 'عدد المنتجات',
            'tracked': 'له مخزون متابع',
            'stock_basis': 'يشمل مجموع الخيارات',
            'quantity_reserved': 'الكمية المحجوزة',
            'available_quantity': 'المتاح للبيع',
            'reorder_level': 'حد إعادة الطلب',
            'is_active': 'مفعّل',
          }
        : const <String, String>{
            'orders': 'Orders',
            'active_customers': 'Active customers',
            'repeat_customers': 'Repeat customers',
            'spend': 'Spend',
            'comparison_active_customers': 'Active customers (previous period)',
            'comparison_repeat_customers': 'Repeat customers (previous period)',
            'comparison_orders': 'Orders (previous period)',
            'current_spend': 'Spend (current period)',
            'comparison_spend': 'Spend (previous period)',
            'cancelled_orders': 'Cancelled orders',
            'completed_orders': 'Completed orders',
            'average_completed_minutes': 'Average duration (minutes)',
            'transactions': 'Transactions',
            'tables': 'Tables',
            'available': 'Available',
            'occupied': 'Occupied',
            'reserved': 'Reserved',
            'reservations_today': 'Reservations today',
            'upcoming': 'Upcoming reservations',
            'members': 'Loyalty members',
            'members_with_points': 'Members with points',
            'points_outstanding': 'Outstanding points',
            'points_earned': 'Points earned',
            'points_redeemed': 'Points redeemed',
            'redemptions': 'Redemptions',
            'active_rewards': 'Active rewards',
            'total_rewards': 'Total rewards',
            'out_of_stock_rewards': 'Rewards out of stock',
            'rule_active': 'Loyalty program active',
            'eligible_carts': 'Eligible carts',
            'stale_carts': 'Stale carts',
            'min_age_hours': 'Age threshold (hours)',
            'active': 'Active',
            'expiring_30_days': 'Expiring within 30 days',
            'expired': 'Expired',
            'cancelled': 'Cancelled',
            'pending_payment': 'Pending payment',
            'auto_renew_active': 'Active auto-renewals',
            'created_30_days': 'Created in the last 30 days',
            'unused_cups_active': 'Unused cups in active subscriptions',
            'campaigns_total': 'Total campaigns',
            'draft': 'Drafts',
            'pending_review': 'Pending review',
            'approved': 'Approved',
            'scheduled': 'Scheduled',
            'processing': 'Sending',
            'completed': 'Completed',
            'failed': 'Failed',
            'channel': 'Channel',
            'purpose': 'Purpose',
            'recipient_total': 'Total recipients',
            'sent_total': 'Sent',
            'failed_total': 'Failed deliveries',
            'failed_delivery_total': 'Total failed deliveries',
            'unknown_delivery_total': 'Unknown delivery outcome',
            'unknown_total': 'Unknown outcome',
            'total': 'Total',
            'probation': 'Probation',
            'on_leave': 'On leave',
            'terminated': 'Terminated',
            'unread': 'Unread',
            'today': 'Today',
            'this_month': 'This month',
            'admin_sent': 'Admin sent',
            'admin_sent_month': 'Admin sent this month',
            'campaigns': 'Campaigns',
            'order_status': 'Order status',
            'promo': 'Promotional',
            'system': 'System',
            'loyalty': 'Loyalty',
            'subscription': 'Subscriptions',
            'customers_total': 'Total customers',
            'push_enabled_customers': 'Push enabled customers',
            'reachable_customers': 'Reachable customers',
            'devices_total': 'Registered devices',
            'push_sent_30d': 'Delivered in 30 days',
            'push_failed_30d': 'Failed in 30 days',
            'push_skipped_30d': 'Skipped in 30 days',
            'push_invalid_token_30d': 'Invalid tokens in 30 days',
            'push_success_rate': 'Push success rate %',
            'paid_count': 'Paid orders',
            'paid_total': 'Paid total',
            'missing_invoice_count': 'Orders missing invoices',
            'invoice_not_ready_count': 'Invoices not ready',
            'invoice_failed_count': 'Failed invoices',
            'payment_invoice_mismatch_count': 'Payment/invoice mismatches',
            'net_taxable_sales': 'Net taxable sales',
            'net_vat': 'Net VAT',
            'refund_confirmed_amount': 'Confirmed refunds',
            'title_ar': 'Arabic title',
            'title_en': 'English title',
            'display_location': 'Display location',
            'target_type': 'Target type',
            'is_published': 'Published',
            'linked_product_count': 'Linked products',
            'linked_category_count': 'Linked categories',
            'out': 'Out of stock',
            'low': 'Low stock',
            'stock_value': 'Stock value',
            'branches': 'Branches',
            'receipts': 'Receipts',
            'issues': 'Issues',
            'waste': 'Waste',
            'counts': 'Counts',
            'received_value': 'Received value',
            'issued_value': 'Issued value',
            'waste_value': 'Waste value',
            'code': 'Code',
            'order_number': 'Order number',
            'status': 'Status',
            'payment_status': 'Payment status',
            'grand_total': 'Total',
            'currency_code': 'Currency',
            'placed_at': 'Placed at',
            'branch_name_ar': 'Branch',
            'branch_name_en': 'Branch',
            'name_ar': 'Name',
            'name_en': 'Name',
            'full_name': 'Customer',
            'orders_count': 'Orders',
            'total_spent': 'Total spent',
            'category': 'Category',
            'unit': 'Unit',
            'unit_cost': 'Unit cost',
            'quantity_on_hand': 'Quantity on hand',
            'discount_given': 'Discount given',
            'redemptions_count': 'Redemptions',
            'unique_customers': 'Unique customers',
            'base_price': 'Price',
            'price_delta': 'Price difference',
            'option_group_ar': 'Option group',
            'option_group_en': 'Option group',
            'selection_type': 'Selection type',
            'is_required': 'Required',
            'is_default': 'Default',
            'is_price_override': 'Product specific price',
            'group_count': 'Option groups',
            'value_count': 'Option values',
            'product_name_ar': 'Product',
            'product_name_en': 'Product',
            'truncated': 'Result is limited',
            'units_sold': 'Units sold',
            'line_sales': 'Item sales',
            'product_rows': 'Products',
            'tracked': 'Stock tracked',
            'stock_basis': 'All variants combined',
            'quantity_reserved': 'Reserved quantity',
            'available_quantity': 'Available to sell',
            'reorder_level': 'Reorder level',
            'is_active': 'Active',
          };
    final scalarMetrics = metricMap.entries.where(
      (entry) =>
          entry.value is String || entry.value is num || entry.value is bool,
    );
    if (scalarMetrics.isEmpty && rowData.isEmpty) {
      return const SizedBox.shrink();
    }
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: AppSpacing.xs),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            toolLabels[result.tool] ??
                (arabic ? 'بيانات موثقة' : 'Verified data'),
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: AppFontWeights.bold,
            ),
          ),
          for (final entry in scalarMetrics.take(8))
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      fieldLabels[entry.key] ?? entry.key,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Text('${entry.value}', style: theme.textTheme.bodySmall),
                ],
              ),
            ),
          if (result.tool == 'get_product_performance' &&
              result.data['products'] is List)
            AdminAssistantProductChart(
              products: (result.data['products'] as List)
                  .whereType<Map>()
                  .map(Map<String, dynamic>.from)
                  .toList(growable: false),
              arabic: arabic,
            ),
          if (result.tool == 'get_order_metrics' && result.data['rows'] is List)
            AdminAssistantProductChart.branchOrders(
              products: (result.data['rows'] as List)
                  .whereType<Map>()
                  .map(Map<String, dynamic>.from)
                  .toList(growable: false),
              arabic: arabic,
            ),
          for (final row in rowData.take(5))
            _resultRecord(row, fieldLabels, theme),
        ],
      ),
    );
  }

  Widget _resultRecord(
    Map<String, dynamic> row,
    Map<String, String> labels,
    ThemeData theme,
  ) {
    final scalarFields = row.entries
        .where(
          (entry) =>
              entry.value is String ||
              entry.value is num ||
              entry.value is bool,
        )
        .toList(growable: false);
    if (scalarFields.isEmpty) return const SizedBox.shrink();
    const titleFields = [
      'name_ar',
      'name_en',
      'full_name',
      'order_number',
      'code',
      'sku',
      'branch_name_ar',
      'branch_name_en',
    ];
    final title = scalarFields
        .where((entry) => titleFields.contains(entry.key))
        .firstOrNull;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.xs),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (title != null)
              Text(
                '${title.value}',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: AppFontWeights.bold,
                ),
              ),
            for (final entry
                in scalarFields
                    .where((entry) => entry.key != title?.key)
                    .take(4))
              Text(
                '${labels[entry.key] ?? entry.key}: ${entry.value}',
                style: theme.textTheme.labelSmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
          ],
        ),
      ),
    );
  }

  Widget _actionPreviewCard(
    Map<String, dynamic> preview,
    ThemeData theme, {
    required bool actionable,
  }) {
    final isArabic = Directionality.of(context) == TextDirection.rtl;
    final labels = isArabic
        ? (
            'مراجعة قبل الحفظ',
            'المنتج',
            'السعر',
            'التصنيف',
            'التوفر',
            'تنتهي المعاينة',
            'تأكيد الحفظ',
            'إلغاء',
          )
        : (
            'Review before saving',
            'Product',
            'Price',
            'Category',
            'Availability',
            'Preview expires',
            'Confirm save',
            'Cancel',
          );
    Widget detail(String label, Object? value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 102,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              '$value',
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: AppFontWeights.semiBold,
              ),
            ),
          ),
        ],
      ),
    );

    return Container(
      constraints: const BoxConstraints(maxWidth: 310),
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppIcon(
                AppIcons.alert,
                size: 17,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  '${preview['title'] ?? labels.$1}',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: AppFontWeights.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          if (preview['product_name'] != null)
            detail(
              '${preview['entity_label'] ?? labels.$2}',
              preview['product_name'],
            )
          else if (preview['changes'] == null)
            detail(labels.$2, preview['name']),
          for (final row
              in (preview['changes'] as List? ?? const []).whereType<Map>())
            detail(
              '${row['label'] ?? ''}',
              row['before'] == null || row['before'].toString().isEmpty
                  ? row['after']
                  : '${row['before']} → ${row['after']}',
            ),
          detail(labels.$6, preview['expires_at']),
          const SizedBox(height: AppSpacing.sm),
          BlocBuilder<AdminAssistantCubit, AdminAssistantState>(
            // الأزرار تعمل فقط على أحدث معاينة ما دامت معلّقة فعلًا:
            // بطاقات قديمة محلولة أو مبدّلة لا تنفّذ قرارًا على غيرها.
            builder: (context, state) => Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                FilledButton.tonal(
                  key: const ValueKey('admin_assistant_confirm_action'),
                  onPressed:
                      actionable &&
                          state.hasPendingConfirmation &&
                          !state.isSending
                      ? () => _sendText(
                          isArabic ? 'أكد تنفيذ التغيير' : 'confirm change',
                        )
                      : null,
                  child: Text('${preview['confirm_label'] ?? labels.$7}'),
                ),
                TextButton(
                  key: const ValueKey('admin_assistant_cancel_action'),
                  onPressed:
                      actionable &&
                          state.hasPendingConfirmation &&
                          !state.isSending
                      ? () => _sendText(isArabic ? 'إلغاء' : 'cancel')
                      : null,
                  child: Text(labels.$8),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _messageBubble(String text, bool user, ThemeData theme) => Container(
    constraints: const BoxConstraints(maxWidth: 310),
    margin: const EdgeInsets.only(bottom: AppSpacing.sm),
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.md,
      vertical: AppSpacing.sm,
    ),
    decoration: BoxDecoration(
      color: user
          ? AppColor.adminAccent
          : theme.colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(AppRadius.lg),
    ),
    child: Text(
      text,
      style: theme.textTheme.bodyMedium?.copyWith(
        color: user ? AppColor.whiteColor : theme.colorScheme.onSurface,
        height: 1.45,
      ),
    ),
  );

  Widget _typing(ThemeData theme, Phase phase, bool isArabic) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipOval(
            child: Image.asset(
              AppImages.aiBot,
              width: 32,
              height: 32,
              fit: BoxFit.contain,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: theme.colorScheme.primary,
            ),
          ),
          if (phase != Phase.idle) ...[
            const SizedBox(width: AppSpacing.sm),
            Text(switch (phase) {
              Phase.loading =>
                isArabic ? 'تحميل النموذج المحلي' : 'Loading local model',
              Phase.running => isArabic ? 'فهم الطلب' : 'Understanding request',
              Phase.waiting =>
                isArabic ? 'قراءة بيانات مصرّح بها' : 'Reading authorized data',
              Phase.generating =>
                isArabic ? 'صياغة إجابة موثقة' : 'Preparing grounded answer',
              Phase.cancelling => isArabic ? 'جارٍ الإلغاء' : 'Cancelling',
              Phase.disposing =>
                isArabic ? 'تحرير موارد النموذج' : 'Releasing model resources',
              Phase.downloading =>
                isArabic ? 'تنزيل النموذج' : 'Downloading model',
              Phase.ready => isArabic ? 'النموذج جاهز' : 'Model ready',
              Phase.uninstalled =>
                isArabic ? 'النموذج غير مثبت' : 'Model not installed',
              Phase.error =>
                isArabic ? 'تعذر التشغيل' : 'Unable to run locally',
              Phase.idle => '',
            }, style: theme.textTheme.bodySmall),
          ],
        ],
      ),
    ),
  );

  Widget _error(ThemeData theme, AdminAssistantFailure failure) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
    child: Text(
      switch (failure) {
        AdminAssistantFailure.provider => S.adminAssistantProviderFailure,
        AdminAssistantFailure.session => S.adminAssistantSessionFailure,
        AdminAssistantFailure.none ||
        AdminAssistantFailure.network => S.adminAssistantFailure,
      },
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.error,
      ),
    ),
  );

  Widget _composer(ThemeData theme) => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              key: const ValueKey('admin_assistant_message_input'),
              controller: _input,
              minLines: 1,
              maxLines: 4,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _send(),
              decoration: InputDecoration(
                hintText: S.adminAssistantInputHint,
                filled: true,
                fillColor: theme.colorScheme.surfaceContainerHighest,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          BlocBuilder<AdminAssistantCubit, AdminAssistantState>(
            builder: (context, state) => IconButton.filled(
              key: const ValueKey('admin_assistant_send_button'),
              tooltip: S.adminAssistantSend,
              onPressed: state.isSending ? null : _send,
              icon: state.isSending
                  ? const SizedBox(
                      width: 17,
                      height: 17,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const AppIcon(
                      AppIcons.arrowUp01,
                      color: AppColor.whiteColor,
                      size: 18,
                    ),
            ),
          ),
        ],
      ),
    ),
  );
}
