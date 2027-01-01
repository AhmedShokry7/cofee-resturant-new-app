import 'package:admin_app/features/visual_editor/presentation/widgets/studio_dialog_widgets.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/feedback/admin_toastification.dart';

import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/constants/app_images.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/error/admin_error_message.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/features/visual_editor/domain/design_contract.dart';
import 'package:admin_app/features/visual_editor/domain/design_document_codec.dart';
import 'package:admin_app/features/visual_editor/domain/visual_editor_models.dart';
import 'package:admin_app/features/visual_editor/data/visual_editor_repository.dart';
import 'package:admin_app/features/visual_editor/data/design_image_upload.dart';
import 'package:admin_app/features/visual_editor/presentation/manager/visual_editor_cubit.dart';
import 'package:admin_app/features/visual_editor/presentation/widgets/visual_editor_color_picker.dart';
import 'package:admin_app/shared/widgets/admin_network_thumb.dart';

/// استوديو طبقة الشكل: ألوان الأدوار العشرة ومقياسا النص والتقويس.
///
/// دور يُسقط من الحقول يعني «دع ما عند الزبون كما هو» — الطبقة الحيّة
/// تُبنى من المدخلات غير الفارغة فقط، ومفتاح غائب لا يُكتب في المستند.
/// كل تطبيق كامل هو لمسة تراجع واحدة، لأن [VisualEditorCubit.updateTheme]
/// يستقبل الطبقة دفعة واحدة.
class ThemeStudioDialog extends StatefulWidget {
  const ThemeStudioDialog({
    super.key,
    required this.initialTheme,
    required this.cubit,
    this.isOwner = false,
    this.pickLogo = DesignImageUpload.pickAndUpload,
  });

  final DesignTheme initialTheme;

  /// يمرّر صراحةً: الحوار في مسار showDialog لا يرث مزوّد الصفحة، فالقراءة
  /// من سياقه تسقط بـ ProviderNotFoundException.
  final VisualEditorCubit cubit;
  final bool isOwner;
  final Future<String?> Function() pickLogo;

  @override
  State<ThemeStudioDialog> createState() => _ThemeStudioDialogState();
}

class _ThemeStudioDialogState extends State<ThemeStudioDialog> {
  final _presetAnchor = GlobalKey();
  final _screenAnchor = GlobalKey();
  final _brandAnchor = GlobalKey();
  final _colorsAnchor = GlobalKey();
  final _scaleAnchor = GlobalKey();
  void _jump(GlobalKey anchor) {
    final target = anchor.currentContext;
    if (target != null) Scrollable.ensureVisible(target);
  }

  bool _uploadingLogo = false;
  bool _showLogoLink = false;
  bool _savingModernApproval = false;
  bool? _modernApprovalSaved;
  bool _loadingThemePresets = true;
  List<DesignThemePresetInfo> _savedThemePresets = const [];
  String? _themePresetLoadError;
  final _themePresetName = TextEditingController();
  final _modernApprovalNote = TextEditingController();
  late final Map<DesignColorRole, TextEditingController> _colors;
  late final TextEditingController _textScale;
  late final TextEditingController _radiusScale;
  late final TextEditingController _minimumAppVersion;
  late final TextEditingController _appNameAr;
  late final TextEditingController _appNameEn;
  late final TextEditingController _logoUrl;
  late DesignPreset _preset;
  late DesignMotionPreset _motionPreset;
  late DesignSpacingScale _spacingScale;
  late DesignProductCardVariant _productCardVariant;
  late DesignHomeHeaderVariant _homeHeaderVariant;
  late DesignBottomNavigationVariant _bottomNavigationVariant;
  final Map<String, DesignPreset> _screenPresets = {};
  String _selectedScreenKey = 'home';

  @override
  void initState() {
    super.initState();
    _loadThemePresets();
    if (DesignContract.pageKeys.contains(widget.cubit.state.previewPageId)) {
      _selectedScreenKey = widget.cubit.state.previewPageId;
    }
    final current = widget.initialTheme;
    _preset = current.preset;
    _motionPreset = current.motionPreset;
    _spacingScale = current.spacingScale;
    _productCardVariant = current.componentVariants.productCard;
    _homeHeaderVariant = current.componentVariants.homeHeader;
    _bottomNavigationVariant = current.componentVariants.bottomNavigation;
    _screenPresets.addAll(current.screenPresets);
    _colors = {
      for (final role in DesignColorRole.values)
        role: TextEditingController(
          text: current.colors[role] ?? _defaultColor(role, _preset),
        ),
    };
    _textScale = TextEditingController(text: widget.initialTheme.textScale);
    _radiusScale = TextEditingController(text: widget.initialTheme.radiusScale);
    _minimumAppVersion = TextEditingController(
      text: widget.initialTheme.minimumAppVersion ?? '',
    );
    _appNameAr = TextEditingController(
      text: widget.initialTheme.appNameAr ?? 'غيم وسحب',
    );
    _appNameEn = TextEditingController(
      text: widget.initialTheme.appNameEn ?? 'Ghem & Sohob',
    );
    _logoUrl = TextEditingController(text: widget.initialTheme.logoUrl ?? '');
  }

