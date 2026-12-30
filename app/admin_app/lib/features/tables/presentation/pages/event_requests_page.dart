import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/features/tables/presentation/manager/dining_tables_cubit.dart';
import 'package:admin_app/features/tables/presentation/manager/dining_tables_state.dart';
import 'package:admin_app/features/tables/presentation/widgets/customer_event_requests_panel.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/shared/widgets/app_icon.dart';
import 'package:admin_app/features/tables/presentation/widgets/dining_messages.dart';
import 'package:admin_app/shared/widgets/admin_inline_error.dart';
import 'package:admin_app/shared/widgets/admin_page_frame.dart';
import 'package:admin_app/shared/widgets/admin_page_header.dart';
import 'package:admin_app/shared/widgets/admin_read_only_hint.dart';
import 'package:admin_app/shared/widgets/admin_state_view.dart';

/// طلبات الحجز للمناسبات: يراجعها الفرع، فيعرض سعرًا ويقترح موعدًا، والحجز
/// يتأكد بعد موافقة العميل.
class EventRequestsPage extends StatefulWidget {
  const EventRequestsPage({super.key, this.cubit, this.canManage = false});

  static const String routeName = '/event-requests';

  final DiningTablesCubit? cubit;
  final bool canManage;

  @override
  State<EventRequestsPage> createState() => _EventRequestsPageState();
}

enum _EventRequestSection { review, upcoming, archive }

