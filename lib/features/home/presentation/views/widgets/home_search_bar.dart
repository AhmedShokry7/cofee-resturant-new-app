import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/features/search/presentation/manager/search/search_cubit.dart';
import 'package:new_coffee/features/search/presentation/views/search_page.dart';
import 'package:new_coffee/shared/widgets/search_pill.dart';

/// A Home search affordance that shares its geometry with the real search field.
class HomeSearchBar extends StatelessWidget {
  const HomeSearchBar({super.key, this.hintText});

  final String? hintText;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final label = hintText ?? S.homeSearchHint;

    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: scheme.surfaceContainerHighest,
        shape: SearchPill.shape(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            context.read<SearchCubit>().search('');
            Navigator.of(context).pushNamed(SearchPage.routeName);
          },
          customBorder: SearchPill.shape(),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppDimensions.tapTargetMin,
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.sm,
              ),
              child: Row(
                children: [
                  Icon(
                    AppIcons.search,
                    size: AppIconSize.field,
                    color: scheme.onSurfaceVariant,
                  ),
                  SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppFonts.regular14(context).copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
