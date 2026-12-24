import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/branch/data/model/branch_model.dart';
import 'package:new_coffee/features/branch/presentation/manager/branch/branch_cubit.dart';
import 'package:new_coffee/core/theme/tokens.dart';

/// Branch picker shown in checkout.
///
/// D1 makes the branch an explicit customer choice, so this never silently
/// defaults to the first branch. Until one is chosen, branch-specific prices
/// and availability stay on their base values.
class BranchSelector extends StatelessWidget {
  const BranchSelector({super.key});

  @override
  Widget build(BuildContext context) {
    try {
      context.read<BranchCubit>();
    } catch (_) {
      // Isolated widget tests and previews may render the header without the
      // global branch provider. The selector is optional chrome there.
      return const SizedBox.shrink();
    }
    return BlocBuilder<BranchCubit, BranchState>(
      builder: (context, state) {
        final selected = state.selected;
        final branchName = state.isLoading && selected == null
            ? '…'
            : state.error != null && state.branches.isEmpty
            ? S.retry
            : selected?.name ?? S.chooseBranch;
        final maxWidth = (MediaQuery.sizeOf(context).width * 0.46)
            .clamp(AppSizes.px140, AppSizes.px200)
            .toDouble();
        return Semantics(
          button: true,
          enabled: !state.isLoading,
          label: S.pickupBranch,
          value: branchName,
          excludeSemantics: true,
          child: GestureDetector(
            onTap: state.isLoading ? null : () => choose(context),
            behavior: HitTestBehavior.opaque,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: maxWidth,
                minHeight: AppSizes.px42,
              ),
              child: Container(
                padding: EdgeInsetsDirectional.only(
                  start: AppSpacing.sm,
                  end: AppSpacing.sm,
                  top: AppSpacing.xs,
                  bottom: AppSpacing.xs,
                ),
                decoration: BoxDecoration(
                  color: AppColor.cardSurface,
                  borderRadius: BorderRadius.circular(AppRadius.r12),
                  border: Border.all(color: AppColor.borderColor),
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
                      child: Icon(
                        AppIcons.store,
                        size: AppSizes.px16,
                        color: AppColor.primaryColor,
                      ),
                    ),
                    SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        branchName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppFonts.semiBold14(context).copyWith(
                          color: selected == null
                              ? AppColor.greyColor
                              : AppColor.textPrimary,
                        ),
                      ),
                    ),
                    SizedBox(width: AppSpacing.xs),
                    Icon(
                      AppIcons.arrowDown,
                      size: AppSizes.px16,
                      color: AppColor.greyColor,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  static Future<void> choose(BuildContext context) async {
    final cubit = context.read<BranchCubit>();
    if (cubit.state.error != null ||
        cubit.state.branches.isEmpty ||
        cubit.state.isLoading) {
      await cubit.load();
      if (!context.mounted) return;
      if (cubit.state.error != null || cubit.state.branches.isEmpty) return;
      if (cubit.state.selected != null) return;
    }
    final state = cubit.state;
    final chosen = await showModalBottomSheet<Branch?>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final branch in state.branches)
              ListTile(
                title: Text(branch.name),
                subtitle: branch.address == null ? null : Text(branch.address!),
                trailing: branch.id == state.selected?.id
                    ? Icon(AppIcons.checkmark, color: AppColor.primaryColor)
                    : null,
                onTap: () => Navigator.of(sheetContext).pop(branch),
              ),
          ],
        ),
      ),
    );
    if (chosen != null) await cubit.select(chosen);
  }
}
