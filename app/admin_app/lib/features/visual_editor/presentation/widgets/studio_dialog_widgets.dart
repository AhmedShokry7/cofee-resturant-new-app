import 'package:material_ui/material_ui.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_icons.dart';

class StudioDialogHeading extends StatelessWidget {
  const StudioDialogHeading(
    this.icon,
    this.title, {
    super.key,
    this.destructive = false,
  });
  final IconData icon;
  final String title;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = destructive
        ? theme.colorScheme.error
        : theme.colorScheme.primary;
    return Row(
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: color.withValues(alpha: .10),
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: Icon(icon, color: color, size: AppSizes.px20),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(child: Text(title, style: theme.textTheme.titleMedium)),
      ],
    );
  }
}

class StudioSearch extends StatefulWidget {
  const StudioSearch(this.onChanged, {super.key});
  final ValueChanged<String> onChanged;
  @override
  State<StudioSearch> createState() => _StudioSearchState();
}

class _StudioSearchState extends State<StudioSearch> {
  final _controller = TextEditingController();
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _controller,
    onChanged: (text) {
      setState(() {});
      widget.onChanged(text.trim().toLowerCase());
    },
    decoration: InputDecoration(
      hintText: S.search,
      isDense: true,
      prefixIcon: const Icon(AppIcons.search01, size: AppSizes.px18),
      suffixIcon: _controller.text.isEmpty
          ? null
          : IconButton(
              tooltip: MaterialLocalizations.of(context).deleteButtonTooltip,
              onPressed: () {
                setState(_controller.clear);
                widget.onChanged('');
              },
              icon: const Icon(AppIcons.cancel01, size: AppSizes.px16),
            ),
    ),
  );
}
