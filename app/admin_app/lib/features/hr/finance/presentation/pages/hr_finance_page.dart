import 'package:admin_app/shared/widgets/admin_refresh_action.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/utils/formatters.dart';
import 'package:admin_app/features/hr/finance/domain/models/hr_finance_models.dart';
import 'package:admin_app/features/hr/finance/domain/hr_saudi_overtime_calculator.dart';
import 'package:admin_app/features/hr/finance/presentation/hr_finance_strings.dart';
import 'package:admin_app/features/hr/finance/presentation/manager/hr_finance_cubit.dart';
import 'package:admin_app/features/hr/finance/presentation/manager/hr_finance_state.dart';
import 'package:admin_app/shared/widgets/admin_inline_error.dart';
import 'package:admin_app/shared/widgets/admin_labeled_value.dart';
import 'package:admin_app/shared/widgets/admin_status_badge.dart';
import 'package:admin_app/shared/widgets/admin_metric_card.dart';
import 'package:admin_app/shared/widgets/admin_metric_grid.dart';
import 'package:admin_app/shared/widgets/admin_dialog_chrome.dart';
import 'package:admin_app/core/utils/localized_digits.dart';
import 'package:admin_app/shared/widgets/admin_directory_panel.dart';
import 'package:admin_app/shared/widgets/admin_filter_button.dart';
import 'package:admin_app/shared/widgets/admin_empty_state.dart';
import 'package:admin_app/shared/widgets/admin_page_frame.dart';
import 'package:admin_app/shared/widgets/admin_page_header.dart';
import 'package:admin_app/shared/widgets/admin_state_view.dart';
import 'package:admin_app/shared/widgets/admin_create_button.dart';
import 'package:admin_app/shared/widgets/admin_surface.dart';
import 'package:admin_app/shared/widgets/app_icon.dart';
import 'package:admin_app/core/theme/typography.dart';

class HrFinancePage extends StatefulWidget {
  const HrFinancePage({
    super.key,
    required this.canManage,
    this.canReadEmployees = false,
    this.cubit,
  });
  final bool canManage;
  final bool canReadEmployees;
  final HrFinanceCubit? cubit;
  @override
  State<HrFinancePage> createState() => _HrFinancePageState();
}

