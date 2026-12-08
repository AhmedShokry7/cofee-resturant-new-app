import 'package:material_ui/material_ui.dart';

import 'package:admin_app/app_dependencies.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/delivery_zones/delivery_zone_repository.dart';
import 'package:admin_app/core/error/admin_error_message.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/models/admin_branch.dart';
import 'package:admin_app/core/models/admin_delivery_zone.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/core/utils/formatters.dart';
import 'package:admin_app/core/utils/localized_digits.dart';
import 'package:admin_app/shared/widgets/currency_icon.dart';
import 'package:admin_app/shared/widgets/delivery_zone_form_dialog.dart';
import 'package:admin_app/shared/widgets/admin_create_button.dart';

Future<void> showBranchDeliverySettingsDialog({
  required BuildContext context,
  required AdminBranch branch,
  required VoidCallback onEditBranch,
}) => showDialog<void>(
  context: context,
  builder: (context) =>
      BranchDeliverySettingsDialog(branch: branch, onEditBranch: onEditBranch),
);

/// Delivery zones are managed in the context of the branch they serve.
class BranchDeliverySettingsDialog extends StatefulWidget {
  const BranchDeliverySettingsDialog({
    super.key,
    required this.branch,
    required this.onEditBranch,
    this.repository,
  });

  final AdminBranch branch;
  final VoidCallback onEditBranch;
  final DeliveryZoneRepository? repository;

  @override
  State<BranchDeliverySettingsDialog> createState() =>
      _BranchDeliverySettingsDialogState();
}

class _BranchDeliverySettingsDialogState
    extends State<BranchDeliverySettingsDialog> {
  late final DeliveryZoneRepository _repository;
  List<AdminDeliveryZone> _zones = const [];
  Map<String, Set<String>> _assignments = const {};
  bool _loading = true;
  bool _saving = false;
  String? _error;

  AdminBranch get _branch => widget.branch;

  List<AdminDeliveryZone> get _branchZones => _zones
      .where((zone) => _assignments[zone.id]?.contains(_branch.id) ?? false)
      .toList(growable: false);

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? AppDependencies.deliveryZones;
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _repository.loadZones(),
        _repository.loadZoneBranches(),
      ]);
      final assignments = <String, Set<String>>{};
      for (final row in results[1] as List<Map<String, dynamic>>) {
        assignments
            .putIfAbsent('${row['zone_id']}', () => <String>{})
            .add('${row['branch_id']}');
      }
      if (!mounted) return;
      setState(() {
        _zones = results[0] as List<AdminDeliveryZone>;
        _assignments = assignments;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = adminErrorMessage(error);
      });
    }
  }

  Future<void> _editZone([AdminDeliveryZone? initial]) async {
    if (_branch.latitude == null || _branch.longitude == null) return;
    final zone = await showDialog<AdminDeliveryZone>(
      context: context,
      builder: (context) => DeliveryZoneFormDialog(
        initial: initial,
        defaultLatitude: _branch.latitude,
        defaultLongitude: _branch.longitude,
        branchAddress: _branch.address,
      ),
    );
    if (zone == null || !mounted) return;
    setState(() => _saving = true);
    try {
      await _repository.saveForBranch(branchId: _branch.id, zone: zone);
      await _load();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = adminErrorMessage(error);
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _deleteZone(AdminDeliveryZone zone) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(S.zoneDeleteTitle),
        content: Text(S.zoneDeleteBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(S.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(S.delete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _saving = true);
    try {
      final outcome = await _repository.deleteForBranch(
        branchId: _branch.id,
        zoneId: zone.id,
      );
      await _load();
      if (outcome == 'has_orders' && mounted) {
        setState(() => _error = S.zoneHasOrdersCannotDelete);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = adminErrorMessage(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _toggleZone(AdminDeliveryZone zone) async {
    setState(() => _saving = true);
    try {
      await _repository.saveForBranch(
        branchId: _branch.id,
        zone: zone.copyWith(isActive: !zone.isActive),
      );
      await _load();
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = adminErrorMessage(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = AppLocale.instance.isArabic;
    final width = MediaQuery.sizeOf(context).width;
    final height = MediaQuery.sizeOf(context).height;
    final zones = _branchZones;
    final activeCount = zones.where((zone) => zone.isActive).length;

    return Dialog(
      insetPadding: const EdgeInsets.all(AppSpacing.lg),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      child: SizedBox(
        width: width < AppBreakpoints.wideLayout ? width - 40 : 820,
        height: height < 900 ? height - 40 : 760,
        child: Column(
          children: [
            _DialogHeader(
              branch: _branch,
              isArabic: isArabic,
              onClose: () => Navigator.of(context).pop(),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _buildContent(zones, activeCount, isArabic),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(
    List<AdminDeliveryZone> zones,
    int activeCount,
    bool isArabic,
  ) {
    final hasLocation = _branch.latitude != null && _branch.longitude != null;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.sm,
          ),
          child: Column(
            children: [
              _BranchLocationCard(
                branch: _branch,
                hasLocation: hasLocation,
                onEditLocation: () {
                  Navigator.of(context).pop();
                  widget.onEditBranch();
                },
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      S.branchActiveZoneCount(activeCount),
                      style: Theme.of(context).textTheme.titleSmall
                          ?.copyWith(fontWeight: AppFontWeights.bold),
                    ),
                  ),
                  AdminCreateButton(
                    label: S.addDeliveryZone,
                    onPressed: _saving || !hasLocation
                        ? null
                        : () => _editZone(),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: MaterialBanner(
              content: Text(_error!),
              leading: const Icon(Icons.error_outline),
              actions: [TextButton(onPressed: _load, child: Text(S.retry))],
            ),
          ),
        Expanded(
          child: zones.isEmpty
              ? _EmptyZones(
                  hasLocation: hasLocation,
                  onAdd: _saving || !hasLocation ? null : () => _editZone(),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.sm,
                    AppSpacing.lg,
                    AppSpacing.lg,
                  ),
                  itemCount: zones.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.sm),
                  itemBuilder: (context, index) => _ZoneCard(
                    zone: zones[index],
                    isArabic: isArabic,
                    isShared: (_assignments[zones[index].id]?.length ?? 0) > 1,
                    saving: _saving,
                    onEdit: () => _editZone(zones[index]),
                    onToggle: () => _toggleZone(zones[index]),
                    onDelete: () => _deleteZone(zones[index]),
                  ),
                ),
        ),
        Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(S.close),
            ),
          ),
        ),
      ],
    );
  }
}

class _DialogHeader extends StatelessWidget {
  const _DialogHeader({
    required this.branch,
    required this.isArabic,
    required this.onClose,
  });

  final AdminBranch branch;
  final bool isArabic;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColor.primaryColor.withValues(alpha: 0.06),
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadius.xl),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: AppSizes.px48,
            height: AppSizes.px48,
            decoration: BoxDecoration(
              color: AppColor.primaryColor,
              borderRadius: BorderRadius.circular(AppRadius.lg),
            ),
            child: const Icon(
              Icons.delivery_dining,
              color: AppColor.whiteColor,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  S.branchDeliverySettings(
                    branch.nameFor(
                      isArabic ? AppLanguage.arabic : AppLanguage.english,
                    ),
                  ),
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: AppFontWeights.bold,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  S.branchDeliveryDescription,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColor.greyColor,
                  ),
                ),
              ],
            ),
          ),
          IconButton(onPressed: onClose, icon: const Icon(Icons.close)),
        ],
      ),
    );
  }
}

