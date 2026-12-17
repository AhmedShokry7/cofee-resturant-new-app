import 'package:material_ui/material_ui.dart';
import 'package:new_coffee/core/theme/semantic_colors.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/shared/widgets/search_pill.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/search/presentation/manager/search/search_cubit.dart';
import 'package:new_coffee/features/search/presentation/views/search_page.dart';
import 'package:new_coffee/features/search/presentation/views/widgets/search_filter_sheet.dart';
import 'package:new_coffee/core/theme/tokens.dart';

class HomeSearchBar extends StatelessWidget {
  const HomeSearchBar({super.key, this.hintText});

  /// نص تلميحي بديل من مستند التصميم؛ الغائب يعني نص التطبيق.
  final String? hintText;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      shape: SearchPill.shape(),
      clipBehavior: Clip.antiAlias,
      child: Row(
        textDirection: TextDirection.ltr,
        children: [
          Expanded(
            child: Semantics(
              button: true,
              label: S.searchHint,
              child: InkWell(
                splashColor: AppColor.transparent,
                onTap: () => _openSearch(context),
                child: Padding(
                  padding: EdgeInsetsDirectional.only(
                    start: AppSpacing.md,
                    end: AppSpacing.xs,
                  ),
                  child: SizedBox(
                    height: AppSizes.px48,
                    child: Row(
                      children: [
                        SearchPill.icon(context),
                        SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            hintText ?? S.searchHint,
                            textAlign: TextAlign.center,
                            style: AppFonts.regular14(
                              context,
                            ).copyWith(color: context.customerOnSurfaceVariant),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          BlocBuilder<SearchCubit, SearchState>(
            builder: (context, state) => Semantics(
              button: true,
              label: S.filters,
              child: Tooltip(
                message: S.filters,
                child: InkWell(
                  onTap: () => showSearchFilterSheet(context),
                  customBorder: const CircleBorder(),
                  child: SizedBox(
                    width: AppSizes.px48,
                    height: AppSizes.px48,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Icon(
                          AppIcons.filter,
                          size: AppSizes.px20,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        if (state.hasActiveFilters)
                          PositionedDirectional(
                            top: AppSpacing.xs,
                            end: AppSpacing.xs,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primary,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: theme.colorScheme.surface,
                                  width: AppSizes.px1_5,
                                ),
                              ),
                              child: SizedBox.square(dimension: AppSizes.px8),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _openSearch(BuildContext context) {
    context.read<SearchCubit>().search('');
    Navigator.of(context).pushNamed(SearchPage.routeName);
  }
}