class _HrFinancePageState extends State<HrFinancePage>
    with TickerProviderStateMixin {
  late final HrFinanceCubit _cubit;
  late final bool _ownsCubit;
  late final TabController _tabs;
  String _advanceFilter = '', _adjustmentFilter = '', _discrepancyFilter = '';

  static const _advanceStatuses = <String>[
    'pending',
    'approved',
    'disbursed',
    'settled',
    'rejected',
    'cancelled',
  ];
  static const _adjustmentStatuses = <String>[
    'pending',
    'approved',
    'rejected',
    'reversed',
    'cancelled',
  ];
  static const _discrepancyStatuses = <String>[
    'pending_review',
    'explained',
    'reconciliation_required',
    'confirmed',
    'rejected',
    'deduction_approved',
    'closed',
  ];

  @override
  void initState() {
    super.initState();
    _ownsCubit = widget.cubit == null;
    _cubit = widget.cubit ?? HrFinanceCubit();
    if (_ownsCubit) _cubit.load(loadEmployees: widget.canReadEmployees);
    _tabs = TabController(length: 3, vsync: this);
    _tabs.addListener(_onTabChanged);
  }

  void _onTabChanged() {
    if (_tabs.indexIsChanging) return;
    setState(() {});
  }

  @override
  void dispose() {
    _tabs.removeListener(_onTabChanged);
    _tabs.dispose();
    if (_ownsCubit) _cubit.close();
    super.dispose();
  }

  /// زر تصفية واحد في الترويسة يصفّي التبويب النشط: خياراته وحالته
  /// تتبع التبويب المعروض، فلا زر معلّق داخل المحتوى.
  List<String> get _activeStatuses => switch (_tabs.index) {
    1 => _adjustmentStatuses,
    2 => _discrepancyStatuses,
    _ => _advanceStatuses,
  };

  String get _activeFilter => switch (_tabs.index) {
    1 => _adjustmentFilter,
    2 => _discrepancyFilter,
    _ => _advanceFilter,
  };

  void _setActiveFilter(String value) {
    switch (_tabs.index) {
      case 1:
        _adjustmentFilter = value;
      case 2:
        _discrepancyFilter = value;
      default:
        _advanceFilter = value;
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) => BlocProvider.value(
    value: _cubit,
    child: BlocBuilder<HrFinanceCubit, HrFinanceState>(
      builder: (context, state) {
        if (state.status == HrFinanceStatus.loading &&
            state.advances.isEmpty &&
            state.adjustments.isEmpty &&
            state.discrepancies.isEmpty) {
          return const AdminLoadingView();
        }
        if (state.status == HrFinanceStatus.failure &&
            state.advances.isEmpty &&
            state.adjustments.isEmpty &&
            state.discrepancies.isEmpty) {
          return AdminFailureView(
            message: state.error,
            onRetry: () => _cubit.load(loadEmployees: widget.canReadEmployees),
          );
        }
        final largeText = MediaQuery.textScalerOf(context).scale(1) >= 1.8;
        final pageChildren = <Widget>[
          AdminPageHeader(
            title: HrFinanceStrings.title,
            subtitle: HrFinanceStrings.subtitle,
            subtitleColor: Theme.of(context).brightness == Brightness.dark
                ? AppColor.darkTextSecondary
                : AppColor.greyColor,
            actions: [
              if (widget.canManage && widget.canReadEmployees)
                AdminCreateButton(
                  label: HrFinanceStrings.create,
                  onPressed: () => _createAdjustment(context, state.employees),
                ),
              AdminFilterButton<String>(
                filter: _activeFilter,
                minHeight: 48,
                clearButtonSize: 48,
                allLabel: HrFinanceStrings.all,
                allValue: '',
                options: _activeStatuses,
                optionLabel: HrFinanceStrings.statusName,
                onFilterChanged: _setActiveFilter,
                filterLabel: HrFinanceStrings.status,
                hasActiveFilter: _activeFilter.isNotEmpty,
                onClearFilter: () => _setActiveFilter(''),
              ),
              AdminRefreshAction(
                busy: state.status == HrFinanceStatus.loading,
                onRefresh: () =>
                    _cubit.load(loadEmployees: widget.canReadEmployees),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          _summary(state),
          if (state.error != null) AdminInlineError(message: state.error!),
          const SizedBox(height: AppSpacing.md),
          _tabBar(),
          const SizedBox(height: AppSpacing.md),
          if (largeText)
            SizedBox(
              height: (MediaQuery.sizeOf(context).height * .68).clamp(
                500.0,
                680.0,
              ),
              child: TabBarView(
                controller: _tabs,
                children: [
                  _advancesView(state),
                  _adjustmentsView(state),
                  _discrepanciesView(state),
                ],
              ),
            )
          else
            Expanded(
              child: TabBarView(
                controller: _tabs,
                children: [
                  _advancesView(state),
                  _adjustmentsView(state),
                  _discrepanciesView(state),
                ],
              ),
            ),
        ];
        final pageColumn = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: pageChildren,
        );
        return AdminPageFrame(
          child: largeText
              ? SingleChildScrollView(child: pageColumn)
              : pageColumn,
        );
      },
    ),
  );

  /// شريط التبويبات بمؤشر كبسولة وخط فاصل، بنفس نظام الألوان في باقي الشاشات.
  Widget _tabBar() {
    final theme = Theme.of(context);
    final tabTextColor = theme.brightness == Brightness.dark
        ? AppColor.darkTextSecondary
        : AppColor.greyColor;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: theme.dividerColor)),
      ),
      child: TabBar(
        controller: _tabs,
        isScrollable: true,
        tabAlignment: TabAlignment.start,
        dividerColor: AppColor.transparent,
        indicatorSize: TabBarIndicatorSize.label,
        labelColor: theme.brightness == Brightness.dark
            ? AppColor.darkText
            : AppColor.adminHeading,
        unselectedLabelColor: theme.brightness == Brightness.dark
            ? AppColor.darkTextSecondary
            : AppColor.greyColor,
        labelStyle: const TextStyle(
          fontSize: AppFontSizes.size12,
          fontWeight: AppFontWeights.bold,
        ),
        unselectedLabelStyle: const TextStyle(
          fontSize: AppFontSizes.size12,
          fontWeight: AppFontWeights.medium,
        ),
        tabs: [
          Tab(
            child: Text(
              HrFinanceStrings.advances,
              style: TextStyle(color: tabTextColor),
            ),
          ),
          Tab(
            child: Text(
              HrFinanceStrings.adjustments,
              style: TextStyle(color: tabTextColor),
            ),
          ),
          Tab(
            child: Text(
              HrFinanceStrings.discrepancies,
              style: TextStyle(color: tabTextColor),
            ),
          ),
        ],
      ),
    );
  }

  Widget _advancesView(HrFinanceState state) {
    final records = state.advances
        .where((e) => _advanceFilter.isEmpty || e.status == _advanceFilter)
        .toList();
    if (records.isEmpty) return _empty(HrFinanceStrings.advances);
    return ListView.separated(
      itemCount: records.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (context, index) => _advanceCard(context, records[index]),
    );
  }

  Widget _adjustmentsView(HrFinanceState state) {
    final records = state.adjustments
        .where(
          (e) => _adjustmentFilter.isEmpty || e.status == _adjustmentFilter,
        )
        .toList();
    if (records.isEmpty) return _empty(HrFinanceStrings.adjustments);
    return ListView.separated(
      itemCount: records.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (context, index) => _adjustmentCard(context, records[index]),
    );
  }

  Widget _discrepanciesView(HrFinanceState state) {
    final records = state.discrepancies
        .where(
          (e) => _discrepancyFilter.isEmpty || e.status == _discrepancyFilter,
        )
        .toList();
    if (records.isEmpty) return _empty(HrFinanceStrings.discrepancies);
    return ListView.separated(
      itemCount: records.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (context, index) => _discrepancyCard(
        context,
        records[index],
        state.employees,
        state.cashierDeductionAllowed,
      ),
    );
  }

  Widget _summary(HrFinanceState state) => AdminMetricGrid(
    children: [
      AdminMetricCard(
        label: HrFinanceStrings.advances,
        value: localizeDigits('${state.advances.length}'),
        icon: AppIcons.wallet01,
        iconBackground: AppColor.adminAccentSurface,
        iconColor: AppColor.adminAccent,
        labelColor: AppColor.greyColor,
        compact: true,
      ),
      AdminMetricCard(
        label: HrFinanceStrings.adjustments,
        value: localizeDigits('${state.adjustments.length}'),
        icon: AppIcons.edit01,
        iconBackground: AppColor.adminInfoSurface,
        iconColor: AppColor.adminInfo,
        labelColor: AppColor.greyColor,
        compact: true,
      ),
      AdminMetricCard(
        label: HrFinanceStrings.discrepancies,
        value: localizeDigits('${state.discrepancies.length}'),
        icon: AppIcons.alert,
        iconBackground: AppColor.adminWarningSurface,
        iconColor: AppColor.adminWarning,
        labelColor: AppColor.greyColor,
        compact: true,
      ),
    ],
  );

  Widget _empty(String title) => AdminEmptyState(
    icon: AppIcons.coins01,
    message: '${HrFinanceStrings.noRecords} · $title',
  );

  Widget _advanceCard(BuildContext context, HrAdvance advance) => _RecordCard(
    title: advance.staffName,
    status: advance.status,
    actions: [
      if (widget.canManage && advance.status == 'pending') ...[
        _action(
          HrFinanceStrings.reject,
          () => _reviewAdvance(context, advance, false),
          outline: true,
        ),
        _action(
          HrFinanceStrings.approve,
          () => _reviewAdvance(context, advance, true),
        ),
      ],
      if (widget.canManage && advance.status == 'approved')
        _action(HrFinanceStrings.disburse, () => _disburse(context, advance)),
      if (widget.canManage &&
          !const {
            'settled',
            'cancelled',
            'rejected',
          }.contains(advance.status) &&
          advance.settledAmount == 0)
        _action(
          HrFinanceStrings.cancel,
          () => _cancelAdvance(context, advance),
          outline: true,
        ),
    ],
    children: [
      _value(HrFinanceStrings.amount, _money(advance.amount, advance.currency)),
      _value(
        HrFinanceStrings.installment,
        _money(advance.installmentAmount, advance.currency),
      ),
      _value(
        HrFinanceStrings.settledAmount,
        _money(advance.settledAmount, advance.currency),
      ),
      _value(
        HrFinanceStrings.outstanding,
        _money(advance.outstanding, advance.currency),
      ),
      _value(HrFinanceStrings.reason, advance.reason, wide: true),
      if (advance.reviewNote != null)
        _value(HrFinanceStrings.note, advance.reviewNote!, wide: true),
    ],
  );

  Widget _adjustmentCard(
    BuildContext context,
    HrAdjustment adjustment,
  ) => _RecordCard(
    title: adjustment.staffName,
    status: adjustment.status,
    actions: [
      if (widget.canManage && adjustment.status == 'pending') ...[
        _action(
          HrFinanceStrings.reject,
          () => _reviewAdjustment(context, adjustment, false),
          outline: true,
        ),
        _action(
          HrFinanceStrings.approve,
          () => _reviewAdjustment(context, adjustment, true),
        ),
      ],
      if (widget.canManage &&
          adjustment.appealStatus == 'pending_review' &&
          adjustment.appealId != null)
        _action(
          HrFinanceStrings.reviewWorkerAppeal,
          () => _reviewDamageAppeal(context, adjustment),
        ),
      if (widget.canManage &&
          adjustment.sourceType == 'cashier_discrepancy' &&
          adjustment.courtJudgmentId == null)
        _action(
          HrFinanceStrings.recordCourtJudgment,
          () => _recordDamageCourtJudgment(context, adjustment),
          outline: true,
        ),
      if (widget.canManage &&
          adjustment.courtJudgmentId != null &&
          (adjustment.courtRefundDue ?? 0) > (adjustment.courtRefundPaid ?? 0))
        _action(
          HrFinanceStrings.recordRefundPayment,
          () => _recordDamageRefundPayment(context, adjustment),
        ),
      if (widget.canManage &&
          adjustment.status == 'approved' &&
          !adjustment.claimed)
        _action(
          HrFinanceStrings.reverse,
          () => _reverseAdjustment(context, adjustment),
          outline: true,
        ),
    ],
    children: [
      _value(HrFinanceStrings.kind, HrFinanceStrings.kindName(adjustment.kind)),
      _value(
        HrFinanceStrings.amount,
        _money(adjustment.amount, HrFinanceStrings.currency),
      ),
      _value(HrFinanceStrings.effectiveDate, adjustment.effectiveDate),
      _value(HrFinanceStrings.reason, adjustment.reason, wide: true),
      if (adjustment.kind == 'deduction')
        _value(
          HrFinanceStrings.writtenConsent,
          adjustment.writtenConsentDocumentTitle ??
              HrFinanceStrings.consentDocumentNotActive,
          wide: true,
        ),
      if (adjustment.kind == 'overtime' &&
          adjustment.overtimeAssignmentId != null)
        _value(
          HrFinanceStrings.overtimeAssignmentLabel,
          adjustment.overtimeAssignmentWorkDate ??
              adjustment.overtimeAssignmentId!,
          wide: true,
        ),
      if (adjustment.kind == 'overtime' &&
          adjustment.overtimeWorkerConsentEventId != null)
        _value(
          HrFinanceStrings.overtimeWorkerConsentRecorded,
          adjustment.overtimeWorkerConsentEventAt ?? HrFinanceStrings.approved,
          wide: true,
        ),
      if (adjustment.appealStatus != null)
        _value(
          HrFinanceStrings.workerAppeal,
          adjustment.appealStatus == 'pending_review'
              ? HrFinanceStrings.workerAppealPending
              : HrFinanceStrings.workerAppealUpheld,
          wide: true,
        ),
      if (adjustment.appealReason != null)
        _value(
          HrFinanceStrings.workerAppeal,
          adjustment.appealReason!,
          wide: true,
        ),
      if (adjustment.courtJudgmentId != null) ...[
        _value(
          HrFinanceStrings.courtJudgment,
          '${adjustment.courtJudgmentDate ?? ''} · ${_money(adjustment.courtAwardAmount ?? 0, HrFinanceStrings.currency)}',
          wide: true,
        ),
        _value(
          HrFinanceStrings.courtRefundDue,
          _money(adjustment.courtRefundDue ?? 0, HrFinanceStrings.currency),
        ),
        _value(
          HrFinanceStrings.courtRefundPaid,
          _money(adjustment.courtRefundPaid ?? 0, HrFinanceStrings.currency),
        ),
        if (adjustment.courtRefundDue != null &&
            adjustment.courtRefundDue! > (adjustment.courtRefundPaid ?? 0))
          _value(
            HrFinanceStrings.courtRefundDeadline,
            adjustment.courtRefundDeadline ?? '',
          ),
        if (adjustment.courtRefundOverdue)
          _value(
            HrFinanceStrings.status,
            HrFinanceStrings.courtRefundOverdue,
            wide: true,
          ),
        if (adjustment.courtJudgmentNote != null)
          _value(
            HrFinanceStrings.note,
            adjustment.courtJudgmentNote!,
            wide: true,
          ),
      ],
      if (adjustment.claimed)
        _value(HrFinanceStrings.status, HrFinanceStrings.claimed),
      if (adjustment.reviewNote != null)
        _value(HrFinanceStrings.note, adjustment.reviewNote!, wide: true),
    ],
  );

  Widget _discrepancyCard(
    BuildContext context,
    HrDiscrepancy d,
    List<HrFinanceEmployee> employees,
    bool cashierDeductionAllowed,
  ) {
    final available = employees
        .where((e) => e.branchIds.contains(d.branchId))
        .toList();
    if (d.drawerCashierId.isNotEmpty &&
        !available.any((employee) => employee.id == d.drawerCashierId)) {
      available.add(
        HrFinanceEmployee(
          id: d.drawerCashierId,
          name: d.drawerCashierName,
          branchIds: [d.branchId],
        ),
      );
    }
    final actions = <Widget>[];
    if (widget.canManage &&
        const {
          'pending_review',
          'confirmed',
          'reconciliation_required',
        }.contains(d.status)) {
      actions.add(
        _action(
          HrFinanceStrings.explain,
          () => _reviewDiscrepancy(context, d, 'explain'),
        ),
      );
    }
    if (widget.canManage &&
        const {'pending_review', 'explained'}.contains(d.status)) {
      actions.add(
        _action(
          HrFinanceStrings.reconcile,
          () => _reviewDiscrepancy(context, d, 'reconcile'),
          outline: true,
        ),
      );
    }
    if (widget.canManage &&
        const {
          'pending_review',
          'explained',
          'reconciliation_required',
        }.contains(d.status) &&
        available.isNotEmpty) {
      actions.add(
        _action(
          HrFinanceStrings.confirm,
          () => _reviewDiscrepancy(context, d, 'confirm', employees: available),
        ),
      );
    }
    if (widget.canManage &&
        cashierDeductionAllowed &&
        d.status == 'confirmed' &&
        d.attributedStaffId.isNotEmpty) {
      actions.add(
        _action(
          HrFinanceStrings.deduct,
          () => _reviewDiscrepancy(context, d, 'deduct'),
        ),
      );
    }
    if (widget.canManage &&
        !const {'closed', 'deduction_approved'}.contains(d.status)) {
      actions.add(
        _action(
          HrFinanceStrings.reject,
          () => _reviewDiscrepancy(context, d, 'reject'),
          outline: true,
        ),
      );
    }
    if (widget.canManage &&
        const {
          'explained',
          'reconciliation_required',
          'confirmed',
          'rejected',
          'deduction_approved',
        }.contains(d.status)) {
      actions.add(
        _action(
          HrFinanceStrings.close,
          () => _reviewDiscrepancy(context, d, 'close'),
          outline: true,
        ),
      );
    }
    return _RecordCard(
      title: '${_branchName(d)} · ${d.drawerCashierName}',
      status: d.status,
      actions: actions,
      children: [
        _value(
          HrFinanceStrings.signedVariance,
          _money(d.signedVariance, d.currency),
        ),
        _value(HrFinanceStrings.amount, _money(d.amount, d.currency)),
        if (d.attributedStaffName.isNotEmpty)
          _value(HrFinanceStrings.attributedEmployee, d.attributedStaffName),
        if (d.evidence.isNotEmpty)
          _value(HrFinanceStrings.evidence, d.evidence, wide: true),
        if (d.reviewNote.isNotEmpty)
          _value(HrFinanceStrings.note, d.reviewNote, wide: true),
      ],
    );
  }

  String _branchName(HrDiscrepancy d) {
    final value = AppLocale.instance.isArabic ? d.branchNameAr : d.branchNameEn;
    return value.isNotEmpty ? value : HrFinanceStrings.branch;
  }

  _Field _value(String label, String value, {bool wide = false}) =>
      _Field(label: label, value: value, wide: wide);

  /// All record actions share one geometry (height, radius, label style) so
  /// filled and outlined buttons line up regardless of the theme defaults.
  Widget _action(String label, VoidCallback onPressed, {bool outline = false}) {
    final style = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(0, AppSizes.px34)),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: AppSpacing.md),
      ),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      ),
      textStyle: const WidgetStatePropertyAll(
        TextStyle(
          fontSize: AppFontSizes.size11,
          fontWeight: AppFontWeights.semiBold,
          height: AppTextHeights.line1_5,
        ),
      ),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: VisualDensity.compact,
    );
    final text = Text(label, maxLines: 1, overflow: TextOverflow.ellipsis);
    return outline
        ? OutlinedButton(onPressed: onPressed, style: style, child: text)
        : FilledButton(onPressed: onPressed, style: style, child: text);
  }

  String _money(double amount, String currency) =>
      '${localizeDigits(formatAmount(amount))} ${currency.isEmpty ? HrFinanceStrings.currency : currency}';

  Future<void> _reviewAdvance(
    BuildContext context,
    HrAdvance a,
    bool approve,
  ) async {
    final result = await showDialog<_AdvanceReviewResult>(
      context: context,
      builder: (_) => _AdvanceReviewDialog(advance: a, approve: approve),
    );
    if (result == null || !context.mounted) return;
    await _cubit.reviewAdvance(a, approve, result.installment, result.note);
  }

  Future<void> _disburse(BuildContext context, HrAdvance a) async {
    final note = await _noteDialog(context, HrFinanceStrings.disburse);
    if (note == null || !context.mounted) return;
    await _cubit.disburseAdvance(a, note);
  }

  Future<void> _cancelAdvance(BuildContext context, HrAdvance a) async {
    final note = await _noteDialog(
      context,
      HrFinanceStrings.cancel,
      required: true,
    );
    if (note == null || !context.mounted) return;
    await _cubit.cancelAdvance(a, note);
  }

  Future<void> _reviewAdjustment(
    BuildContext context,
    HrAdjustment a,
    bool approve,
  ) async {
    final note = await _noteDialog(
      context,
      approve ? HrFinanceStrings.approve : HrFinanceStrings.reject,
      required: !approve,
    );
    if (note == null || !context.mounted) return;
    await _cubit.reviewAdjustment(a, approve, note);
  }

  Future<void> _reverseAdjustment(BuildContext context, HrAdjustment a) async {
    final reason = await _noteDialog(
      context,
      HrFinanceStrings.reverse,
      required: true,
    );
    if (reason == null || !context.mounted) return;
    await _cubit.reverseAdjustment(a, reason);
  }

  Future<void> _reviewDamageAppeal(
    BuildContext context,
    HrAdjustment adjustment,
  ) async {
    final note = await _noteDialog(
      context,
      HrFinanceStrings.reviewWorkerAppeal,
      required: true,
    );
    if (note == null || !context.mounted) return;
    await _cubit.reviewDamageDeductionAppeal(adjustment, note);
  }

  Future<void> _recordDamageCourtJudgment(
    BuildContext context,
    HrAdjustment adjustment,
  ) async {
    final result = await showDialog<_CourtJudgmentDraft>(
      context: context,
      builder: (_) => _CourtJudgmentDialog(
        staffId: adjustment.staffId,
        loadDocuments: _cubit.loadCourtJudgmentDocuments,
      ),
    );
    if (result == null || !context.mounted) return;
    await _cubit.recordDamageCourtJudgment(
      adjustment: adjustment,
      judgmentDate: result.judgmentDate,
      employerAwardAmount: result.awardAmount,
      judgmentDocumentId: result.documentId,
      note: result.note,
    );
  }

  Future<void> _recordDamageRefundPayment(
    BuildContext context,
    HrAdjustment adjustment,
  ) async {
    final judgmentId = adjustment.courtJudgmentId;
    if (judgmentId == null) return;
    final result = await showDialog<_RefundPaymentDraft>(
      context: context,
      builder: (_) => _RefundPaymentDialog(
        staffId: adjustment.staffId,
        due:
            (adjustment.courtRefundDue ?? 0) -
            (adjustment.courtRefundPaid ?? 0),
        judgmentDate: adjustment.courtJudgmentDate ?? '',
        loadDocuments: _cubit.loadRefundPaymentDocuments,
      ),
    );
    if (result == null || !context.mounted) return;
    await _cubit.recordDamageRefundPayment(
      adjustment: adjustment,
      judgmentId: judgmentId,
      amount: result.amount,
      paidOn: result.paidOn,
      paymentDocumentId: result.documentId,
      note: result.note,
    );
  }

  Future<void> _reviewDiscrepancy(
    BuildContext context,
    HrDiscrepancy d,
    String action, {
    List<HrFinanceEmployee> employees = const [],
  }) async {
    final result = await showDialog<_DiscrepancyResult>(
      context: context,
      builder: (_) => _DiscrepancyDialog(
        action: action,
        amount: d.amount,
        employees: employees,
        staffId: action == 'deduct' ? d.attributedStaffId : null,
        initialEmployee: employees.any((e) => e.id == d.attributedStaffId)
            ? d.attributedStaffId
            : null,
        loadEvidenceDocuments: _cubit.loadDamageEvidenceDocuments,
        loadNoticeEvidenceDocuments: _cubit.loadArticle91NoticeDocuments,
      ),
    );
    if (result == null || !context.mounted) return;
    if (action == 'deduct') {
      final noticeRecorded = await _cubit.recordArticle91NoticeEvidence(
        d,
        notifiedAt: result.workerNotifiedAt!,
        deliveryMethod: result.noticeDeliveryMethod!,
        deliveryDocumentId: result.noticeDeliveryDocumentId!,
      );
      if (!noticeRecorded || !context.mounted) return;
    }
    await _cubit.reviewDiscrepancy(
      d,
      action,
      note: result.note,
      evidence: result.evidence,
      attributedStaffId: result.staffId,
      deductionAmount: result.amount,
      liabilityBasis: result.liabilityBasis,
      liabilityDocumentId: result.liabilityDocumentId,
      thirdPartyFault: result.thirdPartyFault,
      forceMajeure: result.forceMajeure,
      workerNotifiedAt: result.workerNotifiedAt,
    );
  }

  Future<void> _createAdjustment(
    BuildContext context,
    List<HrFinanceEmployee> employees,
  ) async {
    final result = await showDialog<_AdjustmentDraft>(
      context: context,
      builder: (_) => _CreateAdjustmentDialog(
        employees: employees,
        loadOvertimeBasis: _cubit.loadOvertimeBasis,
        loadConsentDocuments: _cubit.loadDeductionConsentDocuments,
        loadOvertimeUsage: _cubit.loadOvertimeAnnualUsage,
        loadOvertimeConsentDocuments: _cubit.loadOvertimeConsentDocuments,
        loadOvertimeAssignments: _cubit.loadOvertimeAssignments,
      ),
    );
    if (result == null || !context.mounted) return;
    await _cubit.createAdjustment(
      result.staffId,
      result.kind,
      result.amount,
      result.reason,
      result.date,
      consentDocumentId: result.consentDocumentId,
      overtimeWorkerConsentEventId: result.overtimeWorkerConsentEventId,
      overtimeAssignmentId: result.overtimeAssignmentId,
      quantity: result.quantity,
    );
  }

  Future<String?> _noteDialog(
    BuildContext context,
    String title, {
    bool required = false,
  }) => showDialog<String>(
    context: context,
    builder: (_) => _TextActionDialog(title: title, required: required),
  );
}

