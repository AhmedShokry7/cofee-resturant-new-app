import 'dart:math' as math;

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/models/admin_branch.dart';
import 'package:admin_app/core/services/supabase_service.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/shared/widgets/admin_create_button.dart';
import 'package:admin_app/shared/widgets/admin_dialog_chrome.dart';
import 'package:admin_app/shared/widgets/admin_surface.dart';
import 'package:material_ui/material_ui.dart';

Future<void> showPickupScheduleDialog({
  required BuildContext context,
  required AdminBranch branch,
}) => showDialog<void>(
  context: context,
  builder: (_) => _PickupScheduleDialog(branch: branch),
);

class _PickupScheduleDialog extends StatefulWidget {
  const _PickupScheduleDialog({required this.branch});

  final AdminBranch branch;

  @override
  State<_PickupScheduleDialog> createState() => _PickupScheduleDialogState();
}

class _PickupScheduleDialogState extends State<_PickupScheduleDialog> {
  List<Map<String, dynamic>> windows = [];
  List<Map<String, dynamic>> exceptions = [];
  bool loading = true;
  bool savingTimeZone = false;
  String? error;
  final timeZone = TextEditingController(text: 'Asia/Riyadh');

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final result = await SupabaseService.client.rpc(
        'admin_pickup_schedule',
        params: {'p_branch': widget.branch.id},
      );
      final data = Map<String, dynamic>.from(result as Map);
      timeZone.text = '${data['time_zone'] ?? 'Asia/Riyadh'}';
      windows = (data['windows'] as List? ?? const [])
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
      exceptions = (data['exceptions'] as List? ?? const [])
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
    } catch (_) {
      error = S.couldNotLoadDashboard;
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    timeZone.dispose();
    super.dispose();
  }

  Future<void> saveTimeZone() async {
    setState(() => savingTimeZone = true);
    try {
      await SupabaseService.client.rpc(
        'admin_set_branch_time_zone',
        params: {
          'p_branch': widget.branch.id,
          'p_time_zone': timeZone.text.trim(),
        },
      );
      if (mounted) setState(() => error = null);
    } catch (_) {
      if (mounted) setState(() => error = S.pickupSaveFailed);
    } finally {
      if (mounted) setState(() => savingTimeZone = false);
    }
  }

  Future<void> editWindow([Map<String, dynamic>? window]) async {
    final data = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _WindowForm(window: window, branch: widget.branch),
    );
    if (data == null) return;
    final weekdays = (data['weekdays'] as List<dynamic>? ?? [data['weekday']])
        .map((day) => (day as num).toInt())
        .toList();
    final opens = _parseTime('${data['opens']}')!;
    final closes = _parseTime('${data['closes']}')!;
    if (data['id'] == null &&
        data['enabled'] == true &&
        weekdays.any((day) => _hasOverlappingWindow(day, opens, closes))) {
      setState(() => error = S.pickupWindowOverlap);
      return;
    }
    final savedIds = <String>[];
    try {
      for (final weekday in weekdays) {
        final result = await SupabaseService.client.rpc(
          'admin_save_pickup_window',
          params: {
            'p_id': data['id'],
            'p_branch': widget.branch.id,
            'p_weekday': weekday,
            'p_opens': data['opens'],
            'p_closes': data['closes'],
            'p_slot_minutes': data['slot'],
            'p_capacity': data['capacity'],
            'p_prep_minutes': data['prep'],
            'p_enabled': data['enabled'],
          },
        );
        if (data['id'] == null && result != null) {
          savedIds.add('$result');
        }
      }
      await load();
    } catch (_) {
      for (final id in savedIds) {
        try {
          await SupabaseService.client.rpc(
            'admin_delete_pickup_window',
            params: {'p_id': id, 'p_branch': widget.branch.id},
          );
        } catch (_) {
          // Keep attempting to remove any earlier inserts if one cleanup fails.
        }
      }
      if (mounted) setState(() => error = S.pickupSaveFailed);
    }
  }

  bool _hasOverlappingWindow(int weekday, TimeOfDay opens, TimeOfDay closes) {
    final newOpen = opens.hour * 60 + opens.minute;
    final newClose = closes.hour * 60 + closes.minute;
    return windows.any((window) {
      if ((window['weekday'] as num?)?.toInt() != weekday ||
          window['enabled'] != true) {
        return false;
      }
      final oldOpen = _parseTime(window['opens_at']?.toString());
      final oldClose = _parseTime(window['closes_at']?.toString());
      if (oldOpen == null || oldClose == null) return false;
      final oldOpenMinutes = oldOpen.hour * 60 + oldOpen.minute;
      final oldCloseMinutes = oldClose.hour * 60 + oldClose.minute;
      return newOpen < oldCloseMinutes && newClose > oldOpenMinutes;
    });
  }

  Future<void> addException() async {
    final data = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _ExceptionForm(branch: widget.branch),
    );
    if (data == null) return;
    try {
      await SupabaseService.client.rpc(
        'admin_save_pickup_exception',
        params: {
          'p_id': null,
          'p_branch': widget.branch.id,
          'p_date': data['date'],
          'p_closed': data['closed'],
          'p_opens': data['opens'],
          'p_closes': data['closes'],
          'p_slot_minutes': data['slot'],
          'p_capacity': data['capacity'],
        },
      );
      await load();
    } catch (_) {
      if (mounted) setState(() => error = S.pickupSaveFailed);
    }
  }

  Future<void> delete(String rpc, String id) async {
    try {
      await SupabaseService.client.rpc(
        rpc,
        params: {'p_id': id, 'p_branch': widget.branch.id},
      );
      await load();
    } catch (_) {
      if (mounted) setState(() => error = S.pickupSaveFailed);
    }
  }

  String _branchHours() {
    final opens = _parseTime(widget.branch.opensAt);
    final closes = _parseTime(widget.branch.closesAt);
    if (opens == null || closes == null) return S.pickupBranchHoursNotSet;
    return S.pickupBranchHours(opens.format(context), closes.format(context));
  }

  @override
  Widget build(BuildContext context) {
    final viewport = MediaQuery.sizeOf(context);
    final width = math.min(
      AppDimensions.pickupScheduleDialogWidth,
      viewport.width - AppSpacing.xxl * 2,
    );
    final height = math.min(
      AppDimensions.pickupScheduleDialogHeight,
      viewport.height - AppSpacing.xxl * 2,
    );
    final compact = width < 820;
    final windowsSection = _windowsSection(context, fill: !compact);
    final exceptionsSection = _exceptionsSection(context, fill: !compact);
    final branchHours = _BranchHoursNote(text: _branchHours());
    final timeZoneEditor = _TimeZoneEditor(
      controller: timeZone,
      saving: savingTimeZone,
      onSave: saveTimeZone,
    );

    return Dialog(
      insetPadding: adminDialogInsetPadding(context),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: width,
        height: height,
        child: Column(
          children: [
            AdminDialogHeader(
              title: S.pickupScheduleTitle,
              subtitle: widget.branch.nameFor(AppLocale.instance.language),
              onClose: () => Navigator.pop(context),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpacing.xxl,
                AppSpacing.lg,
                AppSpacing.xxl,
                AppSpacing.md,
              ),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  S.pickupScheduleIntro,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.xxl,
                  0,
                  AppSpacing.xxl,
                  AppSpacing.md,
                ),
                child: AdminErrorBanner(message: error!),
              ),
            Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AppSpacing.xxl,
              ),
              child: compact
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        branchHours,
                        const SizedBox(height: AppSpacing.sm),
                        timeZoneEditor,
                      ],
                    )
                  : Row(
                      children: [
                        Expanded(flex: 5, child: branchHours),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(flex: 7, child: timeZoneEditor),
                      ],
                    ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Expanded(
              child: loading
                  ? const Center(child: CircularProgressIndicator())
                  : compact
                  ? SingleChildScrollView(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        AppSpacing.xxl,
                        0,
                        AppSpacing.xxl,
                        AppSpacing.lg,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          windowsSection,
                          const SizedBox(height: AppSpacing.lg),
                          exceptionsSection,
                        ],
                      ),
                    )
                  : Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        AppSpacing.xxl,
                        0,
                        AppSpacing.xxl,
                        AppSpacing.lg,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(child: windowsSection),
                          const SizedBox(width: AppSpacing.lg),
                          Expanded(child: exceptionsSection),
                        ],
                      ),
                    ),
            ),
            Container(
              width: double.infinity,
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpacing.xxl,
                AppSpacing.sm,
                AppSpacing.xxl,
                AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(
                    color: adminRowBorderColor(Theme.of(context)),
                  ),
                ),
              ),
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

  Widget _windowsSection(BuildContext context, {required bool fill}) =>
      AdminSectionCard(
        title: S.pickupWindows,
        count: windows.length,
        fillChild: fill,
        trailing: AdminCreateButton(
          label: S.pickupAddWindow,
          onPressed: () => editWindow(),
        ),
        child: windows.isEmpty
            ? Center(
                child: _EmptySchedule(
                  title: S.pickupWindowEmptyTitle,
                  message: S.pickupWindowEmptyBody,
                  icon: Icons.calendar_month_outlined,
                ),
              )
            : Column(
                mainAxisSize: fill ? MainAxisSize.max : MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    S.pickupWindowHelp,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (fill)
                    Expanded(
                      child: ListView.separated(
                        itemCount: windows.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppSpacing.sm),
                        itemBuilder: (context, index) => _WindowRow(
                          window: windows[index],
                          onEdit: () => editWindow(windows[index]),
                          onDelete: () => delete(
                            'admin_delete_pickup_window',
                            '${windows[index]['id']}',
                          ),
                        ),
                      ),
                    )
                  else
                    for (final window in windows) ...[
                      _WindowRow(
                        window: window,
                        onEdit: () => editWindow(window),
                        onDelete: () => delete(
                          'admin_delete_pickup_window',
                          '${window['id']}',
                        ),
                      ),
                      if (window != windows.last)
                        const SizedBox(height: AppSpacing.sm),
                    ],
                ],
              ),
      );

  Widget _exceptionsSection(BuildContext context, {required bool fill}) =>
      AdminSectionCard(
        title: S.pickupExceptions,
        count: exceptions.length,
        fillChild: fill,
        trailing: AdminCreateButton(
          label: S.pickupAddException,
          onPressed: addException,
        ),
        child: exceptions.isEmpty
            ? Center(
                child: _EmptySchedule(
                  title: S.pickupExceptionEmptyTitle,
                  message: S.pickupExceptionEmptyBody,
                  icon: Icons.event_busy_outlined,
                ),
              )
            : Column(
                mainAxisSize: fill ? MainAxisSize.max : MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    S.pickupExceptionsHelp,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (fill)
                    Expanded(
                      child: ListView.separated(
                        itemCount: exceptions.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppSpacing.sm),
                        itemBuilder: (context, index) => _ExceptionRow(
                          exception: exceptions[index],
                          onDelete: () => delete(
                            'admin_delete_pickup_exception',
                            '${exceptions[index]['id']}',
                          ),
                        ),
                      ),
                    )
                  else
                    for (final exception in exceptions) ...[
                      _ExceptionRow(
                        exception: exception,
                        onDelete: () => delete(
                          'admin_delete_pickup_exception',
                          '${exception['id']}',
                        ),
                      ),
                      if (exception != exceptions.last)
                        const SizedBox(height: AppSpacing.sm),
                    ],
                ],
              ),
      );
}