class _EventRequestsPageState extends State<EventRequestsPage> {
  late final DiningTablesCubit _cubit;
  _EventRequestSection _section = _EventRequestSection.review;
  late final bool _ownsCubit;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _ownsCubit = widget.cubit == null;
    _cubit = widget.cubit ?? DiningTablesCubit();
    if (_ownsCubit) {
      _cubit.loadEventRequests();
    } else {
      _cubit.refreshEventRequests();
    }
    _refreshTimer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted) _cubit.refreshEventRequests();
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    if (_ownsCubit) _cubit.close();
    super.dispose();
  }

  Widget _sectionTab({
    required String keyName,
    required String label,
    required IconData icon,
    required bool selected,
    required bool compact,
    required VoidCallback onTap,
  }) => Expanded(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.xl),
          child: AnimatedContainer(
            key: Key(keyName),
            duration: AppMotion.fast,
            curve: AppMotion.standard,
            decoration: BoxDecoration(
              color: selected ? AppColor.primaryColor : Colors.transparent,
              borderRadius: BorderRadius.circular(AppRadius.xl),
            ),
            child: Center(
              child: compact
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppIcon(
                          icon,
                          size: 15,
                          color: selected
                              ? AppColor.whiteColor
                              : AppColor.adminBody,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: selected
                                ? AppColor.whiteColor
                                : AppColor.adminBody,
                            fontSize: AppFontSizes.size10,
                            fontWeight: selected
                                ? AppFontWeights.semiBold
                                : AppFontWeights.medium,
                            height: 1.1,
                          ),
                        ),
                      ],
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppIcon(
                          icon,
                          size: 16,
                          color: selected
                              ? AppColor.whiteColor
                              : AppColor.adminBody,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Flexible(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: selected
                                  ? AppColor.whiteColor
                                  : AppColor.adminBody,
                              fontSize: AppFontSizes.size11,
                              fontWeight: selected
                                  ? AppFontWeights.semiBold
                                  : AppFontWeights.medium,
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
  );

  @override
  Widget build(BuildContext context) {
    return BlocProvider<DiningTablesCubit>.value(
      value: _cubit,
      child: BlocBuilder<DiningTablesCubit, DiningTablesState>(
        builder: (context, state) {
          if (state.isLoading && !state.hasData) {
            return const AdminLoadingView();
          }
          if (state.isFailure && !state.hasData) {
            return AdminFailureView(
              message: diningLoadErrorMessage(state.loadFailure),
              onRetry: _cubit.load,
            );
          }
          final now = DateTime.now();
          final reviewRequests = state.eventRequests
              .where(
                (row) => const {
                  'pending',
                  'quoted',
                  'quote_declined',
                }.contains(row['status']),
              )
              .toList(growable: false);
          final upcomingRequests = state.eventRequests
              .where((row) {
                if (row['status'] != 'confirmed') return false;
                final end = DateTime.tryParse('${row['quoted_end_at'] ?? ''}')
                    ?.toLocal();
                final start = DateTime.tryParse(
                  '${row['quoted_start_at'] ?? ''}',
                )?.toLocal();
                return (end ?? start)?.isAfter(now) ?? false;
              })
              .toList(growable: false);
          final archivedRequests = state.eventRequests
              .where((row) {
                final status = '${row['status'] ?? ''}';
                if (status == 'rejected' || status == 'cancelled') return true;
                if (status != 'confirmed') return false;
                final end = DateTime.tryParse('${row['quoted_end_at'] ?? ''}')
                    ?.toLocal();
                final start = DateTime.tryParse(
                  '${row['quoted_start_at'] ?? ''}',
                )?.toLocal();
                return !((end ?? start)?.isAfter(now) ?? false);
              })
              .toList(growable: false);
          final visibleRequests = switch (_section) {
            _EventRequestSection.review => reviewRequests,
            _EventRequestSection.upcoming => upcomingRequests,
            _EventRequestSection.archive => archivedRequests,
          };
          final pageContent = <Widget>[
            AdminPageHeader(
              title: S.eventRequests,
              subtitle: S.eventRequestsSubtitle,
              footer: widget.canManage
                  ? null
                  : AdminReadOnlyHint(message: S.eventRequestsReadOnly),
            ),
            if (state.loadFailure != null) ...[
              const SizedBox(height: AppSizes.px8),
              AdminInlineError(
                message: diningLoadErrorMessage(state.loadFailure),
                onRetry: _cubit.refreshEventRequests,
              ),
            ],
            if (state.eventRequestsLoadFailed) ...[
              const SizedBox(height: AppSizes.px8),
              AdminInlineError(
                message: S.eventRequestsLoadFailed,
                onRetry: _cubit.refreshEventRequests,
              ),
            ],
            const SizedBox(height: AppSizes.px14),
            LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 540;
                return Container(
                  key: const Key('event-request-sections'),
                  height: 52,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 3,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: AppColor.lightGreyColor,
                    border: Border.all(color: AppColor.adminControlBorder),
                    borderRadius: BorderRadius.circular(AppRadius.xxl),
                  ),
                  child: Row(
                    children: [
                      _sectionTab(
                        keyName: 'event-request-review',
                        label:
                            '${S.eventRequestsReview} (${reviewRequests.length})',
                        icon: AppIcons.clipboard,
                        selected: _section == _EventRequestSection.review,
                        compact: compact,
                        onTap: () => setState(
                          () => _section = _EventRequestSection.review,
                        ),
                      ),
                      _sectionTab(
                        keyName: 'event-request-upcoming',
                        label:
                            '${S.eventRequestsUpcoming} (${upcomingRequests.length})',
                        icon: AppIcons.calendar01,
                        selected: _section == _EventRequestSection.upcoming,
                        compact: compact,
                        onTap: () => setState(
                          () => _section = _EventRequestSection.upcoming,
                        ),
                      ),
                      _sectionTab(
                        keyName: 'event-request-archive',
                        label:
                            '${S.eventRequestsArchive} (${archivedRequests.length})',
                        icon: AppIcons.archive,
                        selected: _section == _EventRequestSection.archive,
                        compact: compact,
                        onTap: () => setState(
                          () => _section = _EventRequestSection.archive,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: AppSizes.px14),
          ];
          final requestsPanel = CustomerEventRequestsPanel(
            key: ValueKey(_section),
            requests: visibleRequests,
            emptyMessage: switch (_section) {
              _EventRequestSection.review => S.eventRequestsEmpty,
              _EventRequestSection.upcoming => S.eventRequestsUpcomingEmpty,
              _EventRequestSection.archive => S.eventRequestsArchiveEmpty,
            },
            tables: state.tables,
            canManage: widget.canManage,
            onOffer: _cubit.offerEventRequest,
            onReject: _cubit.rejectEventRequest,
            onDelete: _cubit.deleteEventRequest,
          );
          return AdminPageFrame(
            child: LayoutBuilder(
              builder: (context, constraints) {
                if (!constraints.hasBoundedHeight) {
                  return SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [...pageContent, requestsPanel],
                    ),
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ...pageContent,
                    Expanded(
                      child: visibleRequests.isEmpty
                          ? requestsPanel
                          : SingleChildScrollView(child: requestsPanel),
                    ),
                  ],
                );
              },
            ),
          );
        },
      ),
    );
  }
}
