import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/constants/app_images.dart';
import 'package:admin_app/core/theme/app_color.dart';

/// Compact image-only entry point for the admin assistant.
class AssistantLauncherButton extends StatefulWidget {
  const AssistantLauncherButton({
    super.key,
    required this.tooltip,
    required this.hints,
    required this.onPressed,
  });

  final String tooltip;
  final List<String> hints;
  final VoidCallback onPressed;

  @override
  State<AssistantLauncherButton> createState() =>
      _AssistantLauncherButtonState();
}

class _AssistantLauncherButtonState extends State<AssistantLauncherButton> {
  static const _hintInterval = Duration(minutes: 2);

  Timer? _hintTimer;
  int _hintIndex = 0;

  @override
  void initState() {
    super.initState();
    _startHintRotation();
  }

  @override
  void didUpdateWidget(AssistantLauncherButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.hints != widget.hints) {
      _hintIndex = 0;
      _startHintRotation();
    }
  }

  @override
  void dispose() {
    _hintTimer?.cancel();
    super.dispose();
  }

  void _startHintRotation() {
    _hintTimer?.cancel();
    if (widget.hints.length < 2) return;
    _hintTimer = Timer.periodic(_hintInterval, (_) {
      if (!mounted) return;
      setState(() => _hintIndex = (_hintIndex + 1) % widget.hints.length);
    });
  }

  @override
  Widget build(BuildContext context) {
    final hint = widget.hints.isEmpty
        ? null
        : widget.hints[_hintIndex % widget.hints.length];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (hint != null) ...[
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppSizes.px260),
            child: Semantics(
              button: true,
              label: hint,
              child: Material(
                color: Theme.of(context).colorScheme.surface,
                elevation: 3,
                borderRadius: BorderRadius.circular(AppRadius.md),
                child: InkWell(
                  onTap: widget.onPressed,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm,
                    ),
                    child: AnimatedSwitcher(
                      duration: AppMotion.normal,
                      child: Text(
                        hint,
                        key: ValueKey(hint),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.end,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        Tooltip(
          message: widget.tooltip,
          child: Semantics(
            button: true,
            label: widget.tooltip,
            child: Material(
              color: AppColor.primaryColor,
              shape: const CircleBorder(),
              elevation: 5,
              child: InkWell(
                onTap: widget.onPressed,
                customBorder: const CircleBorder(),
                child: SizedBox.square(
                  dimension: 56,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.xs),
                    child: Image.asset(
                      AppImages.aiBot,
                      key: const ValueKey('assistant_launcher_image'),
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
