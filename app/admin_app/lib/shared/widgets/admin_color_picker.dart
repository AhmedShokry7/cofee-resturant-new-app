import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/app_color.dart';

Future<String?> showAdminColorPicker({
  required BuildContext context,
  required Color initialColor,
}) => showDialog<String>(
  context: context,
  builder: (_) => _ColorDialog(initialColor),
);

String _hex(Color value) =>
    '#${value.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';

class _ColorDialog extends StatefulWidget {
  const _ColorDialog(this.initial);
  final Color initial;
  @override
  State<_ColorDialog> createState() => _ColorDialogState();
}

class _ColorDialogState extends State<_ColorDialog> {
  // Only confirmed colors are shared across pickers during this app session.
  static final _recent = <Color>[];
  static const _tones = [
    'FFFFFF',
    'F1F5F9',
    'CBD5E1',
    '94A3B8',
    '64748B',
    '334155',
    '111827',
    '000000',
    'FEE2E2',
    'FFEDD5',
    'FEF3C7',
    'DCFCE7',
    'CCFBF1',
    'DBEAFE',
    'EDE9FE',
    'FCE7F3',
    'EF4444',
    'F97316',
    'EAB308',
    '22C55E',
    '087F68',
    '3B82F6',
    '8B5CF6',
    'EC4899',
    '991B1B',
    '9A3412',
    '854D0E',
    '166534',
    '115E59',
    '1E40AF',
    '5B21B6',
    '9D174D',
  ];
  late final _original = widget.initial.withValues(alpha: 1);
  late Color _value = _original;
  late final _input = TextEditingController(text: _hex(_value));
  bool _valid = true;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _select(Color color) => setState(() {
    _value = color;
    _input.text = _hex(color);
    _valid = true;
  });

  void _type(String raw) => setState(() {
    final text = raw.trim();
    _valid = RegExp(r'^#?[0-9a-fA-F]{6}$').hasMatch(text);
    if (_valid) _value = _parse(text.replaceFirst('#', ''));
  });

  Color _parse(String hex) => colorFromHex(hex, enableAlpha: false)!;

  void _confirm() {
    if (!_valid) return;
    final hex = _hex(_value);
    _recent.removeWhere((color) => _hex(color) == hex);
    _recent.insert(0, _value);
    if (_recent.length > 8) _recent.removeLast();
    Navigator.pop(context, hex);
  }

  Widget _swatch(Color color, {String? label}) {
    final selected = _valid && _hex(color) == _hex(_value);
    return Semantics(
      selected: selected,
      button: true,
      child: Tooltip(
        message: label ?? _hex(color),
        child: Material(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
            side: BorderSide(color: Theme.of(context).dividerColor),
          ),
          color: color,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _select(color),
            child: selected
                ? Icon(
                    AppIcons.tick02,
                    size: AppSizes.px18,
                    color: color.computeLuminance() > 0.18
                        ? AppColor.blackColor
                        : AppColor.whiteColor,
                  )
                : null,
          ),
        ),
      ),
    );
  }

  Widget _row(Iterable<Color> colors) => Row(
    children: [
      for (final color in colors)
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xxs),
            child: SizedBox(height: AppSizes.px32, child: _swatch(color)),
          ),
        ),
      if (colors.length < 8) Spacer(flex: 8 - colors.length),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      insetPadding: const EdgeInsets.all(AppSpacing.md),
      contentPadding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      scrollable: true,
      title: Text(S.visualEditorPickColor, style: theme.textTheme.titleMedium),
      content: SizedBox(
        width: AppDimensions.dialogPickerWidth,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Directionality(
              textDirection: TextDirection.ltr,
              child: ColorPicker(
                pickerColor: _value,
                onColorChanged: _select,
                paletteType: PaletteType.hsvWithHue,
                colorPickerWidth:
                    (MediaQuery.sizeOf(context).width -
                            2 * (AppSpacing.md + AppSpacing.lg))
                        .clamp(AppSizes.px96, AppDimensions.dialogPickerWidth)
                        .toDouble(),
                pickerAreaHeightPercent: 0.42,
                pickerAreaBorderRadius: BorderRadius.circular(AppRadius.lg),
                displayThumbColor: true,
                enableAlpha: false,
                labelTypes: const [],
                portraitOnly: true,
              ),
            ),
            Row(
              children: [
                SizedBox.square(
                  dimension: AppSizes.px40,
                  child: _swatch(_original, label: S.reset),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: TextField(
                    key: const ValueKey('admin-color-hex'),
                    controller: _input,
                    textDirection: TextDirection.ltr,
                    onChanged: _type,
                    onSubmitted: (_) => _confirm(),
                    decoration: InputDecoration(
                      labelText: 'HEX',
                      isDense: true,
                      errorMaxLines: 3,
                      errorText: _valid ? null : S.visualEditorColorInvalid,
                      suffixIcon: IconButton(
                        tooltip: S.reset,
                        onPressed: () => _select(_original),
                        icon: const Icon(AppIcons.undo, size: AppSizes.px18),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            for (var i = 0; i < _tones.length; i += 8)
              _row(_tones.skip(i).take(8).map(_parse)),
            if (_recent.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(S.colorHistory, style: theme.textTheme.labelMedium),
              _row(_recent),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(S.cancel),
        ),
        FilledButton(
          onPressed: _valid ? _confirm : null,
          child: Text(S.visualEditorColorConfirm),
        ),
      ],
    );
  }
}
