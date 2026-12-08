import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:material_ui/material_ui.dart';
import 'package:admin_app/core/models/dining_enums.dart';
import 'package:admin_app/core/models/dining_table.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/shared/widgets/admin_empty_state.dart';
import 'package:admin_app/shared/widgets/app_icon.dart';

typedef OfferEvent = Future<bool> Function({
  required String id,
  required double amount,
  required List<String> spaceIds,
  required DateTime startAt,
  required DateTime endAt,
  String? note,
});
typedef RejectEvent = Future<bool> Function(String id, String reason);
typedef DeleteEvent = Future<bool> Function(String id);

class CustomerEventRequestsPanel extends StatelessWidget {
  const CustomerEventRequestsPanel({
    super.key,
    required this.requests,
    required this.tables,
    required this.canManage,
    this.emptyMessage,
    required this.onOffer,
    required this.onReject,
    this.onDelete,
  });

  final List<Map<String, dynamic>> requests;
  final List<DiningTable> tables;
  final bool canManage;
  final String? emptyMessage;
  final OfferEvent onOffer;
  final RejectEvent onReject;
  final DeleteEvent? onDelete;

  @override
  Widget build(BuildContext context) {
    final active = requests.toList()
      ..sort((left, right) {
        final leftTime = DateTime.tryParse(
          '${left['quoted_start_at'] ?? left['preferred_start_at'] ?? ''}',
        );
        final rightTime = DateTime.tryParse(
          '${right['quoted_start_at'] ?? right['preferred_start_at'] ?? ''}',
        );
        if (leftTime == null) return rightTime == null ? 0 : 1;
        if (rightTime == null) return -1;
        return leftTime.compareTo(rightTime);
      });
    if (active.isEmpty) {
      return AdminEmptyState(
        icon: AppIcons.gift,
        message: emptyMessage ?? S.eventRequestsEmpty,
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 14.0;
        const minCardWidth = 320.0;
        // عدد الكروت في الصف يتبع العرض المتاح حتى 4 كروت جنب بعض.
        final columns = ((constraints.maxWidth + gap) / (minCardWidth + gap))
            .floor()
            .clamp(1, 4)
            .toInt();
        // كل صف بارتفاع أطول كارد فيه، فالكارد يأخذ ارتفاع محتواه فقط،
        // والكروت في الصف الواحد متساوية الارتفاع.
        final rows = <Widget>[
          for (var start = 0; start < active.length; start += columns)
            Padding(
              padding: const EdgeInsets.only(bottom: gap),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < columns; i++) ...[
                      if (i > 0) const SizedBox(width: gap),
                      Expanded(
                        child: start + i < active.length
                            ? _requestCard(context, active[start + i])
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ];
        return Padding(
          padding: const EdgeInsets.only(
            top: AppSpacing.sm,
            bottom: AppSpacing.md,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: rows,
          ),
        );
      },
    );
  }

  Widget _requestCard(BuildContext context, Map<String, dynamic> row) {
    final status = '${row['status'] ?? ''}';
    final type = _occasionLabel(row);
    final isConfirmed = status == 'confirmed';
    final canHandle =
        canManage && const {'pending', 'quote_declined'}.contains(status);
    final colors = Theme.of(context).colorScheme;
    final occasionIcon = _occasionIcon('${row['occasion_type']}');
    final eventTime = DateTime.tryParse(
      '${row['quoted_start_at'] ?? row['preferred_start_at'] ?? ''}',
    )?.toLocal();
    final spacePreview = _spacePreview(row, tables);
    final spaceImageUrl = _text(spacePreview['image_url']);
    final customerName = _text(row['customer_name']) ?? '—';
    final customerPhone = _text(row['customer_phone']);
    final branchName =
        _text(row['branch_name_ar']) ?? _text(row['branch_name_en']);
    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.xxl),
        side: BorderSide(color: colors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.xxl),
        onTap: () => _showDetails(context, row),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: AppSizes.px44,
                    height: AppSizes.px44,
                    decoration: BoxDecoration(
                      color: colors.primary.withValues(alpha: .10),
                      borderRadius: BorderRadius.circular(AppRadius.xl),
                    ),
                    child: AppIcon(occasionIcon, color: colors.primary),
                  ),
                  const SizedBox(width: AppSizes.px12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          type,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: AppFontWeights.bold),
                        ),
                      ],
                    ),
                  ),
                  _RequestStatusBadge(status: status),
                ],
              ),
              if (spaceImageUrl != null) ...[
                const SizedBox(height: AppSizes.px12),
                _spaceThumbnail(context, spaceImageUrl),
              ],
              const SizedBox(height: AppSizes.px12),
              if (isConfirmed &&
                  eventTime != null &&
                  eventTime.isAfter(DateTime.now())) ...[
                _upcomingBanner(context, eventTime),
                const SizedBox(height: AppSizes.px4),
              ],
              _CustomerSummary(
                name: customerName,
                phone: customerPhone,
                branch: branchName,
              ),
              const SizedBox(height: AppSizes.px10),
              Row(
                children: [
                  Text(
                    S.eventDetailsTitle,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                      fontWeight: AppFontWeights.bold,
                    ),
                  ),
                  const SizedBox(width: AppSizes.px8),
                  Expanded(child: Divider(color: colors.outlineVariant)),
                ],
              ),
              const SizedBox(height: AppSizes.px6),
              if (eventTime != null)
                _RequestDetailLine(
                  icon: AppIcons.calendar01,
                  label: S.eventDateTitle,
                  value: _eventWindow(row, eventTime),
                ),
              _RequestDetailLine(
                icon: AppIcons.userMultiple,
                label: S.eventGuestCount,
                value: '${row['guest_count'] ?? '—'} ${S.eventGuests}',
              ),
              if (_text(spacePreview['name']) != null)
                _RequestDetailLine(
                  icon: AppIcons.sofa01,
                  label: S.eventRequestedSpaceType,
                  value: '${spacePreview['name']}',
                ),
              if (_text(row['estimated_budget']) != null)
                _RequestDetailLine(
                  icon: AppIcons.wallet01,
                  label: S.eventBudget,
                  value: '${row['estimated_budget']} ${S.currency}',
                ),
              if (_text(row['requested_services']) != null)
                _RequestDetailLine(
                  icon: AppIcons.sparkles,
                  label: S.eventServices,
                  value: '${row['requested_services']}',
                ),
              if (_text(row['customer_note']) != null)
                _CustomerNote(note: '${row['customer_note']}'),
              const SizedBox(height: AppSizes.px6),
              if (status == 'quoted') ...[
                const SizedBox(height: AppSizes.px6),
                _OfferSummary(
                  amount: '${row['quote_amount'] ?? ''} ${S.currency}',
                  note: S.eventWaitingCustomer,
                ),
              ],
              if (status == 'confirmed' && row['quote_amount'] != null) ...[
                const SizedBox(height: AppSizes.px6),
                _OfferSummary(
                  amount: '${row['quote_amount']} ${S.currency}',
                  note: S.eventOfferDetails,
                ),
              ],
              if (status == 'rejected' &&
                  _text(row['rejection_reason'] ?? row['quote_note']) != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: Text(
                    '${S.eventRejectionReason}: ${row['rejection_reason'] ?? row['quote_note']}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: colors.error),
                  ),
                ),
              const Spacer(),
              if (canHandle)
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: AppSpacing.sm,
                  children: [
                    TextButton(
                      onPressed: () => _reject(context, '${row['id']}'),
                      child: const Text('رفض الطلب'),
                    ),
                    FilledButton.icon(
                      onPressed: () => _quote(context, row),
                      icon: const AppIcon(AppIcons.money01),
                      label: const Text('إرسال عرض'),
                    ),
                  ],
                ),
              if (canManage && onDelete != null)
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: IconButton(
                    tooltip: 'حذف الطلب',
                    onPressed: () => _delete(context, '${row['id']}'),
                    icon: const AppIcon(AppIcons.delete01),
                    color: colors.error,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showDetails(BuildContext context, Map<String, dynamic> row) =>
      showDialog<void>(
        context: context,
        builder: (ctx) => _EventRequestDetailsDialog(row: row, tables: tables),
      );

  Future<void> _reject(BuildContext context, String id) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => const _RejectEventDialog(),
    );
    if (reason == null || reason.isEmpty || !context.mounted) return;
    final rejected = await onReject(id, reason);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          rejected ? S.eventRequestRejected : S.eventRequestRejectFailed,
        ),
      ),
    );
  }

  Widget _upcomingBanner(BuildContext context, DateTime start) {
    final remaining = start.difference(DateTime.now());
    final isSoon =
        !remaining.isNegative && remaining <= const Duration(hours: 24);
    final colors = Theme.of(context).colorScheme;
    final hours = remaining.inHours;
    final minutes = remaining.inMinutes.remainder(60);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: (isSoon ? colors.error : colors.primary).withValues(alpha: .10),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Row(
        children: [
          AppIcon(
            isSoon ? AppIcons.alert01 : AppIcons.clock01,
            size: AppSizes.px18,
            color: isSoon ? colors.error : colors.primary,
          ),
          const SizedBox(width: AppSizes.px8),
          Expanded(
            child: Text(
              isSoon
                  ? '${S.eventStartsSoon} · ${S.eventTimeRemaining(hours, minutes)}'
                  : S.eventPrepareForUpcoming,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: isSoon ? colors.error : colors.primary,
                fontWeight: AppFontWeights.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _spaceThumbnail(BuildContext context, String imageUrl) => ClipRRect(
    borderRadius: BorderRadius.circular(AppRadius.lg),
    child: Image.network(
      imageUrl,
      width: double.infinity,
      height: 116,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => Container(
        height: AppSizes.px116,
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        alignment: Alignment.center,
        child: AppIcon(
          AppIcons.image01,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    ),
  );

  Future<void> _delete(BuildContext context, String id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف طلب المناسبة؟'),
        content: Text(S.eventDeleteBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('رجوع'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(ctx, true),
            icon: const AppIcon(AppIcons.delete01),
            label: const Text('حذف الطلب'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final deleteRequest = onDelete;
    if (deleteRequest == null) return;
    final deleted = await deleteRequest(id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(deleted ? 'تم حذف طلب المناسبة.' : 'تعذر حذف الطلب.'),
      ),
    );
  }

  Future<void> _quote(BuildContext context, Map<String, dynamic> row) async {
    final guestCount = int.tryParse('${row['guest_count']}') ?? 1;
    final type = '${row['requested_space_type'] ?? 'any'}';
    final available = tables
        .where(
          (t) =>
              t.isActive &&
              t.capacity >= guestCount &&
              (type == 'any' ||
                  (type == 'room') == (t.area == DiningArea.privateRoom)),
        )
        .toList();
    if (available.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'لا توجد غرفة أو طاولة نشطة تكفي عدد الضيوف لهذا الطلب.',
          ),
        ),
      );
      return;
    }
    final preferredStart =
        DateTime.tryParse('${row['preferred_start_at'] ?? ''}')?.toLocal() ??
        DateTime.now().add(const Duration(days: 1));
    final preferredEnd =
        DateTime.tryParse('${row['preferred_end_at'] ?? ''}')?.toLocal() ??
        preferredStart.add(const Duration(hours: 2));
    final amount = TextEditingController();
    final note = TextEditingController();
    final chosenSpaces = available.map((table) => table.id).toSet();
    var day = DateTime(
      preferredStart.year,
      preferredStart.month,
      preferredStart.day,
    );
    var start = TimeOfDay.fromDateTime(preferredStart);
    var end = TimeOfDay.fromDateTime(preferredEnd);
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('إرسال عرض المناسبة'),
          content: SizedBox(
            width: AppDimensions.dialogPickerWidth,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Padding(
                      padding: EdgeInsets.only(top: 12, bottom: 4),
                      child: Text('الأماكن المتاحة للعميل للاختيار منها'),
                    ),
                  ),
                  for (final table in available)
                    Card(
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          if (table.imageUrl?.trim().isNotEmpty == true)
                            Image.network(
                              table.imageUrl!,
                              width: double.infinity,
                              height: 120,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) =>
                                  const SizedBox.shrink(),
                            ),
                          CheckboxListTile(
                            value: chosenSpaces.contains(table.id),
                            title: Text(table.name),
                            subtitle: Text('سعة ${table.capacity} ضيوف'),
                            onChanged: (checked) => setDialogState(() {
                              if (checked == true) {
                                chosenSpaces.add(table.id);
                              } else {
                                chosenSpaces.remove(table.id);
                              }
                            }),
                          ),
                        ],
                      ),
                    ),
                  TextField(
                    controller: amount,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: 'السعر الإجمالي (${S.currency})',
                    ),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('الموعد المقترح'),
                    subtitle: Text(
                      '${_format(day)} · ${start.format(context)} - ${end.format(context)}',
                    ),
                    onTap: () async {
                      final pickedDay = await showDatePicker(
                        context: ctx,
                        initialDate: day.isBefore(DateTime.now())
                            ? DateTime.now()
                            : day,
                        firstDate: DateTime.now(),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                      );
                      if (pickedDay == null || !ctx.mounted) return;
                      final pickedStart = await showTimePicker(
                        context: ctx,
                        initialTime: start,
                      );
                      if (pickedStart == null || !ctx.mounted) return;
                      final pickedEnd = await showTimePicker(
                        context: ctx,
                        initialTime: end,
                      );
                      if (pickedEnd != null) {
                        setDialogState(() {
                          day = pickedDay;
                          start = pickedStart;
                          end = pickedEnd;
                        });
                      }
                    },
                  ),
                  TextField(
                    controller: note,
                    maxLines: 2,
                    maxLength: 1000,
                    decoration: const InputDecoration(
                      labelText: 'تفاصيل العرض (اختياري)',
                    ),
                  ),
                  const Text(
                    'صلاحية العرض 48 ساعة. يتأكد الحجز بعد موافقة العميل.',
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('إرسال العرض'),
            ),
          ],
        ),
      ),
    );
    if (!context.mounted) {
      amount.dispose();
      note.dispose();
      return;
    }
    if (result == true) {
      final value = double.tryParse(amount.text.trim());
      final startAt = DateTime(
        day.year,
        day.month,
        day.day,
        start.hour,
        start.minute,
      );
      var endAt = DateTime(day.year, day.month, day.day, end.hour, end.minute);
      if (!endAt.isAfter(startAt)) endAt = endAt.add(const Duration(days: 1));
      if (value == null ||
          value < 0 ||
          !startAt.isAfter(DateTime.now()) ||
          endAt.difference(startAt).inMinutes < 30 ||
          endAt.difference(startAt).inMinutes > 480) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'تحقق من السعر والموعد؛ المدة يجب أن تكون بين 30 دقيقة و8 ساعات.',
            ),
          ),
        );
      } else {
        if (chosenSpaces.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('اختر مكانًا واحدًا على الأقل للعميل.'),
            ),
          );
          amount.dispose();
          note.dispose();
          return;
        }
        final ok = await onOffer(
          id: '${row['id']}',
          amount: value,
          spaceIds: chosenSpaces.toList(growable: false),
          startAt: startAt,
          endAt: endAt,
          note: note.text.trim().isEmpty ? null : note.text.trim(),
        );
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                ok
                    ? 'تم إرسال العرض للعميل.'
                    : 'تعذر إرسال العرض. تحقق من الصلاحيات وتوفر المكان.',
              ),
            ),
          );
        }
      }
    }
    amount.dispose();
    note.dispose();
  }

  String _format(DateTime value) =>
      '${value.year}/${value.month.toString().padLeft(2, '0')}/${value.day.toString().padLeft(2, '0')} · ${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';

  String _eventWindow(Map<String, dynamic> row, DateTime start) {
    final end = DateTime.tryParse(
      '${row['quoted_end_at'] ?? row['preferred_end_at'] ?? ''}',
    )?.toLocal();
    return end == null ? _format(start) : '${_format(start)} - ${_time(end)}';
  }

  String _time(DateTime value) =>
      '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
}

