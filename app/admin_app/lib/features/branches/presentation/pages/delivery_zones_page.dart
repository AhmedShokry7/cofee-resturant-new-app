import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/models/admin_branch.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/shared/widgets/app_icon.dart';
import 'package:admin_app/shared/widgets/admin_status_badge.dart';
import 'package:admin_app/core/search/admin_search_controller.dart';
import 'package:admin_app/features/branches/di/branches_dependencies.dart';
import 'package:admin_app/features/branches/domain/repositories/branch_repository.dart';
import 'package:admin_app/features/branches/presentation/manager/admin_branch_cubit.dart';
import 'package:admin_app/features/branches/presentation/manager/admin_branch_state.dart';
import 'package:admin_app/features/branches/presentation/widgets/branch_data_dialog.dart';
import 'package:admin_app/features/branches/presentation/widgets/branch_delivery_settings_dialog.dart';
import 'package:admin_app/shared/widgets/admin_page_frame.dart';
import 'package:admin_app/shared/widgets/admin_page_header.dart';
import 'package:admin_app/shared/widgets/admin_state_view.dart';

/// A direct entry point to delivery coverage, without first opening a branch's
/// actions menu. Zones remain managed in the context of their branch.
class DeliveryZonesPage extends StatefulWidget {
  const DeliveryZonesPage({
    super.key,
    required this.searchController,
    this.repository,
    this.cubit,
    this.isShown = true,
  });

  final AdminSearchController searchController;
  final BranchRepository? repository;
  final AdminBranchCubit? cubit;
  final bool isShown;

  @override
  State<DeliveryZonesPage> createState() => _DeliveryZonesPageState();
}

