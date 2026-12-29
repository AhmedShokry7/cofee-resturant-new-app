import 'package:material_ui/material_ui.dart';
import 'package:new_coffee/shared/widgets/no_composing_underline_controller.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/content/data/model/faq_model.dart';
import 'package:new_coffee/features/content/presentation/views/widgets/faq_card.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/shared/widgets/search_text_field.dart';

/// Searchable questions in a scrolling list under the section heading.
class FaqsList extends StatefulWidget {
  const FaqsList({super.key, required this.faqs});

  final List<FaqModel> faqs;

  @override
  State<FaqsList> createState() => _FaqsListState();
}

class _FaqsListState extends State<FaqsList> {
  late final TextEditingController _searchController;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _searchController = NoComposingUnderlineController();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final normalizedQuery = _query.trim().toLowerCase();
    final visibleFaqs = normalizedQuery.isEmpty
        ? widget.faqs
        : widget.faqs
              .where(
                (faq) =>
                    faq.question.toLowerCase().contains(normalizedQuery) ||
                    faq.answer.toLowerCase().contains(normalizedQuery),
              )
              .toList(growable: false);

    return ListView(
      padding: AppLayout.pageBody,
      children: [
        Text(S.faqTitle, style: AppFonts.semiBold16(context)),
        SizedBox(height: AppSpacing.md),
        SearchTextField(
          controller: _searchController,
          textInputAction: TextInputAction.search,
          onChanged: (value) => setState(() => _query = value),
        ),
        SizedBox(height: AppSpacing.md),
        if (visibleFaqs.isEmpty)
          Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
            child: Center(child: Text(S.noResults)),
          )
        else
          for (final faq in visibleFaqs) FaqCard(faq: faq),
      ],
    );
  }
}
