import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/features/websites/domain/customer_website.dart';
import 'package:admin_app/features/websites/domain/customer_website_repository.dart';
import 'package:admin_app/features/websites/presentation/manager/customer_websites_cubit.dart';
import 'package:admin_app/features/websites/presentation/manager/customer_websites_state.dart';
import 'package:admin_app/shared/widgets/admin_page_frame.dart';
import 'package:admin_app/shared/widgets/admin_page_header.dart';
import 'package:admin_app/shared/widgets/admin_pagination.dart';
import 'package:admin_app/shared/widgets/admin_read_only_hint.dart';
import 'package:admin_app/shared/widgets/admin_state_view.dart';
import 'package:admin_app/shared/widgets/app_icon.dart';

class CustomerWebsitesPage extends StatefulWidget {
  const CustomerWebsitesPage({
    super.key,
    required this.canRead,
    this.repository,
  });

  final bool canRead;
  final CustomerWebsiteRepository? repository;

  @override
  State<CustomerWebsitesPage> createState() => _CustomerWebsitesPageState();
}

class _CustomerWebsitesPageState extends State<CustomerWebsitesPage> {
  late final CustomerWebsitesCubit _cubit;
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _cubit = CustomerWebsitesCubit(repository: widget.repository);
    _searchController = TextEditingController();
    if (widget.canRead) _cubit.load();
  }

  @override
  void dispose() {
    _cubit.close();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => BlocProvider.value(
    value: _cubit,
    child: AdminPageFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdminPageHeader(
            title: S.customerWebsites,
            subtitle: S.customerWebsitesDescription,
          ),
          const SizedBox(height: AppSpacing.md),
          if (!widget.canRead)
            AdminReadOnlyHint(message: S.noAccessMessage)
          else
            Expanded(
              child: BlocBuilder<CustomerWebsitesCubit, CustomerWebsitesState>(
                builder: (context, state) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Material(
                      color: Colors.transparent,
                      child: TextField(
                        controller: _searchController,
                        onChanged: (value) =>
                            _cubit.load(page: 0, search: value),
                        decoration: InputDecoration(
                          hintText: S.searchWebsitesHint,
                          prefixIcon: const AppIcon(AppIcons.search01),
                          suffixIcon: _searchController.text.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: S.clearSearch,
                                  icon: const AppIcon(AppIcons.cancel01),
                                  onPressed: () {
                                    _searchController.clear();
                                    _cubit.load(page: 0, search: '');
                                  },
                                ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Expanded(
                      child: switch (state.status) {
                        CustomerWebsitesStatus.initial ||
                        CustomerWebsitesStatus.loading =>
                          const AdminLoadingView(),
                        CustomerWebsitesStatus.failure => AdminFailureView(
                          message: state.errorMessage ?? S.websitesLoadFailed,
                          onRetry: () => _cubit.load(),
                        ),
                        CustomerWebsitesStatus.ready =>
                          state.records.isEmpty
                              ? Center(child: Text(S.websitesEmpty))
                              : _WebsiteList(records: state.records),
                      },
                    ),
                    if (state.status == CustomerWebsitesStatus.ready)
                      AdminPagination(
                        page: state.page,
                        pages: state.pageCount,
                        count: state.totalCount,
                        pageSize: state.pageSize,
                        labelBuilder: (first, last, count) =>
                            S.websitesRowsLabel(first, last, count),
                        onChanged: (page) => _cubit.load(page: page),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

class _WebsiteList extends StatelessWidget {
  const _WebsiteList({required this.records});

  final List<CustomerWebsite> records;

  @override
  Widget build(BuildContext context) => ListView.separated(
    itemCount: records.length,
    separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
    itemBuilder: (context, index) => _WebsiteCard(website: records[index]),
  );
}

class _WebsiteCard extends StatelessWidget {
  const _WebsiteCard({required this.website});

  final CustomerWebsite website;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final title = website.title.trim().isEmpty
        ? S.websiteUntitled
        : website.title;
    return Card(
      margin: EdgeInsets.zero,
      color: dark ? AppColor.darkSurface : AppColor.surfaceColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: BorderSide(
          color: dark ? AppColor.darkBorder : AppColor.adminCardBorder,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: theme.textTheme.titleMedium),
            if (website.description.trim().isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(website.description),
            ],
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.lg,
              runSpacing: AppSpacing.xs,
              children: [
                _Field(label: S.websiteCustomerId, value: website.userId),
                _Field(label: S.email, value: website.contactEmail),
                _Field(label: S.websitePhone, value: website.contactPhone),
                _Field(label: S.websiteTheme, value: website.theme),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Text(
    '$label: ${value.trim().isEmpty ? S.websiteNotAvailable : value}',
    style: Theme.of(context).textTheme.bodySmall,
  );
}