  Future<void> _loadThemePresets() async {
    try {
      final presets = await widget.cubit.loadThemePresets();
      if (!mounted) return;
      setState(() {
        _savedThemePresets = presets;
        _themePresetLoadError = null;
        _loadingThemePresets = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _themePresetLoadError = S.visualEditorThemeLibraryUnavailable;
        _loadingThemePresets = false;
      });
    }
  }

  Future<void> _saveThemePreset() async {
    final name = _themePresetName.text.trim();
    if (name.isEmpty || name.length > 48) {
      _showThemePresetMessage(S.visualEditorThemePresetNameInvalid);
      return;
    }
    try {
      final saved = await widget.cubit.saveCurrentThemePreset(name);
      if (saved == null) {
        _showThemePresetMessage(S.visualEditorThemeLibraryUnavailable);
        return;
      }
      _themePresetName.clear();
      await _loadThemePresets();
      _showThemePresetMessage(S.visualEditorThemePresetSaved);
    } catch (_) {
      _showThemePresetMessage(S.visualEditorThemeLibraryUnavailable);
    }
  }

  Future<void> _deleteThemePreset(DesignThemePresetInfo preset) async {
    try {
      final deleted = await widget.cubit.deleteThemePreset(preset.id);
      if (!deleted) throw StateError('Theme preset could not be deleted.');
      await _loadThemePresets();
    } catch (_) {
      _showThemePresetMessage(S.visualEditorThemeLibraryUnavailable);
    }
  }

  Future<void> _approveModernTheme() async {
    final note = _modernApprovalNote.text.trim();
    if (note.isEmpty || note.length > 500 || _savingModernApproval) return;
    setState(() => _savingModernApproval = true);
    final saved = await widget.cubit.setModernThemeApproval(
      approved: true,
      note: note,
    );
    if (!mounted) return;
    setState(() {
      _savingModernApproval = false;
      _modernApprovalSaved = saved;
    });
  }

  Future<void> _applySavedTheme(DesignThemePresetInfo preset) async {
    final theme = preset.theme;
    final applied = await widget.cubit.applyThemePreset(preset.id);
    if (!mounted) return;
    if (!applied) {
      _showThemePresetMessage(S.visualEditorThemeLibraryUnavailable);
      return;
    }
    setState(() {
      _preset = theme.preset;
      _motionPreset = theme.motionPreset;
      _spacingScale = theme.spacingScale;
      _productCardVariant = theme.componentVariants.productCard;
      _homeHeaderVariant = theme.componentVariants.homeHeader;
      _bottomNavigationVariant = theme.componentVariants.bottomNavigation;
      _screenPresets
        ..clear()
        ..addAll(theme.screenPresets);
      for (final role in DesignColorRole.values) {
        _colors[role]!.text =
            theme.colors[role] ?? _defaultColor(role, theme.preset);
      }
      _textScale.text = theme.textScale ?? '';
      _radiusScale.text = theme.radiusScale ?? '';
      _minimumAppVersion.text = theme.minimumAppVersion ?? '';
      _appNameAr.text = theme.appNameAr ?? 'غيم وسحب';
      _appNameEn.text = theme.appNameEn ?? 'Ghem & Sohob';
      _logoUrl.text = theme.logoUrl ?? '';
      if (!_screenPresets.containsKey(_selectedScreenKey)) {
        _selectedScreenKey = 'home';
      }
    });
  }