class _BranchLocationCard extends StatelessWidget {
  const _BranchLocationCard({
    required this.branch,
    required this.hasLocation,
    required this.onEditLocation,
  });

  final AdminBranch branch;
  final bool hasLocation;
  final VoidCallback onEditLocation;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: hasLocation
            ? Theme.of(context).colorScheme.surfaceContainerLow
            : Theme.of(context).colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColor.recordBorder),
      ),
      child: Row(
        children: [
          Icon(
            hasLocation
                ? Icons.location_on_outlined
                : Icons.location_off_outlined,
            color: hasLocation ? AppColor.primaryColor : AppColor.errorColor,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  branch.address.trim().isEmpty
                      ? S.branchAddress
                      : branch.address,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: AppFontWeights.semiBold,
                  ),
                ),
                const SizedBox(height: AppSizes.px4),
                Text(
                  hasLocation
                      ? '${branch.latitude!.toStringAsFixed(5)}, ${branch.longitude!.toStringAsFixed(5)}'
                      : S.branchLocationNeeded,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColor.greyColor,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: onEditLocation,
            child: Text(S.editBranchLocation),
          ),
        ],
      ),
    );
  }
}

class _ZoneCard extends StatelessWidget {
  const _ZoneCard({
    required this.zone,
    required this.isArabic,
    required this.isShared,
    required this.saving,
    required this.onEdit,
    required this.onToggle,
    required this.onDelete,
  });

  final AdminDeliveryZone zone;
  final bool isArabic;
  final bool isShared;
  final bool saving;
  final VoidCallback onEdit;
  final VoidCallback onToggle;
  final VoidCallback onDelete;