class _DeliveryZonesPageState extends State<DeliveryZonesPage>
    with WidgetsBindingObserver {
  late final AdminBranchCubit _cubit;
  late final bool _ownsCubit;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _ownsCubit = widget.cubit == null;
    _cubit =
        widget.cubit ??
        AdminBranchCubit(
          repository: widget.repository ?? BranchesDependencies.repository,
        );
    WidgetsBinding.instance.addObserver(this);
    if (_ownsCubit) {
      if (widget.isShown) {
        _cubit.startLiveUpdates();
        _cubit.load();
      } else {
        _cubit.setShown(false);
      }
    }
    widget.searchController.bind(_onSearch);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_ownsCubit && widget.isShown && state == AppLifecycleState.resumed) {
      unawaited(_cubit.refresh());
    }
  }

  @override
  void didUpdateWidget(DeliveryZonesPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    widget.searchController.bind(_onSearch);
    if (_ownsCubit && widget.isShown != oldWidget.isShown) {
      _cubit.setShown(widget.isShown);
    }
  }

  @override
  void dispose() {
    widget.searchController.bind(null);
    WidgetsBinding.instance.removeObserver(this);
    if (_ownsCubit) _cubit.close();
    super.dispose();
  }

  void _onSearch(String query) => setState(() => _query = query.trim());

  List<AdminBranch> _filtered(List<AdminBranch> branches) {
    final query = _query.toLowerCase();
    if (query.isEmpty) return branches;
    return branches
        .where((branch) {
          return branch.nameAr.toLowerCase().contains(query) ||
              branch.nameEn.toLowerCase().contains(query) ||
              branch.code.toLowerCase().contains(query) ||
              branch.address.toLowerCase().contains(query);
        })
        .toList(growable: false);
  }

  Future<void> _openZones(AdminBranch branch) async {
    await showBranchDeliverySettingsDialog(
      context: context,
      branch: branch,
      onEditBranch: () => _editBranch(branch),
    );
    if (mounted) await _cubit.refresh();
  }

  Future<void> _editBranch(AdminBranch branch) async {
    await showBranchEditDialog(context: context, cubit: _cubit, branch: branch);
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider<AdminBranchCubit>.value(
      value: _cubit,
      child: BlocBuilder<AdminBranchCubit, AdminBranchState>(
        builder: (context, state) {
          if (state.isLoading && !state.hasBranches) {
            return const AdminLoadingView();
          }
          if (state.status == AdminBranchStatus.failure && !state.hasBranches) {
            return AdminFailureView(
              message: state.errorMessage,
              onRetry: _cubit.load,
            );
          }
          final branches = _filtered(state.branches);
          return AdminPageFrame(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AdminPageHeader(
                  title: S.deliveryZones,
                  subtitle: S.branchesDescription,
                ),
                const SizedBox(height: 20),
                if (state.errorMessage != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(state.errorMessage!),
                  ),
                Expanded(
                  child: branches.isEmpty
                      ? Center(
                          child: Text(
                            _query.isEmpty
                                ? S.branchesEmptyHint
                                : S.branchesNoMatches,
                            textAlign: TextAlign.center,
                          ),
                        )
                      : LayoutBuilder(
                          builder: (context, constraints) {
                            final columns = constraints.maxWidth >= 1050
                                ? 3
                                : constraints.maxWidth >= 650
                                ? 2
                                : 1;
                            final cardWidth =
                                (constraints.maxWidth - (columns - 1) * 14) /
                                columns;
                            final ratio = (cardWidth / 205).clamp(1.35, 2.25);
                            return GridView.builder(
                              key: const Key('delivery-zone-branch-grid'),
                              padding: const EdgeInsets.only(bottom: 20),
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: columns,
                                    crossAxisSpacing: 14,
                                    mainAxisSpacing: 14,
                                    childAspectRatio: ratio,
                                  ),
                              itemCount: branches.length,
                              itemBuilder: (context, index) {
                                final branch = branches[index];
                                return _DeliveryZoneBranchCard(
                                  key: Key('delivery-zone-branch-${branch.id}'),
                                  branch: branch,
                                  onTap: () => _openZones(branch),
                                );
                              },
                            );
                          },
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _DeliveryZoneBranchCard extends StatelessWidget {
  const _DeliveryZoneBranchCard({
    super.key,
    required this.branch,
    required this.onTap,
  });

  final AdminBranch branch;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final muted = dark ? AppColor.darkTextSecondary : AppColor.adminMuted;
    final title = branch.nameFor(AppLocale.instance.language);

    return Material(
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: InkWell(
        key: const Key('delivery-zone-branch-card-tap'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(
              color: dark ? AppColor.darkBorder : AppColor.adminCardBorder,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: dark
                          ? AppColor.darkSurfaceContainer
                          : AppColor.adminAccentSurface,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: Center(
                      child: AppIcon(
                        AppIcons.deliveryTruck01,
                        size: 21,
                        color: dark ? AppColor.darkText : AppColor.adminAccent,
                      ),
                    ),
                  ),
                  const Spacer(),
                  AdminStatusBadge(
                    label: branch.isActive ? S.active : S.inactive,
                    color: branch.isActive
                        ? AppColor.trendPositive
                        : AppColor.adminMuted,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: dark ? AppColor.darkText : AppColor.adminHeading,
                  fontSize: AppFontSizes.size13,
                  fontWeight: AppFontWeights.bold,
                  height: AppTextHeights.line1_5,
                ),
              ),
              Text(
                branch.code,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: muted,
                  fontSize: AppFontSizes.size9,
                  height: AppTextHeights.line1_5,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.topStart,
                  child: Text(
                    branch.address,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: muted,
                      fontSize: AppFontSizes.size10,
                      height: AppTextHeights.line1_5,
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  AppIcon(AppIcons.mapPin, size: 15, color: muted),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      S.branchesZonesValue(branch.zoneCount),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: dark ? AppColor.darkText : AppColor.adminBody,
                        fontSize: AppFontSizes.size10,
                        fontWeight: AppFontWeights.semiBold,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  AppIcon(
                    AppIcons.arrowRight01,
                    size: 17,
                    color: AppColor.adminAccent,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