  void _showThemePresetMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showAppToast(SnackBar(content: Text(message)));
  }

  String _defaultColor(DesignColorRole role, DesignPreset preset) {
    if (preset == DesignPreset.classic) {
      return switch (role) {
        DesignColorRole.primary => '#007C63',
        DesignColorRole.secondary => '#007B40',
        DesignColorRole.background => '#FFFFFF',
        DesignColorRole.surface => '#F9F9F9',
        DesignColorRole.textPrimary => '#000000',
        DesignColorRole.textSecondary => '#6B6B6B',
        DesignColorRole.border => '#E6E6E6',
        DesignColorRole.success => '#22C55E',
        DesignColorRole.error => '#DC2626',
        DesignColorRole.disabled => '#6B6B6B',
      };
    }
    return switch (role) {
      DesignColorRole.primary => '#075E4B',
      DesignColorRole.secondary => '#C7925B',
      DesignColorRole.background => '#F7F3ED',
      DesignColorRole.surface => '#FFFDF9',
      DesignColorRole.textPrimary => '#2E241E',
      DesignColorRole.textSecondary => '#75675D',
      DesignColorRole.border => '#E7DED1',
      DesignColorRole.success => '#2F7A59',
      DesignColorRole.error => '#B84A3C',
      DesignColorRole.disabled => '#8C8178',
    };
  }

  @override
  void dispose() {
    for (final controller in _colors.values) {
      controller.dispose();
    }
    _textScale.dispose();
    _radiusScale.dispose();
    _minimumAppVersion.dispose();
    _appNameAr.dispose();
    _appNameEn.dispose();
    _logoUrl.dispose();
    _themePresetName.dispose();
    _modernApprovalNote.dispose();
    super.dispose();
  }

  /// الطبقة كما يملؤها الحقول الآن: القيم الفارغة دورًا غائبًا.
  DesignTheme get _currentTheme => DesignTheme(
    colors: {
      for (final entry in _colors.entries)
        if (_validHex(entry.value.text) &&
            entry.value.text.trim().toUpperCase() !=
                _defaultColor(entry.key, _preset))
          entry.key: entry.value.text.trim(),
    },
    textScale: _textScale.text.trim().isEmpty ? null : _textScale.text.trim(),
    radiusScale: _radiusScale.text.trim().isEmpty
        ? null
        : _radiusScale.text.trim(),
    minimumAppVersion:
        _minimumAppVersion.text.trim().isEmpty || !_minimumAppVersionValid
        ? null
        : _minimumAppVersion.text.trim(),
    appNameAr: _appNameAr.text.trim().isEmpty ? null : _appNameAr.text.trim(),
    appNameEn: _appNameEn.text.trim().isEmpty ? null : _appNameEn.text.trim(),
    logoUrl: _logoUrl.text.trim().isEmpty ? null : _logoUrl.text.trim(),
    preset: _preset,
    motionPreset: _motionPreset,
    spacingScale: _spacingScale,
    componentVariants: DesignComponentVariants(
      productCard: _productCardVariant,
      homeHeader: _homeHeaderVariant,
      bottomNavigation: _bottomNavigationVariant,
    ),
    screenPresets: Map.unmodifiable(_screenPresets),
  );

  bool get _logoIsValid {
    final value = _logoUrl.text.trim();
    if (value.isEmpty) return true;
    return value.startsWith('http://') || value.startsWith('https://');
  }

  bool get _minimumAppVersionValid {
    final value = _minimumAppVersion.text.trim();
    return value.isEmpty || DesignContract.isValidAppVersion(value);
  }

  bool get _themeInputValid =>
      !_uploadingLogo &&
      _minimumAppVersionValid &&
      _logoIsValid &&
      _colors.values.every(
        (controller) =>
            controller.text.trim().isEmpty || _validHex(controller.text),
      );

  /// `#RRGGBB` أو `#AARRGGBB` — كما تدقق القاعدة قبل أن يصل المستند إليها.
  bool _validHex(String raw) {
    final value = raw.trim();
    if (!value.startsWith('#')) return false;
    final hex = value.substring(1);
    if (hex.length != 6 && hex.length != 8) return false;
    return int.tryParse(hex, radix: 16) != null;
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final muted = dark ? AppColor.darkTextSecondary : AppColor.adminMuted;
    final body = dark ? AppColor.darkText : AppColor.adminBody;
    return AlertDialog(
      insetPadding: const EdgeInsets.all(AppSpacing.md),
      title: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StudioDialogHeading(AppIcons.paintBrush, S.studioIdentity),
          const SizedBox(height: AppSpacing.sm),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final link in [
                  (_brandAnchor, S.studioNameAndLogo),
                  (_colorsAnchor, S.studioAppColors),
                  (_screenAnchor, S.screenPalette),
                  (_presetAnchor, S.studioPresets),
                  (_scaleAnchor, S.visualEditorThemeScales),
                ])
                  TextButton(
                    key: ValueKey('jump-${link.$2}'),
                    onPressed: () => _jump(link.$1),
                    child: Text(link.$2),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
        ],
      ),
      contentPadding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      content: SizedBox(
        width: AppDimensions.dialogWideWidth,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              _brandPanel(context),
              const SizedBox(height: AppSpacing.lg),
              Text(
                S.studioAppColors,
                key: _colorsAnchor,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: AppSpacing.sm),
              LayoutBuilder(
                builder: (context, box) {
                  final scale = MediaQuery.textScalerOf(context).scale(1);
                  final columns =
                      box.maxWidth >= AppDimensions.dialogFormWidth * scale
                      ? 2
                      : 1;
                  final width =
                      (box.maxWidth - (columns - 1) * AppSpacing.sm) / columns;
                  return Wrap(
                    key: const ValueKey('theme-color-grid'),
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      for (final role in DesignColorRole.values)
                        SizedBox(
                          width: width,
                          child: _RoleColorRow(
                            role: role,
                            controller: _colors[role]!,
                            onColorChanged: (hex) {
                              setState(() => _colors[role]!.text = hex);
                              _applyThemeLive();
                            },
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: AppSpacing.xl),
              Text(
                S.studioPresets,
                key: _presetAnchor,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: AppSpacing.sm),
              _ScaleDropdown(
                label: S.visualEditorThemePreset,
                options: DesignPreset.values.map((value) => value.key).toList(),
                optionLabel: _themeOptionLabel,
                value: _preset.key,
                onChanged: (value) {
                  final next = DesignPreset.parse(value);
                  if (next == null) return;
                  setState(() {
                    for (final role in DesignColorRole.values) {
                      final controller = _colors[role]!;
                      if (controller.text.trim().toUpperCase() ==
                          _defaultColor(role, _preset)) {
                        controller.text = _defaultColor(role, next);
                      }
                    }
                    _preset = next;
                    final variants = next == DesignPreset.modern
                        ? DesignComponentVariants.modern
                        : DesignComponentVariants.none;
                    _productCardVariant = variants.productCard;
                    _homeHeaderVariant = variants.homeHeader;
                    _bottomNavigationVariant = variants.bottomNavigation;
                    _applyThemeLive();
                  });
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              Card(
                key: const ValueKey('theme-compatibility-summary'),
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        S.visualEditorThemeCompatibility,
                        style: TextStyle(
                          fontSize: AppFontSizes.size12,
                          fontWeight: AppFontWeights.semiBold,
                          color: body,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        S.visualEditorThemeSchema(
                          _currentTheme.requiresV3
                              ? DesignContract.readableSchemaVersion
                              : DesignContract.legacyThemeSchemaVersion,
                        ),
                        style: TextStyle(
                          fontSize: AppFontSizes.size12,
                          color: muted,
                        ),
                      ),
                      Text(
                        _currentTheme.minimumAppVersion == null
                            ? S.visualEditorThemeNoMinimumVersion
                            : S.visualEditorThemeMinimumVersion(
                                _currentTheme.minimumAppVersion!,
                              ),
                        style: TextStyle(
                          fontSize: AppFontSizes.size12,
                          color: muted,
                        ),
                      ),
                      if (_currentTheme.requiresModernApproval) ...[
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          S.visualEditorModernApprovalRequired,
                          style: TextStyle(
                            fontSize: AppFontSizes.size12,
                            color: AppColor.adminWarning,
                          ),
                        ),
                        if (widget.isOwner) ...[
                          const SizedBox(height: AppSpacing.sm),
                          TextField(
                            key: const ValueKey('modern-approval-note'),
                            controller: _modernApprovalNote,
                            maxLength: 500,
                            maxLines: 2,
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              labelText: S.visualEditorModernApprovalNote,
                              counterText: '',
                            ),
                          ),
                          Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: FilledButton(
                              key: const ValueKey('modern-approval-submit'),
                              onPressed:
                                  _savingModernApproval ||
                                      _modernApprovalNote.text.trim().isEmpty ||
                                      _modernApprovalNote.text.trim().length >
                                          500
                                  ? null
                                  : _approveModernTheme,
                              child: _savingModernApproval
                                  ? const SizedBox.square(
                                      dimension: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : Text(S.visualEditorModernApprovalSubmit),
                            ),
                          ),
                          if (_modernApprovalSaved != null)
                            Text(
                              _modernApprovalSaved!
                                  ? S.visualEditorModernApprovalSaved
                                  : S.visualEditorModernApprovalFailed,
                              key: const ValueKey('modern-approval-result'),
                              style: TextStyle(
                                color: _modernApprovalSaved!
                                    ? AppColor.adminAccent
                                    : AppColor.errorColor,
                              ),
                            ),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                S.visualEditorThemeLibrary,
                style: TextStyle(
                  fontSize: AppFontSizes.size12,
                  fontWeight: AppFontWeights.semiBold,
                  color: muted,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                S.visualEditorThemeLibraryShared,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: muted),
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const ValueKey('theme-preset-name'),
                      controller: _themePresetName,
                      maxLength: 48,
                      decoration: InputDecoration(
                        labelText: S.visualEditorThemePresetName,
                        counterText: '',
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  IconButton.filled(
                    key: const ValueKey('theme-preset-save'),
                    style: IconButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      foregroundColor: Theme.of(context).colorScheme.onPrimary,
                    ),
                    tooltip: S.visualEditorThemePresetDuplicate,
                    onPressed: _themeInputValid ? _saveThemePreset : null,
                    icon: const Icon(AppIcons.copy01, size: AppSizes.px18),
                  ),
                ],
              ),
              if (_loadingThemePresets)
                Text(
                  S.visualEditorThemeLibraryLoading,
                  style: TextStyle(fontSize: AppFontSizes.size12, color: muted),
                )
              else if (_themePresetLoadError != null)
                Text(
                  _themePresetLoadError!,
                  style: TextStyle(color: AppColor.errorColor),
                )
              else if (_savedThemePresets.isEmpty)
                Text(
                  S.visualEditorThemeLibraryEmpty,
                  style: TextStyle(fontSize: AppFontSizes.size12, color: muted),
                )
              else
                for (final savedPreset in _savedThemePresets)
                  ListTile(
                    key: ValueKey('theme-preset-${savedPreset.id}'),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(savedPreset.name),
                    subtitle: Text(
                      '${_themeOptionLabel(savedPreset.theme.preset.key)} · '
                      '${S.visualEditorThemeSchema(savedPreset.theme.requiresV3 ? DesignContract.readableSchemaVersion : DesignContract.legacyThemeSchemaVersion)}',
                    ),
                    trailing: Wrap(
                      spacing: 0,
                      children: [
                        IconButton(
                          tooltip: S.visualEditorThemePresetApply,
                          onPressed: () => _applySavedTheme(savedPreset),
                          icon: const Icon(AppIcons.checkmarkCircle01),
                        ),
                        IconButton(
                          tooltip: S.visualEditorThemePresetDelete,
                          onPressed: () => _deleteThemePreset(savedPreset),
                          icon: const Icon(AppIcons.delete01),
                        ),
                      ],
                    ),
                  ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                S.visualEditorThemeScales,
                key: _scaleAnchor,
                style: TextStyle(
                  fontSize: AppFontSizes.size12,
                  fontWeight: AppFontWeights.semiBold,
                  color: muted,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                key: const ValueKey('theme-minimum-app-version'),
                controller: _minimumAppVersion,
                keyboardType: TextInputType.text,
                onChanged: (_) {
                  setState(() {});
                  if (_minimumAppVersionValid) _applyThemeLive();
                },
                decoration: InputDecoration(
                  labelText: S.visualEditorMinimumAppVersion,
                  helperText: _minimumAppVersionValid
                      ? S.visualEditorMinimumAppVersionHint
                      : null,
                  errorText: _minimumAppVersionValid
                      ? null
                      : S.visualEditorMinimumAppVersionInvalid,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              _ScaleDropdown(
                label: S.visualEditorTextScale,
                options: DesignContract.textScales,
                value: _textScale.text.isEmpty ? null : _textScale.text,
                onChanged: (value) => setState(() {
                  _textScale.text = value ?? '';
                  _applyThemeLive();
                }),
              ),
              const SizedBox(height: AppSpacing.sm),
              _ScaleDropdown(
                label: S.visualEditorRadiusScale,
                options: DesignContract.radiusScales,
                value: _radiusScale.text.isEmpty ? null : _radiusScale.text,
                onChanged: (value) => setState(() {
                  _radiusScale.text = value ?? '';
                  _applyThemeLive();
                }),
              ),
              const SizedBox(height: AppSpacing.sm),
              _ScaleDropdown(
                label: S.visualEditorSpacingScale,
                options: DesignSpacingScale.values
                    .map((value) => value.key)
                    .toList(),
                optionLabel: _themeOptionLabel,
                value: _spacingScale.key,
                onChanged: (value) => setState(() {
                  _spacingScale =
                      DesignSpacingScale.parse(value) ??
                      DesignSpacingScale.balanced;
                  _applyThemeLive();
                }),
              ),
              const SizedBox(height: AppSpacing.sm),
              _ScaleDropdown(
                label: S.visualEditorMotionPreset,
                options: DesignMotionPreset.values
                    .map((value) => value.key)
                    .toList(),
                optionLabel: _themeOptionLabel,
                value: _motionPreset.key,
                onChanged: (value) => setState(() {
                  _motionPreset =
                      DesignMotionPreset.parse(value) ??
                      DesignMotionPreset.standard;
                  _applyThemeLive();
                }),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                S.visualEditorComponentVariants,
                style: TextStyle(
                  fontSize: AppFontSizes.size12,
                  fontWeight: AppFontWeights.semiBold,
                  color: muted,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              _ScaleDropdown(
                label: S.visualEditorProductCardVariant,
                options: DesignProductCardVariant.values
                    .map((value) => value.key)
                    .toList(),
                optionLabel: _themeOptionLabel,
                value: _productCardVariant.key,
                onChanged: (value) => setState(() {
                  _productCardVariant =
                      DesignProductCardVariant.parse(value) ??
                      DesignProductCardVariant.classic;
                  _applyThemeLive();
                }),
              ),
              const SizedBox(height: AppSpacing.sm),
              _ScaleDropdown(
                label: S.visualEditorHomeHeaderVariant,
                options: DesignHomeHeaderVariant.values
                    .map((value) => value.key)
                    .toList(),
                optionLabel: _themeOptionLabel,
                value: _homeHeaderVariant.key,
                onChanged: (value) => setState(() {
                  _homeHeaderVariant =
                      DesignHomeHeaderVariant.parse(value) ??
                      DesignHomeHeaderVariant.classic;
                  _applyThemeLive();
                }),
              ),
              const SizedBox(height: AppSpacing.sm),
              _ScaleDropdown(
                label: S.visualEditorBottomNavigationVariant,
                options: DesignBottomNavigationVariant.values
                    .map((value) => value.key)
                    .toList(),
                optionLabel: _themeOptionLabel,
                value: _bottomNavigationVariant.key,
                onChanged: (value) => setState(() {
                  _bottomNavigationVariant =
                      DesignBottomNavigationVariant.parse(value) ??
                      DesignBottomNavigationVariant.classic;
                  _applyThemeLive();
                }),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                S.visualEditorScreenOverrides,
                style: TextStyle(
                  fontSize: AppFontSizes.size12,
                  fontWeight: AppFontWeights.semiBold,
                  color: muted,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                S.screenPalette,
                key: _screenAnchor,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: AppSpacing.sm),
              _ScaleDropdown(
                key: const ValueKey('theme-screen-selector'),
                label: S.visualEditorOverrideScreen,
                options: DesignContract.pageKeys,
                value: _selectedScreenKey,
                optionLabel: _screenLabel,
                onChanged: (value) {
                  if (value == null ||
                      !DesignContract.pageKeys.contains(value)) {
                    return;
                  }
                  setState(() => _selectedScreenKey = value);
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              _ScaleDropdown(
                key: const ValueKey('theme-screen-preset'),
                label: S.visualEditorScreenPreset,
                options: DesignPreset.values.map((value) => value.key).toList(),
                value: _screenPresets[_selectedScreenKey]?.key,
                optionLabel: _themeOptionLabel,
                onChanged: (value) {
                  setState(() {
                    final next = DesignPreset.parse(value);
                    if (next == null) {
                      _screenPresets.remove(_selectedScreenKey);
                    } else {
                      _screenPresets[_selectedScreenKey] = next;
                    }
                    _applyThemeLive();
                  });
                },
              ),
              const SizedBox(height: AppSpacing.md),
              Padding(
                padding: const EdgeInsetsDirectional.only(top: 4),
                child: Text(
                  S.visualEditorScreenPresetHint,
                  style: TextStyle(fontSize: AppFontSizes.size10, color: muted),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              _screenPalette(context),
            ],
          ),
        ),
      ),
      actions: [
        TextButton.icon(
          key: const ValueKey('theme-import-json'),
          onPressed: _themeInputValid ? _importThemeFromClipboard : null,
          icon: const Icon(AppIcons.clipboard),
          label: Text(S.visualEditorThemeImport),
        ),
        TextButton.icon(
          key: const ValueKey('theme-export-json'),
          onPressed: _themeInputValid ? _exportThemeToClipboard : null,
          icon: const Icon(AppIcons.copy01),
          label: Text(S.visualEditorThemeExport),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(S.cancel),
        ),
        FilledButton(
          onPressed: _themeInputValid
              ? () {
                  final theme = _currentTheme;
                  widget.cubit.updateTheme(theme);
                  Navigator.of(context).pop();
                  ScaffoldMessenger.of(context).showAppToast(
                    SnackBar(content: Text(S.visualEditorThemeApplied)),
                  );
                }
              : null,
          child: Text(S.save),
        ),
      ],
    );
  }

  Widget _brandPanel(BuildContext context) {
    final theme = Theme.of(context);
    final url = _logoUrl.text.trim();
    final preview = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          button: true,
          label: S.changeImage,
          child: InkWell(
            onTap: _uploadingLogo ? null : _pickLogo,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.xl),
              child: SizedBox.square(
                dimension: AppSizes.px72,
                child: _uploadingLogo
                    ? const Center(
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : url.isNotEmpty && _logoIsValid
                    ? AdminNetworkThumb(
                        imageUrl: url,
                        size: AppSizes.px72,
                        fit: BoxFit.cover,
                      )
                    : ColoredBox(
                        color: AppColor.adminAccent,
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.sm),
                          child: Image.asset(
                            AppImages.logo,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        for (final input in [_appNameAr, _appNameEn])
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: input,
            builder: (_, value, _) => Text(
              value.text.trim(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelMedium,
              textDirection: input == _appNameAr
                  ? TextDirection.rtl
                  : TextDirection.ltr,
            ),
          ),
      ],
    );
    final fields = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final input in [
          _appNameAr,
          _appNameEn,
          if (_showLogoLink) _logoUrl,
        ])
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: TextField(
              controller: input,
              enabled: input != _logoUrl || !_uploadingLogo,
              textDirection: input == _appNameAr
                  ? TextDirection.rtl
                  : TextDirection.ltr,
              maxLength: input == _logoUrl ? 2048 : 80,
              onChanged: (_) {
                if (input == _logoUrl) setState(() {});
                _applyThemeLive();
              },
              decoration: InputDecoration(
                counterText: '',
                isDense: true,
                labelText: input == _logoUrl
                    ? S.visualEditorBrandLogoUrl
                    : input == _appNameAr
                    ? S.visualEditorBrandNameAr
                    : S.visualEditorBrandNameEn,
                errorText: input == _logoUrl && !_logoIsValid
                    ? S.visualEditorBrandHint
                    : null,
                suffixIcon: input == _logoUrl && url.isNotEmpty
                    ? IconButton(
                        tooltip: S.reset,
                        onPressed: () {
                          setState(_logoUrl.clear);
                          _applyThemeLive();
                        },
                        icon: const Icon(AppIcons.undo, size: AppSizes.px16),
                      )
                    : null,
              ),
            ),
          ),
        Wrap(
          spacing: AppSpacing.sm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilledButton.icon(
              key: const ValueKey('brand-upload-device'),
              onPressed: _uploadingLogo ? null : _pickLogo,
              icon: const Icon(AppIcons.upload01, size: AppSizes.px18),
              label: Text(
                _uploadingLogo ? S.uploadingImage : S.uploadFromDevice,
              ),
            ),
            TextButton(
              key: const ValueKey('brand-url-toggle'),
              onPressed: _uploadingLogo || !_logoIsValid
                  ? null
                  : () => setState(() => _showLogoLink = !_showLogoLink),
              child: Text(_showLogoLink ? S.hideLogoLink : S.useLogoLink),
            ),
            if (url.isNotEmpty && !_showLogoLink)
              IconButton(
                tooltip: S.reset,
                onPressed: _uploadingLogo
                    ? null
                    : () {
                        setState(_logoUrl.clear);
                        _applyThemeLive();
                      },
                icon: const Icon(AppIcons.undo, size: AppSizes.px16),
              ),
          ],
        ),
      ],
    );
    return Container(
      key: _brandAnchor,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: theme.dividerColor),
        color: theme.colorScheme.surfaceContainerLow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, box) =>
                box.maxWidth >=
                    AppDimensions.dialogFormWidth *
                        MediaQuery.textScalerOf(context).scale(1)
                ? Row(
                    children: [
                      Expanded(flex: 2, child: preview),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(flex: 5, child: fields),
                    ],
                  )
                : Column(children: [preview, fields]),
          ),
          const Divider(),
          Text(
            S.brandShortcutHint,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _screenPalette(BuildContext context) {
    final page = _selectedScreenKey;
    final colors = widget.cubit.screenColors(page);
    final roles = {
      'screenBackground': (S.studioRoleBackground, DesignColorRole.background),
      'screenPrimary': (S.studioRolePrimary, DesignColorRole.primary),
      'screenSurface': (S.studioRoleSurface, DesignColorRole.surface),
      'screenText': (S.studioRoleTextPrimary, DesignColorRole.textPrimary),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(S.screenPaletteHint, style: Theme.of(context).textTheme.bodySmall),
        for (final entry in roles.entries)
          ListTile(
            key: ValueKey('page-color-$page-${entry.key}'),
            contentPadding: EdgeInsets.zero,
            leading: Container(
              width: AppSizes.px36,
              height: AppSizes.px36,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: Theme.of(context).dividerColor),
                color: visualEditorParseColor(
                  colors[entry.key] ?? _colors[entry.value.$2]!.text,
                ),
              ),
            ),
            title: Text(entry.value.$1),
            subtitle: Text(
              colors[entry.key] ?? _colors[entry.value.$2]!.text,
              textDirection: TextDirection.ltr,
            ),
            trailing: colors.containsKey(entry.key)
                ? IconButton(
                    tooltip: S.reset,
                    icon: const Icon(AppIcons.undo, size: AppSizes.px18),
                    onPressed: () {
                      widget.cubit.setScreenColors(
                        page,
                        {...colors}..remove(entry.key),
                      );
                      setState(() {});
                    },
                  )
                : const Icon(AppIcons.paintBrush, size: AppSizes.px18),
            onTap: () async {
              final result = await showVisualEditorColorPicker(
                context: context,
                initialColor: visualEditorParseColor(
                  colors[entry.key] ?? _colors[entry.value.$2]!.text,
                ),
              );
              if (!mounted || result == null) return;
              widget.cubit.setScreenColors(page, {
                ...colors,
                entry.key: result,
              });
              setState(() {});
            },
          ),
        if (colors.isNotEmpty)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton.icon(
              icon: const Icon(AppIcons.undo, size: AppSizes.px16),
              label: Text(S.reset),
              onPressed: () {
                widget.cubit.setScreenColors(page, {});
                setState(() {});
              },
            ),
          ),
      ],
    );
  }

  void _applyThemeLive() {
    if (!_themeInputValid) return;
    widget.cubit.updateTheme(_currentTheme, recordUndo: false);
  }

  Future<void> _exportThemeToClipboard() async {
    final theme = _currentTheme;
    final document = <String, dynamic>{
      'schema_version': theme.requiresV3
          ? DesignContract.readableSchemaVersion
          : DesignContract.legacyThemeSchemaVersion,
      'theme': theme.toJson() ?? <String, dynamic>{},
    };
    try {
      await Clipboard.setData(
        ClipboardData(
          text: const JsonEncoder.withIndent('  ').convert(document),
        ),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showAppToast(SnackBar(content: Text(S.visualEditorThemeExported)));
    } on PlatformException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showAppToast(
        SnackBar(content: Text(S.visualEditorThemeClipboardUnavailable)),
      );
    }
  }

  Future<void> _importThemeFromClipboard() async {
    try {
      final clipboard = await Clipboard.getData('text/plain');
      if (!mounted) return;
      final decoded = jsonDecode(clipboard?.text ?? '');
      if (decoded is! Map ||
          decoded.keys.any(
            (key) => key != 'schema_version' && key != 'theme',
          ) ||
          decoded['schema_version'] is! int ||
          decoded['theme'] is! Map) {
        throw const FormatException('theme document shape');
      }

      final schemaVersion = decoded['schema_version'] as int;
      final currentDocument = DesignDocumentCodec.document(
        widget.cubit.state.componentsByPage,
      );
      currentDocument['schema_version'] = schemaVersion;
      currentDocument['theme'] = decoded['theme'];
      final pages = currentDocument['pages'] as List<dynamic>;
      if (pages.isEmpty) {
        currentDocument['pages'] = [
          DesignDocumentCodec.pageEntry('home', const <EditableComponent>[]),
        ];
      }
      if (DesignDocumentCodec.validate(currentDocument) != null) {
        throw const FormatException('theme document validation');
      }

      final imported = DesignDocumentCodec.themeOf(currentDocument);
      setState(() {
        _preset = imported.preset;
        _motionPreset = imported.motionPreset;
        _spacingScale = imported.spacingScale;
        _productCardVariant = imported.componentVariants.productCard;
        _homeHeaderVariant = imported.componentVariants.homeHeader;
        _bottomNavigationVariant = imported.componentVariants.bottomNavigation;
        _screenPresets
          ..clear()
          ..addAll(imported.screenPresets);
        for (final role in DesignColorRole.values) {
          _colors[role]!.text =
              imported.colors[role] ?? _defaultColor(role, imported.preset);
        }
        _textScale.text = imported.textScale ?? '';
        _radiusScale.text = imported.radiusScale ?? '';
        _minimumAppVersion.text = imported.minimumAppVersion ?? '';
        _appNameAr.text = imported.appNameAr ?? 'غيم وسحب';
        _appNameEn.text = imported.appNameEn ?? 'Ghem & Sohob';
        _logoUrl.text = imported.logoUrl ?? '';
        if (!_screenPresets.containsKey(_selectedScreenKey)) {
          _selectedScreenKey = 'home';
        }
      });
      widget.cubit.updateTheme(imported);
      ScaffoldMessenger.of(context)
          .showAppToast(SnackBar(content: Text(S.visualEditorThemeImported)));
    } on FormatException {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showAppToast(SnackBar(content: Text(S.visualEditorThemeImportInvalid)));
    } on PlatformException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showAppToast(
        SnackBar(content: Text(S.visualEditorThemeClipboardUnavailable)),
      );
    }
  }

  String _themeOptionLabel(String key) {
    final arabic = AppLocale.instance.isArabic;
    return switch (key) {
      'classic' => arabic ? 'كلاسيكي' : 'Classic',
      'modern' => arabic ? 'حديث' : 'Modern',
      'inherit' => arabic ? 'استخدام العام' : 'Inherit global',
      'reduced' => arabic ? 'حركة مخفّضة' : 'Reduced motion',
      'standard' => arabic ? 'قياسي' : 'Standard',
      'expressive' => arabic ? 'تعبيري' : 'Expressive',
      'compact' => arabic ? 'مضغوط' : 'Compact',
      'balanced' => arabic ? 'متوازن' : 'Balanced',
      'spacious' => arabic ? 'واسع' : 'Spacious',
      'editorial' => arabic ? 'تحريري' : 'Editorial',
      'floating' => arabic ? 'عائم' : 'Floating',
      _ => key,
    };
  }

  String _screenLabel(String key) {
    if (AppLocale.instance.isArabic) {
      return EditorPages.findById(key)?.label ?? key;
    }
    return switch (key) {
      'home' => 'Home',
      'categories' => 'Catalog',
      'product_details' => 'Product details',
      'cart' => 'Cart',
      'checkout' => 'Checkout',
      'payment_success' => 'Payment success',
      'orders' => 'Orders',
      'loyalty' => 'Loyalty',
      'my_reservations' => 'Reservations',
      'my_product_subscriptions' => 'Product subscriptions',
      _ => key.replaceAll('_', ' '),
    };
  }

  Future<void> _pickLogo() async {
    setState(() => _uploadingLogo = true);
    try {
      final url = await widget.pickLogo();
      if (!mounted || url == null) return;
      _logoUrl.text = url;
      _showLogoLink = false;
      _uploadingLogo = false;
      _applyThemeLive();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showAppToast(
          SnackBar(
            content: Text(
              adminErrorMessage(error, fallback: S.imageCouldNotBeOpened),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _uploadingLogo = false);
    }
  }
}

class _RoleColorRow extends StatelessWidget {
  const _RoleColorRow({
    required this.role,
    required this.controller,
    required this.onColorChanged,
  });
  final DesignColorRole role;
  final TextEditingController controller;
  final ValueChanged<String> onColorChanged;
  String get _label => switch (role) {
    DesignColorRole.primary => S.studioRolePrimary,
    DesignColorRole.secondary => S.studioRoleSecondary,
    DesignColorRole.background => S.studioRoleBackground,
    DesignColorRole.surface => S.studioRoleSurface,
    DesignColorRole.textPrimary => S.studioRoleTextPrimary,
    DesignColorRole.textSecondary => S.studioRoleTextSecondary,
    DesignColorRole.border => S.studioRoleBorder,
    DesignColorRole.success => S.studioRoleSuccess,
    DesignColorRole.error => S.studioRoleError,
    DesignColorRole.disabled => S.studioRoleDisabled,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final hex = value.text.trim().toUpperCase();
        final color = visualEditorParseColor(hex);
        return Material(
          color: theme.colorScheme.surface,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            side: BorderSide(color: theme.dividerColor),
          ),
          child: InkWell(
            key: ValueKey('studio-role-${role.key}'),
            onTap: () async {
              final picked = await showVisualEditorColorPicker(
                context: context,
                initialColor: color,
              );
              if (context.mounted && picked != null) onColorChanged(picked);
            },
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  Container(
                    width: AppSizes.px40,
                    height: AppSizes.px40,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      color: color,
                      border: Border.all(color: theme.dividerColor),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_label, style: theme.textTheme.labelLarge),
                        Text(
                          hex,
                          textDirection: TextDirection.ltr,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Icon(
                    AppIcons.edit01,
                    size: AppSizes.px16,
                    color: theme.colorScheme.primary,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// مقياس من قائمة العقد (textScales/radiusScales)، و«بدون» يعيد الأصل.
class _ScaleDropdown extends StatelessWidget {
  const _ScaleDropdown({
    super.key,
    required this.label,
    required this.options,
    required this.value,
    required this.onChanged,
    this.optionLabel,
  });

  final String label;
  final List<String> options;
  final String? value;
  final void Function(String?) onChanged;
  final String Function(String)? optionLabel;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final body = dark ? AppColor.darkText : AppColor.adminBody;
    final valid = value == null || options.contains(value);
    return LayoutBuilder(
      builder: (context, constraints) {
        final dropdown = DropdownButtonFormField<String>(
          icon: const Icon(AppIcons.arrowDown01, size: AppSizes.px16),
          isExpanded: true,
          initialValue: valid ? value : null,
          isDense: true,
          items: [
            DropdownMenuItem(
              child: Text(
                S.visualEditorThemeNone,
                style: TextStyle(fontSize: AppFontSizes.size12),
              ),
            ),
            for (final option in options)
              DropdownMenuItem(
                value: option,
                child: Text(
                  optionLabel?.call(option) ?? option,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: AppFontSizes.size12),
                ),
              ),
          ],
          onChanged: onChanged,
        );
        final labelText = Text(
          label,
          style: TextStyle(fontSize: AppFontSizes.size12, color: body),
        );
        if (constraints.maxWidth < 420) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              labelText,
              const SizedBox(height: AppSpacing.xs),
              dropdown,
            ],
          );
        }
        return Row(
          children: [
            SizedBox(width: 120, child: labelText),
            Expanded(child: dropdown),
          ],
        );
      },
    );
  }
}