class _BranchHoursNote extends StatelessWidget {
  const _BranchHoursNote({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: adminTintedSurfaceColor(theme),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: adminRowBorderColor(theme)),
      ),
      child: Row(
        children: [
          Icon(Icons.storefront_outlined, color: AppColor.adminAccent),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(text, style: Theme.of(context).textTheme.bodyMedium),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  S.pickupBranchHoursHelp,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TimeZoneEditor extends StatelessWidget {
  const _TimeZoneEditor({
    required this.controller,
    required this.saving,
    required this.onSave,
  });

  final TextEditingController controller;
  final bool saving;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              decoration: adminDialogFieldDecoration(
                context,
                label: S.pickupTimeZone,
                hint: 'Asia/Riyadh',
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: FilledButton.icon(
              onPressed: saving ? null : onSave,
              icon: saving
                  ? const SizedBox(
                      width: AppSizes.px16,
                      height: AppSizes.px16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColor.whiteColor,
                      ),
                    )
                  : const Icon(Icons.save_outlined),
              label: Text(S.pickupSave),
            ),
          ),
        ],
      ),
      const SizedBox(height: AppSpacing.xs),
      Text(S.pickupTimeZoneHelp, style: Theme.of(context).textTheme.bodySmall),
    ],
  );
}

class _EmptySchedule extends StatelessWidget {
  const _EmptySchedule({
    required this.title,
    required this.message,
    required this.icon,
  });