/// بطاقة سجل: رأس فيه الاسم وشارة الحالة بلون الحالة، ثم الحقول في شبكة،
/// وتذييل بالأزرار مفصول بخط رفيع.
class _RecordCard extends StatelessWidget {
  const _RecordCard({
    required this.title,
    required this.status,
    required this.children,
    required this.actions,
  });
  final String title, status;
  final List<_Field> children;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = _recordStatusColor(status);
    final trimmed = title.trim();
    final initial = trimmed.isEmpty ? '?' : trimmed.substring(0, 1);
    return AdminDirectoryPanel(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: AppSizes.px38,
                height: AppSizes.px38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: color.withValues(
                    alpha: adminIsDark(theme) ? .22 : .12,
                  ),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Text(
                  initial,
                  style: TextStyle(
                    color: color,
                    fontSize: AppFontSizes.size14,
                    fontWeight: AppFontWeights.bold,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: adminHeadingColor(theme),
                    fontSize: AppFontSizes.size13,
                    fontWeight: AppFontWeights.semiBold,
                    height: AppTextHeights.line1_5,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              AdminStatusBadge(
                label: HrFinanceStrings.statusName(status),
                color: color,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          _FieldGrid(fields: children),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: adminRowBorderColor(theme)),
                ),
              ),
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: actions,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// حقل بيانات داخل البطاقة: تسمية صغيرة فوق قيمة في سطح مُلوَّن خفيف.
class _Field extends StatelessWidget {
  const _Field({required this.label, required this.value, this.wide = false});
  final String label, value;

  /// الحقول الطويلة (السبب والملاحظة) تأخذ السطر كاملًا في الشبكة.
  final bool wide;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.sm,
      vertical: AppSpacing.xs,
    ),
    decoration: BoxDecoration(
      color: adminTintedSurfaceColor(Theme.of(context)),
      borderRadius: BorderRadius.circular(AppRadius.md),
    ),
    child: AdminLabeledValue(label: label, child: Text(value)),
  );
}

