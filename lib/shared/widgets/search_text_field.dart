import 'package:new_coffee/core/theme/semantic_colors.dart';
import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/shared/widgets/search_pill.dart';

/// Search input styled with [SearchPill], so the search page and the Home bar
/// cannot drift apart.
class SearchTextField extends StatelessWidget {
  const SearchTextField({
    super.key,
    required this.onChanged,
    this.controller,
    this.hint,
    this.textInputAction = TextInputAction.search,
  });

  final ValueChanged<String> onChanged;
  final TextEditingController? controller;
  final String? hint;
  final TextInputAction textInputAction;

  @override
  Widget build(BuildContext context) {
    // Keep the entered text and placeholder on the border color role so the
    // visual editor controls every input field from the same swatch.
    final textStyle = AppFonts.regular16(context)
        .copyWith(color: context.customerOnSurface);
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(SearchPill.radius()),
      borderSide: BorderSide.none,
    );
    return TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: textInputAction,
      style: textStyle,
      cursorColor: context.customerPrimary,
      decoration: InputDecoration(
        hintText: hint ?? S.searchHint,
        hintStyle: AppFonts.regular14(context)
            .copyWith(color: context.customerOnSurfaceVariant),
        prefixIcon: SearchPill.icon(context),
        filled: true,
        fillColor: SearchPill.fill(context),
        contentPadding: SearchPill.padding(),
        border: border,
        enabledBorder: border,
        focusedBorder: border,
      ),
    );
  }
}