class _RequestStatusBadge extends StatelessWidget {
  const _RequestStatusBadge({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final label = switch (status) {
      'pending' => 'جديد',
      'quoted' => 'عرض مرسل',
      'quote_declined' => 'مرفوض',
      'rejected' => 'مرفوض',
      'confirmed' => 'مؤكد',
      'cancelled' => 'ملغي',
      _ => status,
    };
    final color = status == 'confirmed'
        ? colors.tertiary
        : status == 'quote_declined'
        ? colors.error
        : colors.primary;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: color, fontWeight: AppFontWeights.bold),
      ),
    );
  }
}

class _RequestDetailLine extends StatelessWidget {
  const _RequestDetailLine({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Row(
        children: [
          AppIcon(icon, size: AppSizes.px15, color: theme.colorScheme.primary),
          const SizedBox(width: AppSizes.px8),
          Flexible(
            flex: 2,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: AppSizes.px8),
          Flexible(
            flex: 3,
            child: Text(
              value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: AppFontWeights.semiBold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CustomerSummary extends StatelessWidget {
  const _CustomerSummary({
    required this.name,
    required this.phone,
    required this.branch,
  });

  final String name;
  final String? phone;
  final String? branch;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: .45),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  S.eventCustomerDetails,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSizes.px2),
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: AppFontWeights.bold,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSizes.px8),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (phone != null)
                  Text(
                    phone!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                if (branch != null)
                  Text(
                    branch!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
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

class _CustomerNote extends StatelessWidget {
  const _CustomerNote({required this.note});

  final String note;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: AppSpacing.xxs),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: .45),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: BorderDirectional(
          start: BorderSide(color: theme.colorScheme.outlineVariant, width: 3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${S.eventCustomerNote}: $note',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _OfferSummary extends StatelessWidget {
  const _OfferSummary({required this.amount, required this.note});

  final String amount;
  final String note;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '$note · ${S.eventQuote}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          const SizedBox(width: AppSizes.px8),
          Text(
            amount,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: colors.primary,
              fontWeight: AppFontWeights.bold,
            ),
          ),
        ],
      ),
    );
  }
}

String _occasionLabel(Map<String, dynamic> row) =>
    switch ('${row['occasion_type']}') {
      'birthday' => S.eventBirthday,
      'graduation' => S.eventGraduation,
      'family_gathering' => S.eventFamilyGathering,
      _ => _text(row['occasion_name']) ?? S.eventSpecialOccasion,
    };

IconData _occasionIcon(String occasionType) => switch (occasionType) {
  'birthday' => AppIcons.gift,
  'graduation' => AppIcons.userCheck01,
  'family_gathering' => AppIcons.userGroup,
  _ => AppIcons.sparkles,
};

String _spaceLabel(String spaceType) => switch (spaceType) {
  'room' => S.eventPrivateRoom,
  'table' => S.eventTable,
  _ => S.eventRoomOrTable,
};

List<Map<String, dynamic>> _spaceOptions(Map<String, dynamic> row) {
  final raw = row['quoted_space_options'];
  if (raw is! List) return const [];
  return [
    for (final item in raw)
      if (item is Map) Map<String, dynamic>.from(item),
  ];
}

Map<String, dynamic> _spacePreview(
  Map<String, dynamic> row,
  List<DiningTable> tables,
) {
  final options = _spaceOptions(row);
  final selectedId = '${row['quoted_space_id'] ?? ''}';
  Map<String, dynamic>? option;
  for (final candidate in options) {
    if (selectedId.isNotEmpty && '${candidate['id']}' == selectedId) {
      option = candidate;
      break;
    }
  }
  option ??= options.isEmpty ? null : options.first;
  DiningTable? table;
  for (final candidate in tables) {
    if (candidate.id == selectedId && selectedId.isNotEmpty) {
      table = candidate;
      break;
    }
  }
  return {
    'id': selectedId,
    'name':
        table?.name ??
        _text(option?['name']) ??
        _text(row['quoted_space_name']),
    'image_url': _text(table?.imageUrl) ?? _text(option?['image_url']),
    'capacity': table?.capacity ?? option?['capacity'],
  };
}

String? _text(Object? value) {
  final text = '${value ?? ''}'.trim();
  return text.isEmpty ? null : text;
}

DateTime? _parseDateTime(Object? value) =>
    DateTime.tryParse('${value ?? ''}')?.toLocal();

String _formatTime(DateTime value) =>
    '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';

String _formatDate(DateTime value) =>
    '${value.year}/${value.month.toString().padLeft(2, '0')}/${value.day.toString().padLeft(2, '0')} · ${_formatTime(value)}';

class _RejectEventDialog extends StatefulWidget {
  const _RejectEventDialog();

  @override
  State<_RejectEventDialog> createState() => _RejectEventDialogState();
}

class _RejectEventDialogState extends State<_RejectEventDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(S.eventRejectTitle),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(S.eventRejectBody),
        const SizedBox(height: AppSizes.px12),
        TextField(
          controller: _controller,
          autofocus: true,
          maxLength: 1000,
          maxLines: 4,
          decoration: InputDecoration(
            labelText: S.eventRejectionReason,
            hintText: S.eventRejectionReasonHint,
            border: const OutlineInputBorder(),
          ),
          onChanged: (_) => setState(() {}),
        ),
      ],
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: Text(S.back)),
      FilledButton(
        onPressed: _controller.text.trim().isEmpty
            ? null
            : () => Navigator.pop(context, _controller.text.trim()),
        child: Text(S.eventRejectTitle),
      ),
    ],
  );
}