  final String title;
  final String message;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: adminTintedSurfaceColor(theme),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: adminRowBorderColor(theme)),
      ),
      child: Row(
        children: [
          Icon(icon, color: AppColor.adminAccent),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: AppSpacing.xs),
                Text(message, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WindowRow extends StatelessWidget {
  const _WindowRow({
    required this.window,
    required this.onEdit,
    required this.onDelete,
  });

  final Map<String, dynamic> window;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final day = (window['weekday'] as num).toInt();
    final enabled = window['enabled'] == true;
    final slot = (window['slot_minutes'] as num?)?.toInt() ?? 15;
    final capacity = (window['capacity'] as num?)?.toInt() ?? 8;
    final prep = (window['prep_minutes'] as num?)?.toInt() ?? 15;
    final opens =
        _parseTime(window['opens_at']?.toString())?.format(context) ??
        '${window['opens_at']}';
    final closes =
        _parseTime(window['closes_at']?.toString())?.format(context) ??
        '${window['closes_at']}';
    return _ScheduleRowSurface(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${S.pickupWeekday(day)}  •  $opens – $closes',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  S.pickupWindowSummary(slot, capacity, prep),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (!enabled) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    S.inactive,
                    style: TextStyle(color: adminMutedColor(theme)),
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            tooltip: S.edit,
            onPressed: onEdit,
            icon: const Icon(Icons.edit_outlined),
          ),
          IconButton(
            tooltip: S.delete,
            onPressed: onDelete,
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
    );
  }
}

class _ExceptionRow extends StatelessWidget {
  const _ExceptionRow({required this.exception, required this.onDelete});

  final Map<String, dynamic> exception;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final closed = exception['closed'] == true;
    final date = DateTime.tryParse('${exception['exception_date']}');
    final dateLabel = date == null
        ? '${exception['exception_date']}'
        : MaterialLocalizations.of(context).formatFullDate(date);
    final opens =
        _parseTime(exception['opens_at']?.toString())?.format(context) ??
        '${exception['opens_at']}';
    final closes =
        _parseTime(exception['closes_at']?.toString())?.format(context) ??
        '${exception['closes_at']}';
    final detail = closed
        ? S.pickupClosed
        : '$opens – $closes  •  ${S.pickupExceptionSummary((exception['slot_minutes'] as num?)?.toInt() ?? 15, (exception['capacity'] as num?)?.toInt() ?? 8)}';
    return _ScheduleRowSurface(
      child: Row(
        children: [
          const Icon(Icons.event_outlined, color: AppColor.adminAccent),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(dateLabel, style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: AppSpacing.xs),
                Text(detail, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          IconButton(
            tooltip: S.delete,
            onPressed: onDelete,
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
    );
  }
}

class _ScheduleRowSurface extends StatelessWidget {
  const _ScheduleRowSurface({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.xs,
        AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: adminRowBorderColor(theme)),
      ),
      child: child,
    );
  }
}

class _WindowForm extends StatefulWidget {
  const _WindowForm({this.window, required this.branch});

  final Map<String, dynamic>? window;
  final AdminBranch branch;

  @override
  State<_WindowForm> createState() => _WindowFormState();
}

class _WindowFormState extends State<_WindowForm> {
  late int weekday = (widget.window?['weekday'] as num?)?.toInt() ?? 0;
  late final Set<int> weekdays = {weekday};
  late TimeOfDay opens =
      _parseTime(widget.window?['opens_at']?.toString()) ??
      _parseTime(widget.branch.opensAt) ??
      const TimeOfDay(hour: 8, minute: 0);
  late TimeOfDay closes =
      _parseTime(widget.window?['closes_at']?.toString()) ??
      _parseTime(widget.branch.closesAt) ??
      const TimeOfDay(hour: 22, minute: 0);
  late final slot = TextEditingController(
    text: '${widget.window?['slot_minutes'] ?? 15}',
  );
  late final capacity = TextEditingController(
    text: '${widget.window?['capacity'] ?? 8}',
  );
  late final prep = TextEditingController(
    text: '${widget.window?['prep_minutes'] ?? 15}',
  );
  bool enabled = true;
  String? validationError;

  String _formatted(TimeOfDay time) =>
      '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}:00';

  Future<TimeOfDay?> _pick(TimeOfDay initial) =>
      showTimePicker(context: context, initialTime: initial);

  @override
  void initState() {
    super.initState();
    enabled = widget.window?['enabled'] as bool? ?? true;
  }

  @override
  void dispose() {
    slot.dispose();
    capacity.dispose();
    prep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.window == null ? S.pickupAddWindow : S.pickupEditWindow),
    content: SizedBox(
      width: AppDimensions.dialogFormWidth,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              S.pickupWindowHelp,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.md),
            if (validationError != null) ...[
              AdminErrorBanner(message: validationError!),
              const SizedBox(height: AppSpacing.md),
            ],
            if (widget.window != null)
              DropdownButtonFormField<int>(
                initialValue: weekday,
                decoration: adminDialogFieldDecoration(
                  context,
                  label: S.pickupWeekdayField,
                  hint: S.pickupWeekday(weekday),
                ),
                items: [
                  for (var day = 0; day < 7; day++)
                    DropdownMenuItem(
                      value: day,
                      child: Text(S.pickupWeekday(day)),
                    ),
                ],
                onChanged: (value) =>
                    setState(() => weekday = value ?? weekday),
              ),
            if (widget.window == null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                S.pickupSameWindowDaysHelp,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: [
                  for (var day = 0; day < 7; day++)
                    FilterChip(
                      label: Text(S.pickupWeekday(day)),
                      selected: weekdays.contains(day),
                      onSelected: (selected) => setState(() {
                        if (selected) {
                          weekdays.add(day);
                        } else {
                          weekdays.remove(day);
                        }
                      }),
                    ),
                ],
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: _TimePickerField(
                    label: S.pickupOpensAt,
                    value: opens,
                    onPressed: () async {
                      final time = await _pick(opens);
                      if (time != null) setState(() => opens = time);
                    },
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _TimePickerField(
                    label: S.pickupClosesAt,
                    value: closes,
                    onPressed: () async {
                      final time = await _pick(closes);
                      if (time != null) setState(() => closes = time);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: slot,
              keyboardType: TextInputType.number,
              decoration: adminDialogFieldDecoration(
                context,
                label: S.pickupSlotDuration,
                hint: '15',
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: capacity,
              keyboardType: TextInputType.number,
              decoration: adminDialogFieldDecoration(
                context,
                label: S.pickupCapacityPerSlot,
                hint: '8',
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: prep,
              keyboardType: TextInputType.number,
              decoration: adminDialogFieldDecoration(
                context,
                label: S.pickupPreparationTime,
                hint: '15',
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: enabled,
              onChanged: (value) => setState(() => enabled = value),
              title: Text(S.active),
              subtitle: Text(S.pickupWindowActiveHelp),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(S.cancel),
      ),
      FilledButton(onPressed: _save, child: Text(S.pickupSave)),
    ],
  );

  void _save() {
    final slotMinutes = int.tryParse(slot.text);
    final slotCapacity = int.tryParse(capacity.text);
    final prepMinutes = int.tryParse(prep.text);
    if (widget.window == null && weekdays.isEmpty) {
      setState(() => validationError = S.pickupChooseAtLeastOneDay);
      return;
    }
    if (slotMinutes == null ||
        slotCapacity == null ||
        prepMinutes == null ||
        slotMinutes < 5 ||
        slotMinutes > 240 ||
        slotCapacity < 1 ||
        slotCapacity > 500 ||
        prepMinutes < 0 ||
        prepMinutes > 480 ||
        opens.hour * 60 + opens.minute >= closes.hour * 60 + closes.minute) {
      setState(() => validationError = S.pickupInvalidWindow);
      return;
    }
    Navigator.pop(context, {
      'id': widget.window?['id'],
      'weekday': weekday,
      'weekdays': widget.window == null ? weekdays.toList() : [weekday],
      'opens': _formatted(opens),
      'closes': _formatted(closes),
      'slot': slotMinutes,
      'capacity': slotCapacity,
      'prep': prepMinutes,
      'enabled': enabled,
    });
  }
}

class _ExceptionForm extends StatefulWidget {
  const _ExceptionForm({required this.branch});

  final AdminBranch branch;

  @override
  State<_ExceptionForm> createState() => _ExceptionFormState();
}

class _ExceptionFormState extends State<_ExceptionForm> {
  DateTime date = DateUtils.dateOnly(DateTime.now());
  bool closed = true;
  late TimeOfDay opens =
      _parseTime(widget.branch.opensAt) ?? const TimeOfDay(hour: 9, minute: 0);
  late TimeOfDay closes =
      _parseTime(widget.branch.closesAt) ??
      const TimeOfDay(hour: 18, minute: 0);
  final slot = TextEditingController(text: '15');
  final capacity = TextEditingController(text: '8');
  String? validationError;

  String _formatted(TimeOfDay time) =>
      '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}:00';

  @override
  void dispose() {
    slot.dispose();
    capacity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(S.pickupAddException),
    content: SizedBox(
      width: AppDimensions.dialogFormWidth,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              S.pickupExceptionsHelp,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.md),
            if (validationError != null) ...[
              AdminErrorBanner(message: validationError!),
              const SizedBox(height: AppSpacing.md),
            ],
            Text(
              S.pickupExceptionDate,
              style: Theme.of(context).textTheme.labelLarge,
            ),
            OutlinedButton.icon(
              onPressed: () async {
                final selected = await showDatePicker(
                  context: context,
                  initialDate: date,
                  firstDate: DateUtils.dateOnly(DateTime.now()),
                  lastDate: DateTime.now().add(const Duration(days: 365)),
                );
                if (selected != null) setState(() => date = selected);
              },
              icon: const Icon(Icons.calendar_today_outlined),
              label: Text(
                MaterialLocalizations.of(context).formatFullDate(date),
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: closed,
              onChanged: (value) => setState(() => closed = value),
              title: Text(S.pickupCloseForDate),
            ),
            if (!closed) ...[
              Row(
                children: [
                  Expanded(
                    child: _TimePickerField(
                      label: S.pickupOpensAt,
                      value: opens,
                      onPressed: () async {
                        final time = await showTimePicker(
                          context: context,
                          initialTime: opens,
                        );
                        if (time != null) setState(() => opens = time);
                      },
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _TimePickerField(
                      label: S.pickupClosesAt,
                      value: closes,
                      onPressed: () async {
                        final time = await showTimePicker(
                          context: context,
                          initialTime: closes,
                        );
                        if (time != null) setState(() => closes = time);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: slot,
                keyboardType: TextInputType.number,
                decoration: adminDialogFieldDecoration(
                  context,
                  label: S.pickupSlotDuration,
                  hint: '15',
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: capacity,
                keyboardType: TextInputType.number,
                decoration: adminDialogFieldDecoration(
                  context,
                  label: S.pickupCapacityPerSlot,
                  hint: '8',
                ),
              ),
            ],
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(S.cancel),
      ),
      FilledButton(onPressed: _save, child: Text(S.pickupSave)),
    ],
  );

  void _save() {
    final slotMinutes = int.tryParse(slot.text);
    final slotCapacity = int.tryParse(capacity.text);
    if (!closed &&
        (slotMinutes == null ||
            slotCapacity == null ||
            slotMinutes < 5 ||
            slotMinutes > 240 ||
            slotCapacity < 1 ||
            slotCapacity > 500 ||
            opens.hour * 60 + opens.minute >=
                closes.hour * 60 + closes.minute)) {
      setState(() => validationError = S.pickupInvalidWindow);
      return;
    }
    Navigator.pop(context, {
      'date':
          '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}',
      'closed': closed,
      'opens': closed ? null : _formatted(opens),
      'closes': closed ? null : _formatted(closes),
      'slot': closed ? null : slotMinutes,
      'capacity': closed ? null : slotCapacity,
    });
  }
}

class _TimePickerField extends StatelessWidget {
  const _TimePickerField({
    required this.label,
    required this.value,
    required this.onPressed,
  });

  final String label;
  final TimeOfDay value;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(label, style: Theme.of(context).textTheme.labelMedium),
      const SizedBox(height: AppSpacing.xs),
      OutlinedButton.icon(
        onPressed: onPressed,
        icon: const Icon(Icons.schedule_outlined),
        label: Text(value.format(context)),
      ),
    ],
  );
}

TimeOfDay? _parseTime(String? value) {
  if (value == null) return null;
  final parts = value.split(':');
  if (parts.length < 2) return null;
  final hour = int.tryParse(parts[0]);
  final minute = int.tryParse(parts[1]);
  if (hour == null ||
      minute == null ||
      hour < 0 ||
      hour > 23 ||
      minute < 0 ||
      minute > 59) {
    return null;
  }
  return TimeOfDay(hour: hour, minute: minute);
}