/// شبكة الحقول: عمودان على الشاشات الضيقة وثلاثة على العريضة.
class _FieldGrid extends StatelessWidget {
  const _FieldGrid({required this.fields});
  final List<_Field> fields;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      final columns = width >= 560 ? 3 : 2;
      final cell = (width - (columns - 1) * AppSpacing.sm) / columns;
      return Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: [
          for (final field in fields)
            SizedBox(width: field.wide ? width : cell, child: field),
        ],
      );
    },
  );
}

/// لون شارة الحالة بلوحة الألوان الإدارية المشتركة: البرتقالي للانتظار،
/// الأزرق للقيد التنفيذ، الأخضر للمُغلق، والأحمر للمرفوض أو الملغى.
Color _recordStatusColor(String status) => switch (status) {
  'settled' || 'closed' || 'deduction_approved' => AppColor.trendPositive,
  'rejected' || 'reversed' || 'cancelled' => AppColor.trendNegative,
  'approved' || 'disbursed' || 'explained' || 'confirmed' => AppColor.adminInfo,
  _ => AppColor.adminWarning,
};

class _AdvanceReviewResult {
  const _AdvanceReviewResult(this.installment, this.note);
  final double? installment;
  final String? note;
}

class _AdvanceReviewDialog extends StatefulWidget {
  const _AdvanceReviewDialog({required this.advance, required this.approve});
  final HrAdvance advance;
  final bool approve;
  @override
  State<_AdvanceReviewDialog> createState() => _AdvanceReviewDialogState();
}

class _AdvanceReviewDialogState extends State<_AdvanceReviewDialog> {
  final _form = GlobalKey<FormState>();
  late final _installment = TextEditingController(
    text: widget.advance.outstanding.toStringAsFixed(2),
  );
  final _note = TextEditingController();
  @override
  void dispose() {
    _installment.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.approve ? HrFinanceStrings.approve : HrFinanceStrings.reject,
    ),
    content: Form(
      key: _form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.approve)
            TextFormField(
              controller: _installment,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: HrFinanceStrings.installment,
              ),
              validator: (v) {
                final n = double.tryParse(v ?? '');
                return n == null || n <= 0 || n > widget.advance.outstanding
                    ? HrFinanceStrings.invalidNumber
                    : null;
              },
            ),
          TextField(
            controller: _note,
            maxLines: 2,
            decoration: InputDecoration(labelText: HrFinanceStrings.note),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(HrFinanceStrings.cancel),
      ),
      FilledButton(
        onPressed: () {
          if (!_form.currentState!.validate()) return;
          Navigator.pop(
            context,
            _AdvanceReviewResult(
              widget.approve ? double.parse(_installment.text) : null,
              _note.text.trim(),
            ),
          );
        },
        child: Text(HrFinanceStrings.save),
      ),
    ],
  );
}

class _TextActionDialog extends StatefulWidget {
  const _TextActionDialog({required this.title, this.required = false});
  final String title;
  final bool required;
  @override
  State<_TextActionDialog> createState() => _TextActionDialogState();
}

class _TextActionDialogState extends State<_TextActionDialog> {
  final _controller = TextEditingController();
  String? _error;
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: adminDialogFormContent(
      child: TextField(
        controller: _controller,
        maxLines: 3,
        decoration: InputDecoration(
          labelText: HrFinanceStrings.note,
          errorText: _error,
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(HrFinanceStrings.cancel),
      ),
      FilledButton(
        onPressed: () {
          final value = _controller.text.trim();
          if (widget.required && value.isEmpty) {
            setState(() => _error = HrFinanceStrings.required);
            return;
          }
          Navigator.pop(context, value);
        },
        child: Text(HrFinanceStrings.save),
      ),
    ],
  );
}

class _DiscrepancyResult {
  const _DiscrepancyResult({
    this.note,
    this.evidence,
    this.staffId,
    this.amount,
    this.liabilityDocumentId,
    this.liabilityBasis,
    this.thirdPartyFault,
    this.forceMajeure,
    this.workerNotifiedAt,
    this.noticeDeliveryMethod,
    this.noticeDeliveryDocumentId,
  });
  final String? note, evidence, staffId;
  final double? amount;
  final String? liabilityDocumentId;
  final String? liabilityBasis, workerNotifiedAt;
  final String? noticeDeliveryMethod, noticeDeliveryDocumentId;
  final bool? thirdPartyFault, forceMajeure;
}

class _DiscrepancyDialog extends StatefulWidget {
  const _DiscrepancyDialog({
    required this.action,
    required this.amount,
    required this.employees,
    required this.loadEvidenceDocuments,
    required this.loadNoticeEvidenceDocuments,
    this.staffId,
    this.initialEmployee,
  });
  final String action;
  final double amount;
  final List<HrFinanceEmployee> employees;
  final String? staffId;
  final Future<List<Map<String, dynamic>>> Function(String staffId)
  loadEvidenceDocuments;
  final Future<List<Map<String, dynamic>>> Function(String staffId)
  loadNoticeEvidenceDocuments;
  final String? initialEmployee;
  @override
  State<_DiscrepancyDialog> createState() => _DiscrepancyDialogState();
}

class _DiscrepancyDialogState extends State<_DiscrepancyDialog> {
  final _form = GlobalKey<FormState>();
  final _note = TextEditingController(),
      _evidence = TextEditingController(),
      _amount = TextEditingController(),
      _workerNotifiedAt = TextEditingController(),
      _noticeDeliveryMethod = TextEditingController();
  String? _staffId;
  String _liabilityBasis = 'worker_negligence';
  bool _thirdPartyFault = false;
  bool _forceMajeure = false;
  List<Map<String, dynamic>> _evidenceDocuments = const [];
  String? _liabilityDocumentId;
  bool _evidenceDocumentsLoading = false;
  bool _evidenceDocumentsError = false;
  List<Map<String, dynamic>> _noticeDocuments = const [];
  String? _noticeDocumentId;
  bool _noticeDocumentsLoading = false;
  bool _noticeDocumentsError = false;
  @override
  void initState() {
    super.initState();
    _staffId = widget.initialEmployee;
    _amount.text = widget.amount.toStringAsFixed(2);
    if (widget.action == 'deduct' && widget.staffId != null) {
      _loadEvidenceDocuments();
      _loadNoticeDocuments();
    }
  }

  Future<void> _loadEvidenceDocuments() async {
    setState(() {
      _evidenceDocumentsLoading = true;
      _evidenceDocumentsError = false;
      _evidenceDocuments = const [];
      _liabilityDocumentId = null;
    });
    try {
      final documents = await widget.loadEvidenceDocuments(widget.staffId!);
      if (!mounted) return;
      setState(() => _evidenceDocuments = documents);
    } catch (_) {
      if (!mounted) return;
      setState(() => _evidenceDocumentsError = true);
    } finally {
      if (mounted) setState(() => _evidenceDocumentsLoading = false);
    }
  }