  Widget _feeDetail() => switch (zone.feeMethod) {
    'per_km' => _Detail(
      icon: Icons.payments_outlined,
      text: S.deliveryFeePerKm,
      // صفر هنا كان يُقرأ «مجانًا لكل كيلومتر»؛ العمود nullable ومعناه فعلًا
      // أن الرسوم لم تُعيَّن، فيُترك بلا رقم كما تقرر `_Detail`.
      money: zone.feePerKm,
    ),
    'free' => _Detail(icon: Icons.payments_outlined, text: S.freeDelivery),
    _ => _Detail(
      icon: Icons.payments_outlined,
      text: S.fixedDeliveryFee,
      money: zone.deliveryFee,
    ),
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColor.whiteColor,
        border: Border.all(color: AppColor.recordBorder),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Row(
        children: [
          Container(
            width: AppSizes.px44,
            height: AppSizes.px44,
            decoration: BoxDecoration(
              color: AppColor.primaryColor.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: const Icon(Icons.radar, color: AppColor.primaryColor),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        zone.nameFor(isArabic),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: AppFontWeights.bold,
                        ),
                      ),
                    ),
                    _StatusPill(active: zone.isActive),
                  ],
                ),
                const SizedBox(height: AppSizes.px6),
                Wrap(
                  spacing: AppSpacing.md,
                  runSpacing: AppSpacing.xs,
                  children: [
                    _Detail(
                      icon: zone.isPolygon ? Icons.map_outlined : Icons.radar,
                      text: zone.isPolygon
                          ? S.zoneShapePolygon
                          : S.kilometers('${zone.radiusKm ?? '—'}'),
                    ),
                    _Detail(
                      icon: Icons.sort,
                      text: S.zonePriorityValue(zone.priority),
                    ),
                    _feeDetail(),
                    if (zone.minOrderAmount > 0)
                      _Detail(
                        icon: Icons.shopping_bag_outlined,
                        text: S.minimumOrder,
                        money: zone.minOrderAmount,
                      ),
                  ],
                ),
                if (isShared) ...[
                  const SizedBox(height: AppSizes.px6),
                  Text(
                    S.zoneSharedBranchNotice,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColor.greyColor,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          IconButton(
            tooltip: S.edit,
            onPressed: saving ? null : onEdit,
            icon: const Icon(Icons.edit_outlined),
          ),
          IconButton(
            tooltip: S.delete,
            onPressed: saving ? null : onDelete,
            icon: const Icon(Icons.delete_outline),
          ),
          Switch(
            value: zone.isActive,
            onChanged: saving ? null : (_) => onToggle(),
          ),
        ],
      ),
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail({required this.icon, required this.text, this.money});

  final IconData icon;

  /// كلمة الوصف؛ تُترك لها نقطة رأسية حين يأتي بعدها مبلغ.
  final String text;

  /// مبلغ اختياري: يُطبع رقمه بلا كلمة عملة وعلامة الريال بجانبه.
  final double? money;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: AppSizes.px15, color: AppColor.greyColor),
      const SizedBox(width: AppSizes.px4),
      Text(
        money == null ? text : '$text:',
        style: Theme.of(context).textTheme.bodySmall,
      ),
      if (money != null) ...[
        const SizedBox(width: AppSizes.px6),
        Text(
          localizeDigits(formatAmount(money!)),
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(fontWeight: AppFontWeights.semiBold),
        ),
        const SizedBox(width: AppSizes.px4),
        const CurrencyIcon(size: AppSizes.px12),
      ],
    ],
  );
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.sm,
      vertical: AppSpacing.xs,
    ),
    decoration: BoxDecoration(
      color: active
          ? AppColor.primaryColor.withValues(alpha: 0.1)
          : AppColor.lightGreyColor,
      borderRadius: BorderRadius.circular(AppRadius.pill),
    ),
    child: Text(
      active ? S.active : S.inactive,
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
        color: active ? AppColor.primaryColor : AppColor.greyColor,
        fontWeight: AppFontWeights.bold,
      ),
    ),
  );
}

class _EmptyZones extends StatelessWidget {
  const _EmptyZones({required this.hasLocation, required this.onAdd});

  final bool hasLocation;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.xxl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: AppSizes.px76,
            height: AppSizes.px76,
            decoration: BoxDecoration(
              color: AppColor.primaryColor.withValues(alpha: 0.08),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.delivery_dining,
              size: AppSizes.px38,
              color: AppColor.primaryColor,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            S.noBranchDeliveryZones,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          AdminCreateButton(label: S.addDeliveryZone, onPressed: onAdd),
          if (!hasLocation) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              S.branchLocationNeeded,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: AppColor.greyColor),
            ),
          ],
        ],
      ),
    ),
  );
}