class _EventRequestDetailsDialog extends StatelessWidget {
  const _EventRequestDetailsDialog({required this.row, required this.tables});

  final Map<String, dynamic> row;
  final List<DiningTable> tables;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final status = '${row['status'] ?? ''}';
    final options = _spaceOptions(row);
    final selectedId = '${row['quoted_space_id'] ?? ''}';
    final preview = _spacePreview(row, tables);
    final offered = row['quoted_start_at'] != null;
    final start = _parseDateTime(
      row['quoted_start_at'] ?? row['preferred_start_at'],
    );
    final end = _parseDateTime(row['quoted_end_at'] ?? row['preferred_end_at']);
    final expires = _parseDateTime(row['quote_expires_at']);
    final created = _parseDateTime(row['created_at']);
    final quoteAmount = row['quote_amount'];
    final budget = row['estimated_budget'];
    final branch =
        _text(row['branch_name_ar']) ?? _text(row['branch_name_en']) ?? '—';
    final customerName = _text(row['customer_name']) ?? '—';

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xl,
        vertical: AppSpacing.xxl,
      ),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.xxxl),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppSizes.px680),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xl,
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.md,
              ),
              child: Row(
                children: [
                  Container(
                    width: AppSizes.px44,
                    height: AppSizes.px44,
                    decoration: BoxDecoration(
                      color: colors.primary.withValues(alpha: .12),
                      borderRadius: BorderRadius.circular(AppRadius.xl),
                    ),
                    child: AppIcon(
                      _occasionIcon('${row['occasion_type']}'),
                      color: colors.primary,
                    ),
                  ),
                  const SizedBox(width: AppSizes.px12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _occasionLabel(row),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: AppFontWeights.bold,
                          ),
                        ),
                        Text(
                          '$customerName · $branch',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSizes.px8),
                  _RequestStatusBadge(status: status),
                  IconButton(
                    tooltip: S.close,
                    onPressed: () => Navigator.pop(context),
                    icon: const AppIcon(AppIcons.cancel01),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _hero(
                      context,
                      imageUrl: '${preview['image_url'] ?? ''}'.trim(),
                      name: _text(preview['name']) ?? '',
                      capacity: preview['capacity'],
                      emptyLabel: offered
                          ? S.eventNoSpacePhoto
                          : S.eventNoOfferSent,
                    ),
                    if (options.length > 1) ...[
                      const SizedBox(height: AppSizes.px22),
                      _sectionTitle(
                        context,
                        S.eventOfferedSpaces(options.length),
                      ),
                      const SizedBox(height: AppSizes.px10),
                      _optionsStrip(context, options, selectedId),
                    ],
                    const SizedBox(height: AppSizes.px22),
                    _sectionTitle(context, S.eventDateTitle),
                    const SizedBox(height: AppSizes.px10),
                    _infoGrid([
                      _InfoTile(
                        icon: AppIcons.calendar01,
                        label: offered
                            ? S.eventOfferedDate
                            : S.eventRequestedDate,
                        value: start == null
                            ? '—'
                            : end == null
                            ? _formatDate(start)
                            : '${_formatDate(start)} - ${_formatTime(end)}',
                      ),
                      _InfoTile(
                        icon: AppIcons.userMultiple,
                        label: S.eventGuestCount,
                        value: '${row['guest_count'] ?? '—'}',
                      ),
                      _InfoTile(
                        icon: AppIcons.sofa01,
                        label: S.eventRequestedSpaceType,
                        value: _spaceLabel('${row['requested_space_type']}'),
                      ),
                      _InfoTile(
                        icon: AppIcons.wallet01,
                        label: S.eventBudget,
                        value: budget == null ? '—' : '$budget ${S.currency}',
                      ),
                    ]),
                    const SizedBox(height: AppSizes.px22),
                    _sectionTitle(context, S.eventCustomerDetails),
                    const SizedBox(height: AppSizes.px10),
                    _infoGrid([
                      _InfoTile(
                        icon: AppIcons.user,
                        label: S.eventCustomerName,
                        value: customerName,
                      ),
                      _InfoTile(
                        icon: AppIcons.call02,
                        label: S.eventPhone,
                        value: _text(row['customer_phone']) ?? '—',
                      ),
                      _InfoTile(
                        icon: AppIcons.store01,
                        label: S.eventBranch,
                        value: branch,
                      ),
                    ]),
                    const SizedBox(height: AppSizes.px22),
                    _sectionTitle(context, S.eventOfferDetails),
                    const SizedBox(height: AppSizes.px10),
                    _infoGrid([
                      _InfoTile(
                        icon: AppIcons.money01,
                        label: S.eventOfferAmount,
                        value: quoteAmount == null
                            ? S.eventNoOfferSent
                            : '$quoteAmount ${S.currency}',
                      ),
                      _InfoTile(
                        icon: AppIcons.timer01,
                        label: S.eventOfferExpiry,
                        value: expires == null ? '—' : _formatDate(expires),
                      ),
                    ]),
                    for (final note in <(IconData, String, Object?)>[
                      (
                        AppIcons.sparkles,
                        S.eventRequestedServices,
                        row['requested_services'],
                      ),
                      (
                        AppIcons.note01,
                        S.eventCustomerNote,
                        row['customer_note'],
                      ),
                      (
                        AppIcons.note,
                        S.eventOfferNote,
                        status == 'rejected' ? null : row['quote_note'],
                      ),
                      (
                        AppIcons.cancel01,
                        S.eventRejectionReason,
                        status == 'rejected'
                            ? row['rejection_reason'] ?? row['quote_note']
                            : null,
                      ),
                    ])
                      if (_text(note.$3) != null)
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.sm),
                          child: _InfoTile(
                            icon: note.$1,
                            label: note.$2,
                            value: _text(note.$3)!,
                          ),
                        ),
                    if (created != null)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.lg),
                        child: Text(
                          '${S.eventSubmittedAt}: ${_formatDate(created)}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(S.close),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String title) => Text(
    title,
    style: Theme.of(context).textTheme.titleSmall
        ?.copyWith(fontWeight: AppFontWeights.bold),
  );

  Widget _infoGrid(List<Widget> tiles) => LayoutBuilder(
    builder: (context, constraints) {
      final twoColumns = constraints.maxWidth >= 480;
      final width = twoColumns
          ? (constraints.maxWidth - 10) / 2
          : constraints.maxWidth;
      return Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: [
          for (final tile in tiles) SizedBox(width: width, child: tile),
        ],
      );
    },
  );

  Widget _hero(
    BuildContext context, {
    required String imageUrl,
    required String name,
    required Object? capacity,
    required String emptyLabel,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final placeholder = ColoredBox(
      color: colors.surfaceContainerHighest,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIcon(
              AppIcons.image01,
              size: AppSizes.px40,
              color: colors.onSurfaceVariant,
            ),
            const SizedBox(height: AppSizes.px8),
            Text(
              emptyLabel,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.xxl),
      child: SizedBox(
        height: AppSizes.px220,
        child: Stack(
          fit: StackFit.expand,
          children: [
            imageUrl.isEmpty
                ? placeholder
                : Image.network(
                    imageUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => placeholder,
                  ),
            if (name.isNotEmpty)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        AppColor.transparent,
                        AppColor.blackColor.withValues(alpha: .75),
                      ],
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.xxxl,
                      AppSpacing.lg,
                      AppSpacing.md,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: AppColor.whiteColor,
                            fontWeight: AppFontWeights.bold,
                          ),
                        ),
                        if (capacity != null)
                          Text(
                            'سعة $capacity ضيوف',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: AppColor.whiteColor.withValues(alpha: .85),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _optionsStrip(
    BuildContext context,
    List<Map<String, dynamic>> options,
    String selectedId,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return SizedBox(
      height: AppSizes.px132,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: options.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppSizes.px10),
        itemBuilder: (context, index) {
          final option = options[index];
          final isSelected = '${option['id']}' == selectedId;
          final imageUrl = '${option['image_url'] ?? ''}'.trim();
          return Container(
            width: AppSizes.px160,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.xl),
              border: Border.all(
                color: isSelected ? colors.primary : colors.outlineVariant,
                width: isSelected ? 2 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: AppSizes.px70,
                  width: double.infinity,
                  child: imageUrl.isEmpty
                      ? ColoredBox(
                          color: colors.surfaceContainerHighest,
                          child: Center(
                            child: AppIcon(
                              AppIcons.image01,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        )
                      : Image.network(
                          imageUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const SizedBox.shrink(),
                        ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.sm,
                    AppSpacing.sm,
                    AppSpacing.sm,
                    AppSpacing.sm,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${option['name'] ?? ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: AppFontWeights.bold,
                        ),
                      ),
                      Text(
                        '${_spaceLabel('${option['space_type']}')} · سعة ${option['capacity'] ?? '—'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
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

class _InfoTile extends StatelessWidget {
  const _InfoTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: AppSizes.px34,
            height: AppSizes.px34,
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: .12),
              borderRadius: BorderRadius.circular(AppRadius.lg),
            ),
            child: AppIcon(icon, color: colors.primary, size: AppSizes.px18),
          ),
          const SizedBox(width: AppSizes.px10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSizes.px2),
                Text(
                  value,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: AppFontWeights.semiBold,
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
