import 'package:new_coffee/shared/widgets/custom_btn.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/motion_tokens.dart';
import 'package:new_coffee/core/theme/semantic_colors.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/tokens.dart';

class CustomTextFormField extends StatefulWidget {
  final String hint;
  final String? label;
  final TextEditingController? controller;

  /// Supplied when something outside the field has to react to focus, e.g. to
  /// show a suggestion list while typing.
  final FocusNode? focusNode;
  final String? Function(String?)? validator;
  final void Function(String?)? onSaved;
  final AutovalidateMode? autovalidateMode;
  final bool obscureText;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final void Function(String)? onChanged;

  /// The one glyph that says what the field holds.
  ///
  /// The field, not the screen, picks its size, its colour and how far it sits
  /// from the text, so an address box on the sign-in page and one on the
  /// address page are the same box. Use [prefixIcon] only when the leading
  /// thing is not a glyph - a search pill, for instance.
  ///
  /// Screens pass `icon: AppIcons.mail`; they never pass `Icon(...)` with their
  /// own size or their own grey.
  final IconData? icon;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final double? padding;
  final List<TextInputFormatter>? inputFormatters;

  /// Space below the field. Defaults to a screen margin (set
  /// [AppSpacing.sm] for denser forms).
  final double bottomPadding;

  /// A value the customer reads rather than edits.
  ///
  /// Use it when the field shows something a form cannot change on its own -
  /// the sign-in e-mail, which the server only moves after a confirmation
  /// link. An ordinary editable box that silently discards what was typed
  /// tells the customer their change was saved.
  final bool readOnly;

  /// Whether focus adds a tinted fill behind the field contents.
  final bool showFocusTint;

  /// A line under the field that explains a [readOnly] value or an input rule.
  final String? helper;

  const CustomTextFormField({
    super.key,
    required this.hint,
    this.label,
    this.controller,
    this.focusNode,
    this.validator,
    this.onSaved,
    this.autovalidateMode,
    this.obscureText = false,
    this.keyboardType,
    this.textInputAction = TextInputAction.next,
    this.onChanged,
    this.icon,
    this.prefixIcon,
    this.suffixIcon,
    this.padding,
    this.inputFormatters,
    this.bottomPadding = AppSpacing.lg,
    this.readOnly = false,
    this.showFocusTint = true,
    this.helper,
  });

  @override
  State<CustomTextFormField> createState() => _CustomTextFormFieldState();
}

class _CustomTextFormFieldState extends State<CustomTextFormField> {
  static const double _fieldRadius = AppDimensions.fieldRadius;

  /// A helper is a whole sentence — the longest one explains that the e-mail
  /// only moves after a confirmation link. The decorator allows a single line
  /// by default and would end that sentence in an ellipsis.
  static const int _helperMaxLines = 3;

  late bool _isObscure;
  bool _isFocused = false;

  @override
  void initState() {
    super.initState();
    _isObscure = widget.obscureText;
  }

