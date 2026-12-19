import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/services/admin_place_search_service.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/shared/widgets/admin_surface.dart';
import 'package:material_ui/material_ui.dart';

/// Search runs only when the user submits the query or presses the search
/// button; typing never starts network requests.
class AdminMapPlaceSearch extends StatefulWidget {
  const AdminMapPlaceSearch({
    super.key,
    required this.onPlaceSelected,
    this.helpText,
  });

  final ValueChanged<AdminPlaceSuggestion> onPlaceSelected;
  final String? helpText;

  @override
  State<AdminMapPlaceSearch> createState() => _AdminMapPlaceSearchState();
}

class _AdminMapPlaceSearchState extends State<AdminMapPlaceSearch> {
  final _query = TextEditingController();
  List<AdminPlaceSuggestion> _results = const [];
  String? _message;
  bool _messageIsError = false;
  bool _searching = false;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    if (_searching) return;
    final query = _query.text.trim();
    if (query.isEmpty) {
      setState(() {
        _results = const [];
        _message = S.mapPlaceSearchEmptyQuery;
        _messageIsError = false;
      });
      return;
    }

    setState(() {
      _searching = true;
      _results = const [];
      _message = null;
    });
    try {
      final results = await AdminPlaceSearchService.instance.search(query);
      if (!mounted) return;
      if (_query.text.trim() != query) return;
      setState(() {
        _results = results;
        _message = results.isEmpty ? S.mapPlaceSearchNoResults : null;
        _messageIsError = false;
      });
    } catch (_) {
      if (!mounted || _query.text.trim() != query) return;
      setState(() {
        _message = S.mapPlaceSearchFailed;
        _messageIsError = true;
      });
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  void _select(AdminPlaceSuggestion place) {
    setState(() {
      _query.text = place.label;
      _results = const [];
      _message = null;
    });
    widget.onPlaceSelected(place);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextField(
                controller: _query,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  labelText: S.mapPlaceSearchTitle,
                  hintText: S.mapPlaceSearchHint,
                  prefixIcon: const Icon(Icons.search),
                  isDense: true,
                ),
                onChanged: (_) {
                  if (_message != null || _results.isNotEmpty) {
                    setState(() {
                      _message = null;
                      _results = const [];
                    });
                  }
                },
                onSubmitted: (_) => _search(),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            SizedBox(
              height: AppDimensions.dialogButtonHeight,
              child: FilledButton.icon(
                onPressed: _searching ? null : _search,
                icon: _searching
                    ? const SizedBox(
                        width: AppSizes.px16,
                        height: AppSizes.px16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColor.whiteColor,
                        ),
                      )
                    : const Icon(Icons.search),
                label: Text(S.mapPlaceSearchAction),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          widget.helpText ?? S.mapPlaceSearchHelp,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        if (_message != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            _message!,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: _messageIsError
                  ? theme.colorScheme.error
                  : adminMutedColor(theme),
            ),
          ),
        ],
        if (_results.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          Container(
            constraints: const BoxConstraints(
              maxHeight: AppDimensions.dialogBodyHeightPicker,
            ),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              border: Border.all(color: adminRowBorderColor(theme)),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: ListView.separated(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              itemCount: _results.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final place = _results[index];
                return ListTile(
                  dense: true,
                  leading: const Icon(
                    Icons.place_outlined,
                    color: AppColor.adminAccent,
                  ),
                  title: Text(
                    place.label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () => _select(place),
                );
              },
            ),
          ),
        ],
      ],
    );
  }
}