  Future<void> _loadNoticeDocuments() async {
    setState(() {
      _noticeDocumentsLoading = true;
      _noticeDocumentsError = false;
      _noticeDocuments = const [];
      _noticeDocumentId = null;
    });
    try {
      final documents = await widget.loadNoticeEvidenceDocuments(
        widget.staffId!,
      );
      if (!mounted) return;
      setState(() => _noticeDocuments = documents);
    } catch (_) {
      if (!mounted) return;
      setState(() => _noticeDocumentsError = true);
    } finally {
      if (mounted) setState(() => _noticeDocumentsLoading = false);
    }
  }

  @override
  void dispose() {
    _note.dispose();
    _evidence.dispose();
    _amount.dispose();
    _workerNotifiedAt.dispose();
    _noticeDeliveryMethod.dispose();
    super.dispose();
  }

  bool get _needsNote =>
      const {'explain', 'reject', 'deduct'}.contains(widget.action);
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(_actionLabel(widget.action)),
    content: adminDialogFormContent(
      width: AppDimensions.dialogPickerWidth,
      child: Form(
        key: _form,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.action == 'confirm')
                DropdownButtonFormField<String>(
                  initialValue: _staffId,
                  decoration: InputDecoration(
                    labelText: HrFinanceStrings.attributedEmployee,
                  ),
                  items: [
                    for (final employee in widget.employees)
                      DropdownMenuItem(
                        value: employee.id,
                        child: Text(employee.name),
                      ),
                  ],
                  validator: (v) =>
                      v == null ? HrFinanceStrings.selectEmployee : null,
                  onChanged: (value) => setState(() => _staffId = value),
                ),
              if (widget.action == 'deduct')
                TextFormField(
                  controller: _amount,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: HrFinanceStrings.amount,
                  ),
                  validator: (v) {
                    final n = double.tryParse(v ?? '');
                    return n == null || n <= 0 || n > widget.amount
                        ? HrFinanceStrings.invalidNumber
                        : null;
                  },
                ),
              if (widget.action == 'deduct') ...[
                if (_evidenceDocumentsLoading) const LinearProgressIndicator(),
                if (!_evidenceDocumentsLoading && _evidenceDocumentsError)
                  TextButton.icon(
                    onPressed: _loadEvidenceDocuments,
                    icon: const Icon(Icons.refresh, size: 16),
                    label: Text(HrFinanceStrings.consentLoadError),
                  ),
                if (!_evidenceDocumentsLoading &&
                    !_evidenceDocumentsError &&
                    _evidenceDocuments.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.sm),
                    child: Text(
                      HrFinanceStrings.article91EvidenceMissing,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                if (!_evidenceDocumentsLoading && !_evidenceDocumentsError)
                  DropdownButtonFormField<String>(
                    initialValue: _liabilityDocumentId,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: HrFinanceStrings.article91EvidenceDocument,
                    ),
                    items: [
                      for (final document in _evidenceDocuments)
                        DropdownMenuItem(
                          value: '${document['id'] ?? ''}',
                          child: Text(
                            '${document['title'] ?? document['file_name'] ?? ''}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    validator: (value) =>
                        value == null ? HrFinanceStrings.required : null,
                    onChanged: _evidenceDocuments.isEmpty
                        ? null
                        : (value) => setState(() {
                            _liabilityDocumentId = value;
                          }),
                  ),
                DropdownButtonFormField<String>(
                  initialValue: _liabilityBasis,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: HrFinanceStrings.liabilityBasis,
                  ),
                  items: [
                    DropdownMenuItem(
                      value: 'worker_negligence',
                      child: Text(HrFinanceStrings.workerNegligence),
                    ),
                    DropdownMenuItem(
                      value: 'instruction_violation',
                      child: Text(HrFinanceStrings.instructionViolation),
                    ),
                  ],
                  onChanged: (value) => setState(() {
                    _liabilityBasis = value ?? _liabilityBasis;
                  }),
                ),
                TextFormField(
                  controller: _workerNotifiedAt,
                  decoration: InputDecoration(
                    labelText: HrFinanceStrings.workerNotifiedAt,
                    helperText: HrFinanceStrings.article91NoticeHelp,
                  ),
                  validator: (value) {
                    final date = DateTime.tryParse(value ?? '');
                    if (date == null || date.isAfter(DateTime.now())) {
                      return HrFinanceStrings.required;
                    }
                    return null;
                  },
                ),
                TextFormField(
                  controller: _noticeDeliveryMethod,
                  maxLength: 120,
                  decoration: InputDecoration(
                    labelText: HrFinanceStrings.article91NoticeDeliveryMethod,
                  ),
                  validator: (value) => (value?.trim().length ?? 0) < 3
                      ? HrFinanceStrings.required
                      : null,
                ),
                if (_noticeDocumentsLoading) const LinearProgressIndicator(),
                if (!_noticeDocumentsLoading && _noticeDocumentsError)
                  TextButton.icon(
                    onPressed: _loadNoticeDocuments,
                    icon: const Icon(Icons.refresh, size: 16),
                    label: Text(HrFinanceStrings.consentLoadError),
                  ),
                if (!_noticeDocumentsLoading &&
                    !_noticeDocumentsError &&
                    _noticeDocuments.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.sm),
                    child: Text(
                      HrFinanceStrings.article91NoticeDeliveryMissing,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                if (!_noticeDocumentsLoading && !_noticeDocumentsError)
                  DropdownButtonFormField<String>(
                    initialValue: _noticeDocumentId,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText:
                          HrFinanceStrings.article91NoticeDeliveryDocument,
                    ),
                    items: [
                      for (final document in _noticeDocuments)
                        DropdownMenuItem(
                          value: '${document['id'] ?? ''}',
                          child: Text(
                            '${document['title'] ?? document['file_name'] ?? ''}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    validator: (value) =>
                        value == null ? HrFinanceStrings.required : null,
                    onChanged: _noticeDocuments.isEmpty
                        ? null
                        : (value) => setState(() {
                            _noticeDocumentId = value;
                          }),
                  ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  value: _thirdPartyFault,
                  title: Text(HrFinanceStrings.thirdPartyFault),
                  onChanged: (value) => setState(() {
                    _thirdPartyFault = value ?? false;
                  }),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  value: _forceMajeure,
                  title: Text(HrFinanceStrings.forceMajeure),
                  onChanged: (value) => setState(() {
                    _forceMajeure = value ?? false;
                  }),
                ),
                if (_thirdPartyFault || _forceMajeure)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Text(
                      HrFinanceStrings.article91ExcludedCause,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
              ],
              TextFormField(
                controller: _note,
                maxLines: 3,
                decoration: InputDecoration(labelText: HrFinanceStrings.note),
                validator: (v) => _needsNote && (v == null || v.trim().isEmpty)
                    ? HrFinanceStrings.required
                    : null,
              ),
              TextFormField(
                controller: _evidence,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: widget.action == 'deduct'
                      ? HrFinanceStrings.article91Evidence
                      : HrFinanceStrings.evidence,
                ),
                validator: (value) =>
                    widget.action == 'deduct' &&
                        (value == null || value.trim().isEmpty)
                    ? HrFinanceStrings.required
                    : null,
              ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(HrFinanceStrings.cancel),
      ),
      FilledButton(
        onPressed: () {
          if (widget.action == 'deduct' &&
              (_thirdPartyFault ||
                  _forceMajeure ||
                  _evidenceDocumentsLoading ||
                  _evidenceDocumentsError ||
                  _evidenceDocuments.isEmpty ||
                  _noticeDocumentsLoading ||
                  _noticeDocumentsError ||
                  _noticeDocuments.isEmpty)) {
            return;
          }
          if (!_form.currentState!.validate()) return;
          Navigator.pop(
            context,
            _DiscrepancyResult(
              note: _note.text.trim(),
              evidence: _evidence.text.trim(),
              staffId: widget.action == 'confirm' ? _staffId : null,
              amount: widget.action == 'deduct'
                  ? double.parse(_amount.text)
                  : null,
              liabilityDocumentId: widget.action == 'deduct'
                  ? _liabilityDocumentId
                  : null,
              liabilityBasis: widget.action == 'deduct'
                  ? _liabilityBasis
                  : null,
              thirdPartyFault: widget.action == 'deduct'
                  ? _thirdPartyFault
                  : null,
              forceMajeure: widget.action == 'deduct' ? _forceMajeure : null,
              workerNotifiedAt: widget.action == 'deduct'
                  ? _workerNotifiedAt.text.trim()
                  : null,
              noticeDeliveryMethod: widget.action == 'deduct'
                  ? _noticeDeliveryMethod.text.trim()
                  : null,
              noticeDeliveryDocumentId: widget.action == 'deduct'
                  ? _noticeDocumentId
                  : null,
            ),
          );
        },
        child: Text(HrFinanceStrings.save),
      ),
    ],
  );
  String _actionLabel(String action) => switch (action) {
    'explain' => HrFinanceStrings.explain,
    'reconcile' => HrFinanceStrings.reconcile,
    'confirm' => HrFinanceStrings.confirm,
    'deduct' => HrFinanceStrings.deduct,
    'close' => HrFinanceStrings.close,
    'reject' => HrFinanceStrings.reject,
    _ => action,
  };
}

class _AdjustmentDraft {
  const _AdjustmentDraft(
    this.staffId,
    this.kind,
    this.amount,
    this.reason,
    this.date,
    this.consentDocumentId,
    this.overtimeWorkerConsentEventId,
    this.overtimeAssignmentId,
    this.quantity,
  );
  final String staffId, kind, reason, date;
  final String? consentDocumentId;
  final String? overtimeWorkerConsentEventId;
  final String? overtimeAssignmentId;
  final double? quantity;
  final double amount;
}

class _CreateAdjustmentDialog extends StatefulWidget {
  const _CreateAdjustmentDialog({
    required this.employees,
    required this.loadOvertimeBasis,
    required this.loadConsentDocuments,
    required this.loadOvertimeUsage,
    required this.loadOvertimeConsentDocuments,
    required this.loadOvertimeAssignments,
  });
  final List<HrFinanceEmployee> employees;
  final Future<Map<String, dynamic>> Function(String staffId, String date)
  loadOvertimeBasis;
  final Future<List<Map<String, dynamic>>> Function(String staffId)
  loadConsentDocuments;
  final Future<Map<String, dynamic>> Function(String staffId, int year)
  loadOvertimeUsage;
  final Future<List<Map<String, dynamic>>> Function(String staffId, String date)
  loadOvertimeConsentDocuments;
  final Future<List<Map<String, dynamic>>> Function(String staffId, String date)
  loadOvertimeAssignments;
  @override
  State<_CreateAdjustmentDialog> createState() =>
      _CreateAdjustmentDialogState();
}

class _CreateAdjustmentDialogState extends State<_CreateAdjustmentDialog> {
  final _form = GlobalKey<FormState>();
  final _amount = TextEditingController(),
      _reason = TextEditingController(),
      _date = TextEditingController();
  String? _staff;
  String _kind = 'allowance';
  final _hours = TextEditingController();
  Map<String, dynamic>? _overtimeBasis;
  bool _basisLoading = false;
  bool _basisError = false;
  int _basisRequestId = 0;
  Map<String, dynamic>? _overtimeUsage;
  bool _usageLoading = false;
  bool _usageLoadError = false;
  int _usageRequestId = 0;
  List<Map<String, dynamic>> _consentDocuments = const [];
  String? _consentDocumentId;
  bool _consentLoading = false;
  bool _consentLoadError = false;
  int _consentRequestId = 0;
  List<Map<String, dynamic>> _overtimeAssignments = const [];
  String? _overtimeAssignmentId;
  bool _assignmentsLoading = false;
  bool _assignmentsError = false;
  int _assignmentsRequestId = 0;
  @override
  void initState() {
    super.initState();
    final n = DateTime.now();
    _date.text =
        '${n.year.toString().padLeft(4, '0')}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    _amount.dispose();
    _reason.dispose();
    _date.dispose();
    _hours.dispose();
    super.dispose();
  }

  Future<void> _refreshOvertimeBasis() async {
    final requestId = ++_basisRequestId;
    if (_staff == null || _kind != 'overtime') {
      setState(() {
        _basisLoading = false;
        _basisError = false;
        _overtimeBasis = null;
      });
      return;
    }
    setState(() {
      _basisLoading = true;
      _basisError = false;
      _overtimeBasis = null;
    });
    try {
      final basis = await widget.loadOvertimeBasis(_staff!, _date.text.trim());
      if (mounted && requestId == _basisRequestId) {
        setState(() {
          final hasWages =
              basis['basic_salary'] != null &&
              basis['effective_monthly_wage'] != null;
          _overtimeBasis = hasWages ? basis : null;
          _basisError = !hasWages;
        });
      }
    } catch (_) {
      if (mounted && requestId == _basisRequestId) {
        setState(() {
          _overtimeBasis = null;
          _basisError = true;
        });
      }
    } finally {
      if (mounted && requestId == _basisRequestId) {
        setState(() => _basisLoading = false);
      }
    }
  }

  Future<void> _refreshOvertimeUsage() async {
    final requestId = ++_usageRequestId;
    final date = DateTime.tryParse(_date.text.trim());
    if (_staff == null || _kind != 'overtime' || date == null) {
      setState(() {
        _overtimeUsage = null;
        _usageLoading = false;
        _usageLoadError = false;
      });
      return;
    }
    setState(() {
      _overtimeUsage = null;
      _usageLoading = true;
      _usageLoadError = false;
    });
    try {
      final usage = await widget.loadOvertimeUsage(_staff!, date.year);
      if (mounted && requestId == _usageRequestId) {
        setState(() => _overtimeUsage = usage);
      }
    } catch (_) {
      if (mounted && requestId == _usageRequestId) {
        setState(() => _usageLoadError = true);
      }
    } finally {
      if (mounted && requestId == _usageRequestId) {
        setState(() => _usageLoading = false);
      }
    }
  }

  Future<void> _refreshConsentDocuments() async {
    final requestId = ++_consentRequestId;
    if (_staff == null || (_kind != 'deduction' && _kind != 'overtime')) {
      setState(() {
        _consentDocuments = const [];
        _consentDocumentId = null;
        _consentLoading = false;
        _consentLoadError = false;
      });
      return;
    }
    setState(() {
      _consentDocuments = const [];
      _consentDocumentId = null;
      _consentLoading = true;
      _consentLoadError = false;
    });
    try {
      final documents = _kind == 'overtime'
          ? await widget.loadOvertimeConsentDocuments(
              _staff!,
              _date.text.trim(),
            )
          : await widget.loadConsentDocuments(_staff!);
      if (mounted && requestId == _consentRequestId) {
        setState(() => _consentDocuments = documents);
      }
    } catch (_) {
      if (mounted && requestId == _consentRequestId) {
        setState(() {
          _consentDocuments = const [];
          _consentLoadError = true;
        });
      }
    } finally {
      if (mounted && requestId == _consentRequestId) {
        setState(() => _consentLoading = false);
      }
    }
  }

  Future<void> _refreshOvertimeAssignments() async {
    final requestId = ++_assignmentsRequestId;
    if (_staff == null ||
        _kind != 'overtime' ||
        DateTime.tryParse(_date.text.trim()) == null) {
      setState(() {
        _overtimeAssignments = const [];
        _overtimeAssignmentId = null;
        _assignmentsLoading = false;
        _assignmentsError = false;
      });
      return;
    }
    setState(() {
      _overtimeAssignments = const [];
      _overtimeAssignmentId = null;
      _assignmentsLoading = true;
      _assignmentsError = false;
    });
    try {
      final assignments = await widget.loadOvertimeAssignments(
        _staff!,
        _date.text.trim(),
      );
      if (mounted && requestId == _assignmentsRequestId) {
        setState(() => _overtimeAssignments = assignments);
      }
    } catch (_) {
      if (mounted && requestId == _assignmentsRequestId) {
        setState(() => _assignmentsError = true);
      }
    } finally {
      if (mounted && requestId == _assignmentsRequestId) {
        setState(() => _assignmentsLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(HrFinanceStrings.create),
    actionsOverflowDirection: VerticalDirection.down,
    actionsOverflowButtonSpacing: AppSpacing.xs,
    content: adminDialogFormContent(
      width: AppDimensions.dialogPickerWidth,
      child: Form(
        key: _form,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _staff,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: HrFinanceStrings.employee,
                ),
                items: [
                  for (final e in widget.employees)
                    DropdownMenuItem(value: e.id, child: Text(e.name)),
                ],
                validator: (v) =>
                    v == null ? HrFinanceStrings.selectEmployee : null,
                onChanged: (v) {
                  setState(() => _staff = v);
                  _refreshOvertimeBasis();
                  _refreshOvertimeUsage();
                  _refreshConsentDocuments();
                  _refreshOvertimeAssignments();
                },
              ),
              DropdownButtonFormField<String>(
                initialValue: _kind,
                isExpanded: true,
                decoration: InputDecoration(labelText: HrFinanceStrings.kind),
                items: [
                  for (final v in const [
                    'allowance',
                    'bonus',
                    'commission',
                    'overtime',
                    'deduction',
                  ])
                    DropdownMenuItem(
                      value: v,
                      child: Text(HrFinanceStrings.kindName(v)),
                    ),
                ],
                onChanged: (v) {
                  setState(() => _kind = v ?? _kind);
                  _refreshOvertimeBasis();
                  _refreshOvertimeUsage();
                  _refreshConsentDocuments();
                  _refreshOvertimeAssignments();
                },
              ),
              if (_kind == 'overtime') ...[
                if (_assignmentsLoading) const LinearProgressIndicator(),
                if (_assignmentsError)
                  TextButton.icon(
                    onPressed: _refreshOvertimeAssignments,
                    icon: const Icon(Icons.refresh, size: 16),
                    label: Text(HrFinanceStrings.overtimeAssignmentLoadError),
                  ),
                if (!_assignmentsLoading &&
                    !_assignmentsError &&
                    _overtimeAssignments.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Text(
                      HrFinanceStrings.overtimeAssignmentRequired,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                if (!_assignmentsLoading &&
                    !_assignmentsError &&
                    _overtimeAssignments.isNotEmpty)
                  DropdownButtonFormField<String>(
                    initialValue: _overtimeAssignmentId,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: HrFinanceStrings.overtimeAssignmentLabel,
                    ),
                    items: [
                      for (final assignment in _overtimeAssignments)
                        DropdownMenuItem(
                          value: '${assignment['id'] ?? ''}',
                          child: Text(
                            '${assignment['planned_hours'] ?? ''} h · ${assignment['reason'] ?? ''}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    validator: (value) => value == null
                        ? HrFinanceStrings.overtimeAssignmentRequired
                        : null,
                    onChanged: (value) {
                      setState(() {
                        _overtimeAssignmentId = value;
                        final matches = _overtimeAssignments.where(
                          (row) => '${row['id'] ?? ''}' == value,
                        );
                        if (matches.isNotEmpty) {
                          _hours.text =
                              '${matches.first['planned_hours'] ?? ''}';
                        }
                      });
                    },
                  ),
                TextFormField(
                  controller: _hours,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: AppLocale.instance.isArabic
                        ? 'ساعات العمل الإضافي'
                        : 'Overtime hours',
                  ),
                  onChanged: (_) => setState(() {}),
                  validator: (v) {
                    final n = double.tryParse(v ?? '');
                    if (n == null || n <= 0) {
                      return HrFinanceStrings.invalidNumber;
                    }
                    final matches = _overtimeAssignments.where(
                      (row) => '${row['id'] ?? ''}' == _overtimeAssignmentId,
                    );
                    final maxHours = matches.isEmpty
                        ? null
                        : double.tryParse('${matches.first['planned_hours']}');
                    if (maxHours != null && n > maxHours) {
                      return HrFinanceStrings.overtimeAssignmentHoursExceeded;
                    }
                    return null;
                  },
                ),
                if (_basisLoading) const LinearProgressIndicator(),
                if (_usageLoading) const LinearProgressIndicator(),
                if (_usageLoadError)
                  TextButton.icon(
                    onPressed: _refreshOvertimeUsage,
                    icon: const Icon(Icons.refresh, size: 16),
                    label: Text(HrFinanceStrings.overtimeUsageUnavailable),
                  ),
                if (_overtimeUsage != null)
                  Text(
                    HrFinanceStrings.overtimeAnnualHours
                        .replaceAll(
                          '{used}',
                          '${_overtimeUsage!['used_hours'] ?? 0}',
                        )
                        .replaceAll(
                          '{remaining}',
                          '${_overtimeUsage!['remaining_hours'] ?? 0}',
                        ),
                  ),
                if (_overtimeBasis != null)
                  Text(
                    '${AppLocale.instance.isArabic ? 'أجر الساعة الفعلي' : 'Effective hourly wage'} ${_overtimeBasis!['effective_hourly_rate']} + 50% ${AppLocale.instance.isArabic ? 'من الأساسي' : 'of basic'} = ${_overtimeBasis!['overtime_hourly_rate']} ${_overtimeBasis!['currency_code'] ?? ''}',
                  ),
                if (_overtimeBasis == null && !_basisLoading)
                  Text(
                    _basisError
                        ? (AppLocale.instance.isArabic
                              ? 'تعذر تحميل أساس الحساب. تحقق من صلاحية المالية والراتب الساري ثم أعد اختيار الموظف أو التاريخ.'
                              : 'Could not load the calculation basis. Check finance permission and effective compensation, then select the employee or date again.')
                        : (AppLocale.instance.isArabic
                              ? 'اختر موظفًا وراتبًا ساريًا في تاريخ الإضافي'
                              : 'Select an employee with compensation effective on this date'),
                  ),
                if (_needsOvertimeConsent) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.sm),
                    child: Text(
                      HrFinanceStrings.overtimeConsentRequired,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                  if (_activeWorkerConsentEventId != null)
                    Text(HrFinanceStrings.overtimeWorkerConsentActive),
                  if (_activeWorkerConsentEventId == null && _consentLoading)
                    const LinearProgressIndicator(),
                  if (_activeWorkerConsentEventId == null &&
                      !_consentLoading &&
                      _consentLoadError)
                    TextButton.icon(
                      onPressed: _refreshConsentDocuments,
                      icon: const Icon(Icons.refresh, size: 16),
                      label: Text(HrFinanceStrings.consentLoadError),
                    ),
                  if (_activeWorkerConsentEventId == null &&
                      !_consentLoading &&
                      !_consentLoadError &&
                      _consentDocuments.isEmpty)
                    Text(
                      HrFinanceStrings.overtimeConsentMissing,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  if (_activeWorkerConsentEventId == null &&
                      !_consentLoading &&
                      !_consentLoadError &&
                      _consentDocuments.isNotEmpty)
                    DropdownButtonFormField<String>(
                      initialValue: _consentDocumentId,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: HrFinanceStrings.selectConsentDocument,
                      ),
                      items: [
                        for (final document in _consentDocuments)
                          DropdownMenuItem(
                            value: '${document['id'] ?? ''}',
                            child: Text(
                              '${document['title'] ?? document['file_name'] ?? ''}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      validator: (value) =>
                          _needsOvertimeConsent && value == null
                          ? HrFinanceStrings.required
                          : null,
                      onChanged: (value) =>
                          setState(() => _consentDocumentId = value),
                    ),
                ],
              ],
              if (_kind == 'deduction') ...[
                if (_consentLoading) const LinearProgressIndicator(),
                if (!_consentLoading && _consentLoadError)
                  TextButton.icon(
                    onPressed: _refreshConsentDocuments,
                    icon: const Icon(Icons.refresh, size: 16),
                    label: Text(HrFinanceStrings.consentLoadError),
                  ),
                if (!_consentLoading &&
                    !_consentLoadError &&
                    _consentDocuments.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.sm),
                    child: Text(
                      HrFinanceStrings.consentDocumentMissing,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                if (!_consentLoading && !_consentLoadError)
                  DropdownButtonFormField<String>(
                    initialValue: _consentDocumentId,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: HrFinanceStrings.selectConsentDocument,
                    ),
                    items: [
                      for (final document in _consentDocuments)
                        DropdownMenuItem(
                          value: '${document['id'] ?? ''}',
                          child: Text(
                            '${document['title'] ?? document['file_name'] ?? ''}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    validator: (value) =>
                        value == null ? HrFinanceStrings.required : null,
                    onChanged: _consentDocuments.isEmpty
                        ? null
                        : (value) => setState(() => _consentDocumentId = value),
                  ),
              ],
              TextFormField(
                controller: _amount,
                readOnly: _kind == 'overtime',
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(labelText: HrFinanceStrings.amount),
                validator: (v) {
                  if (_kind == 'overtime') {
                    return _computedOvertime == null
                        ? HrFinanceStrings.invalidNumber
                        : null;
                  }
                  final n = double.tryParse(v ?? '');
                  return n == null || n <= 0
                      ? HrFinanceStrings.invalidNumber
                      : null;
                },
              ),
              TextFormField(
                controller: _date,
                decoration: InputDecoration(
                  labelText: HrFinanceStrings.effectiveDate,
                ),
                onChanged: (_) {
                  _refreshOvertimeBasis();
                  _refreshOvertimeUsage();
                  _refreshConsentDocuments();
                  _refreshOvertimeAssignments();
                  setState(() {});
                },
                validator: (v) => DateTime.tryParse(v ?? '') == null
                    ? HrFinanceStrings.required
                    : null,
              ),
              TextFormField(
                controller: _reason,
                maxLines: 3,
                decoration: InputDecoration(labelText: HrFinanceStrings.reason),
                validator: (v) => v == null || v.trim().isEmpty
                    ? HrFinanceStrings.required
                    : null,
              ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(HrFinanceStrings.cancel),
      ),
      FilledButton(
        onPressed: () {
          if (_kind == 'deduction' && (_consentLoading || _consentLoadError)) {
            return;
          }
          if (_kind == 'overtime' &&
              (_assignmentsLoading ||
                  _assignmentsError ||
                  _overtimeAssignmentId == null ||
                  _usageLoading ||
                  _usageLoadError ||
                  _overtimeUsage == null ||
                  (_needsOvertimeConsent &&
                      _activeWorkerConsentEventId == null &&
                      (_consentLoading ||
                          _consentLoadError ||
                          _consentDocuments.isEmpty)))) {
            return;
          }
          if (!_form.currentState!.validate()) return;
          Navigator.pop(
            context,
            _AdjustmentDraft(
              _staff!,
              _kind,
              _kind == 'overtime'
                  ? _computedOvertime!
                  : double.parse(_amount.text),
              _kind == 'overtime'
                  ? 'hours=${_hours.text}; basic=${_overtimeBasis!['basic_salary']}; effective_wage=${_overtimeBasis!['effective_monthly_wage']}; formula=actual_hourly+0.5*basic_hourly; ${_reason.text.trim()}'
                  : _reason.text.trim(),
              _date.text.trim(),
              (_kind == 'deduction' || _needsOvertimeConsent) &&
                      _activeWorkerConsentEventId == null
                  ? _consentDocumentId
                  : null,
              _needsOvertimeConsent ? _activeWorkerConsentEventId : null,
              _kind == 'overtime' ? _overtimeAssignmentId : null,
              _kind == 'overtime' ? double.parse(_hours.text.trim()) : null,
            ),
          );
        },
        child: Text(HrFinanceStrings.save),
      ),
    ],
  );

  double? get _computedOvertime {
    final hours = double.tryParse(_hours.text.trim());
    final basic = double.tryParse('${_overtimeBasis?['basic_salary']}');
    final effective = double.tryParse(
      '${_overtimeBasis?['effective_monthly_wage']}',
    );
    if (hours == null) return null;
    return HrSaudiOvertimeCalculator.amount(
      hours: hours,
      basicMonthlyWage: basic,
      effectiveMonthlyWage: effective,
    );
  }

  bool get _needsOvertimeConsent {
    if (_kind != 'overtime') return false;
    final hours = double.tryParse(_hours.text.trim());
    final remaining = double.tryParse('${_overtimeUsage?['remaining_hours']}');
    return hours != null && remaining != null && hours > remaining;
  }

  String? get _activeWorkerConsentEventId {
    final id = _overtimeUsage?['overtime_worker_consent_event_id']
        ?.toString()
        .trim();
    return id == null || id.isEmpty ? null : id;
  }
}

class _CourtJudgmentDraft {
  const _CourtJudgmentDraft({
    required this.judgmentDate,
    required this.awardAmount,
    required this.documentId,
    required this.note,
  });
  final String judgmentDate, documentId, note;
  final double awardAmount;
}

class _CourtJudgmentDialog extends StatefulWidget {
  const _CourtJudgmentDialog({
    required this.staffId,
    required this.loadDocuments,
  });
  final String staffId;
  final Future<List<Map<String, dynamic>>> Function(String staffId)
  loadDocuments;

  @override
  State<_CourtJudgmentDialog> createState() => _CourtJudgmentDialogState();
}

class _CourtJudgmentDialogState extends State<_CourtJudgmentDialog> {
  final _form = GlobalKey<FormState>();
  final _date = TextEditingController();
  final _award = TextEditingController();
  final _note = TextEditingController();
  late final Future<List<Map<String, dynamic>>> _documents;
  String? _documentId;

  @override
  void initState() {
    super.initState();
    final today = DateTime.now();
    _date.text =
        '${today.year.toString().padLeft(4, '0')}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
    _documents = widget.loadDocuments(widget.staffId);
  }

  @override
  void dispose() {
    _date.dispose();
    _award.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final today = DateTime.now();
    final selected = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(_date.text) ?? today,
      firstDate: DateTime(2000),
      lastDate: DateTime(today.year, today.month, today.day),
    );
    if (selected != null) setState(() => _date.text = _isoDate(selected));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(HrFinanceStrings.recordCourtJudgment),
    content: adminDialogFormContent(
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _documents,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Text(HrFinanceStrings.article91EvidenceMissing);
          }
          final documents = snapshot.data ?? const [];
          if (documents.isEmpty) {
            return Text(HrFinanceStrings.courtJudgmentDocumentMissing);
          }
          _documentId ??= '${documents.first['id']}';
          return Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(HrFinanceStrings.courtJudgmentSummary),
                const SizedBox(height: AppSpacing.sm),
                DropdownButtonFormField<String>(
                  initialValue: _documentId,
                  decoration: InputDecoration(
                    labelText: HrFinanceStrings.courtJudgmentDocument,
                  ),
                  items: [
                    for (final document in documents)
                      DropdownMenuItem(
                        value: '${document['id']}',
                        child: Text(
                          '${document['title'] ?? document['file_name'] ?? ''}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (value) => setState(() => _documentId = value),
                ),
                const SizedBox(height: AppSpacing.sm),
                TextFormField(
                  controller: _date,
                  readOnly: true,
                  onTap: _pickDate,
                  decoration: InputDecoration(
                    labelText: HrFinanceStrings.courtJudgmentDate,
                    hintText: 'YYYY-MM-DD',
                    suffixIcon: IconButton(
                      tooltip: HrFinanceStrings.courtJudgmentDate,
                      onPressed: _pickDate,
                      icon: const AppIcon(
                        AppIcons.calendar01,
                        size: AppSizes.px18,
                      ),
                    ),
                  ),
                  validator: (value) => DateTime.tryParse(value ?? '') == null
                      ? HrFinanceStrings.required
                      : null,
                ),
                const SizedBox(height: AppSpacing.sm),
                TextFormField(
                  controller: _award,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: HrFinanceStrings.employerCourtAward,
                    suffixText: HrFinanceStrings.currency,
                  ),
                  validator: (value) {
                    final amount = double.tryParse(value?.trim() ?? '');
                    return amount == null || !amount.isFinite || amount < 0
                        ? HrFinanceStrings.invalidNumber
                        : null;
                  },
                ),
                const SizedBox(height: AppSpacing.sm),
                TextFormField(
                  controller: _note,
                  maxLines: 2,
                  decoration: InputDecoration(labelText: HrFinanceStrings.note),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? HrFinanceStrings.required
                      : null,
                ),
              ],
            ),
          );
        },
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(HrFinanceStrings.cancel),
      ),
      FilledButton(
        onPressed: () {
          if (_form.currentState?.validate() != true || _documentId == null) {
            return;
          }
          Navigator.pop(
            context,
            _CourtJudgmentDraft(
              judgmentDate: _date.text.trim(),
              awardAmount: double.parse(_award.text.trim()),
              documentId: _documentId!,
              note: _note.text.trim(),
            ),
          );
        },
        child: Text(HrFinanceStrings.save),
      ),
    ],
  );
}

class _RefundPaymentDraft {
  const _RefundPaymentDraft({
    required this.amount,
    required this.paidOn,
    required this.documentId,
    required this.note,
  });
  final double amount;
  final String paidOn, documentId, note;
}

class _RefundPaymentDialog extends StatefulWidget {
  const _RefundPaymentDialog({
    required this.staffId,
    required this.due,
    required this.judgmentDate,
    required this.loadDocuments,
  });
  final String staffId;
  final double due;
  final String judgmentDate;
  final Future<List<Map<String, dynamic>>> Function(String staffId)
  loadDocuments;

  @override
  State<_RefundPaymentDialog> createState() => _RefundPaymentDialogState();
}

class _RefundPaymentDialogState extends State<_RefundPaymentDialog> {
  final _form = GlobalKey<FormState>();
  final _date = TextEditingController();
  final _amount = TextEditingController();
  final _note = TextEditingController();
  late final Future<List<Map<String, dynamic>>> _documents;
  String? _documentId;

  @override
  void initState() {
    super.initState();
    final today = DateTime.now();
    _date.text =
        '${today.year.toString().padLeft(4, '0')}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
    _amount.text = widget.due.toStringAsFixed(2);
    _documents = widget.loadDocuments(widget.staffId);
  }

  @override
  void dispose() {
    _date.dispose();
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final today = DateTime.now();
    final parsedJudgment = DateTime.tryParse(widget.judgmentDate);
    final firstDate = parsedJudgment == null
        ? DateTime(2000)
        : DateTime(
            parsedJudgment.year,
            parsedJudgment.month,
            parsedJudgment.day,
          );
    final selected = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(_date.text) ?? today,
      firstDate: firstDate,
      lastDate: DateTime(today.year, today.month, today.day),
    );
    if (selected != null) setState(() => _date.text = _isoDate(selected));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(HrFinanceStrings.recordRefundPayment),
    content: adminDialogFormContent(
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _documents,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Text(HrFinanceStrings.refundPaymentDocumentMissing);
          }
          final documents = snapshot.data ?? const [];
          if (documents.isEmpty) {
            return Text(HrFinanceStrings.refundPaymentDocumentMissing);
          }
          _documentId ??= '${documents.first['id']}';
          return Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: _documentId,
                  decoration: InputDecoration(
                    labelText: HrFinanceStrings.refundPaymentDocument,
                  ),
                  items: [
                    for (final document in documents)
                      DropdownMenuItem(
                        value: '${document['id']}',
                        child: Text(
                          '${document['title'] ?? document['file_name'] ?? ''}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (value) => setState(() => _documentId = value),
                ),
                const SizedBox(height: AppSpacing.sm),
                TextFormField(
                  controller: _date,
                  readOnly: true,
                  onTap: _pickDate,
                  decoration: InputDecoration(
                    labelText: HrFinanceStrings.paidOn,
                    hintText: 'YYYY-MM-DD',
                    suffixIcon: IconButton(
                      tooltip: HrFinanceStrings.paidOn,
                      onPressed: _pickDate,
                      icon: const AppIcon(
                        AppIcons.calendar01,
                        size: AppSizes.px18,
                      ),
                    ),
                  ),
                  validator: (value) => DateTime.tryParse(value ?? '') == null
                      ? HrFinanceStrings.required
                      : null,
                ),
                const SizedBox(height: AppSpacing.sm),
                TextFormField(
                  controller: _amount,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: HrFinanceStrings.amount,
                    suffixText: HrFinanceStrings.currency,
                  ),
                  validator: (value) {
                    final amount = double.tryParse(value?.trim() ?? '');
                    return amount == null ||
                            !amount.isFinite ||
                            amount <= 0 ||
                            amount > widget.due
                        ? HrFinanceStrings.invalidNumber
                        : null;
                  },
                ),
                const SizedBox(height: AppSpacing.sm),
                TextFormField(
                  controller: _note,
                  maxLines: 2,
                  decoration: InputDecoration(labelText: HrFinanceStrings.note),
                ),
              ],
            ),
          );
        },
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(HrFinanceStrings.cancel),
      ),
      FilledButton(
        onPressed: () {
          if (_form.currentState?.validate() != true || _documentId == null) {
            return;
          }
          Navigator.pop(
            context,
            _RefundPaymentDraft(
              amount: double.parse(_amount.text.trim()),
              paidOn: _date.text.trim(),
              documentId: _documentId!,
              note: _note.text.trim(),
            ),
          );
        },
        child: Text(HrFinanceStrings.save),
      ),
    ],
  );
}

String _isoDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