  @override
  void didUpdateWidget(covariant CustomTextFormField oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.obscureText != widget.obscureText) {
      _isObscure = widget.obscureText;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final modern = theme.extension<AppThemeSettings>()?.isModern ?? false;
    final semantic = theme.extension<AppSemanticColors>();
    final focusColor = modern
        ? (semantic?.focus ?? scheme.primary)
        : AppColor.secondryColor;
    final textColor = modern ? scheme.onSurface : AppColor.inputTextColor;
    final hintColor = modern
        ? scheme.onSurfaceVariant
        : AppColor.inputTextColor;
    final borderColor = _isFocused
        ? focusColor
        : modern
        ? scheme.outlineVariant
        : AppColor.borderColor;

    return Padding(
      padding: EdgeInsets.only(bottom: widget.bottomPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.label != null) ...[
            Padding(
              padding: EdgeInsets.only(
                bottom: AppSpacing.sm,
                left: AppSpacing.xs,
                right: AppSpacing.xs,
              ),
              child: Text(
                widget.label!,
                style: AppFonts.semiBold14(context)
                    .copyWith(color: context.customerOnSurfaceVariant),
              ),
            ),
          ],
          AnimatedContainer(
            duration: MotionTokens.stateChange,
            curve: MotionTokens.easeOutCurve,
            decoration: BoxDecoration(
              color: !widget.showFocusTint
                  ? AppColor.transparent
                  : _isFocused
                  ? Color.lerp(scheme.surface, focusColor, AppOpacity.focusTint)
                  : modern
                  ? scheme.surface
                  : AppColor.cardSurface,
              borderRadius: BorderRadius.circular(_fieldRadius),
            ),
            child: Focus(
              onFocusChange: (focused) {
                if (_isFocused != focused) {
                  setState(() => _isFocused = focused);
                }
              },
              child: TextFormField(
                controller: widget.controller,
                focusNode: widget.focusNode,
                obscureText: _isObscure,
                readOnly: widget.readOnly,
                keyboardType: widget.keyboardType,
                textInputAction: widget.textInputAction,
                inputFormatters: widget.inputFormatters,
                autovalidateMode: widget.autovalidateMode,
                validator: widget.validator,
                onSaved: widget.onSaved,
                onChanged: widget.onChanged,
                cursorColor: focusColor,
                style: modern
                    ? theme.textTheme.bodyLarge?.copyWith(color: textColor)
                    : AppFonts.semiBold16(context).copyWith(color: textColor),
                decoration: InputDecoration(
                  hintText: widget.hint,
                  helperText: widget.helper,
                  helperMaxLines: _helperMaxLines,
                  helperStyle: modern
                      ? theme.textTheme.bodySmall?.copyWith(color: hintColor)
                      : AppFonts.regular12(context).copyWith(color: hintColor),
                  hintStyle: modern
                      ? theme.textTheme.bodyMedium?.copyWith(color: hintColor)
                      : AppFonts.semiBold14(context).copyWith(color: hintColor),
                  prefixIcon: _buildPrefixIcon(context, focusColor, hintColor),
                  prefixIconConstraints: const BoxConstraints(
                    minWidth: AppSpacing.xxxl,
                    minHeight: AppSpacing.xxxl,
                  ),
                  suffixIcon: _buildSuffixIcon(context, hintColor),
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: AppSizes.px18,
                    vertical: widget.padding ?? AppSpacing.lg,
                  ),
                  filled: true,
                  fillColor: AppColor.transparent,
                  isDense: false,
                  border: _buildBorder(),
                  enabledBorder: _buildBorder(color: borderColor),
                  focusedBorder: _buildBorder(
                    color: focusColor,
                    width: AppDimensions.fieldBorderWidthActive,
                  ),
                  errorBorder: _buildBorder(color: context.customerError),
                  focusedErrorBorder: _buildBorder(
                    color: context.customerError,
                    width: AppDimensions.fieldBorderWidthActive,
                  ),
                  errorStyle: AppFonts.semiBold12(context)
                      .copyWith(color: context.customerError),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The leading glyph, or whatever exotic leading widget the screen brought.
  ///
  /// One `IconTheme` covers both, so a screen handing in `Icon(AppIcons.mail)`
  /// cannot accidentally set its own size or its own grey.
  Widget? _buildPrefixIcon(
    BuildContext context,
    Color focusColor,
    Color idleColor,
  ) {
    // Set the color on both the glyph and its theme so custom prefix widgets
    // respond to focus along with the field border.
    final modern =
        Theme.of(context).extension<AppThemeSettings>()?.isModern ?? false;
    final iconColor = _isFocused
        ? focusColor
        : modern
        ? idleColor
        : context.customerOnSurfaceVariant;
    final leading = widget.icon == null
        ? widget.prefixIcon
        : Icon(widget.icon, color: iconColor, size: AppIconSize.field);
    if (leading == null) return null;
    return Padding(
      padding: EdgeInsetsDirectional.only(
        start: AppSizes.px14,
        end: AppSizes.px10,
      ),
      child: IconTheme(
        data: IconThemeData(color: iconColor, size: AppIconSize.field),
        child: leading,
      ),
    );
  }

  Widget? _buildSuffixIcon(BuildContext context, Color idleColor) {
    if (widget.obscureText) {
      return CustomIconButton(
        tooltip: _isObscure ? S.showPassword : S.hidePassword,
        onPressed: () {
          setState(() => _isObscure = !_isObscure);
        },
        icon: Icon(
          _isObscure ? AppIcons.viewOff : AppIcons.view,
          size: AppIconSize.field,
          color: idleColor,
        ),
      );
    }

    return widget.suffixIcon;
  }

  OutlineInputBorder _buildBorder({
    double width = AppDimensions.fieldBorderWidth,
    Color? color,
  }) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(_fieldRadius),
      borderSide: BorderSide(
        width: width,
        color:
            color ??
            context.customerOnSurfaceVariant.withValues(
              alpha: AppOpacity.borderTint,
            ),
      ),
    );
  }
}
