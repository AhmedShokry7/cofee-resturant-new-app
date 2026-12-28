import 'package:admin_app/core/feedback/admin_toastification.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:admin_app/core/error/admin_error_message.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/search/admin_search_controller.dart';
import 'package:admin_app/features/banners/domain/entities/admin_banner.dart';
import 'package:admin_app/features/banners/presentation/manager/admin_banner_cubit.dart';
import 'package:admin_app/features/banners/presentation/manager/admin_banner_state.dart';
import 'package:admin_app/features/banners/presentation/widgets/banner_data_dialog.dart';
import 'package:admin_app/features/banners/presentation/widgets/banner_image_dialog.dart';
import 'package:admin_app/features/banners/presentation/widgets/banner_page_body.dart';
import 'package:admin_app/shared/widgets/admin_feedback.dart';
import 'package:admin_app/shared/widgets/admin_state_view.dart';

/// البانرز يقرؤه الجميع (022 يجعله عامًا)، أما كتابته فتطلب `settings.write`.
class BannerPage extends StatefulWidget {
  const BannerPage({
    super.key,
    required this.searchController,
    this.cubit,
    this.canManage = false,
  });

  static const String routeName = '/banners';

  final AdminSearchController searchController;
  final AdminBannerCubit? cubit;
  final bool canManage;

  @override
  State<BannerPage> createState() => _BannerPageState();
}

class _BannerPageState extends State<BannerPage> {
  late final AdminBannerCubit _cubit;
  late final bool _ownsCubit;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _ownsCubit = widget.cubit == null;
    _cubit = widget.cubit ?? AdminBannerCubit();
    if (_ownsCubit) _cubit.load();
    widget.searchController.bind(_onSearch);
  }

  /// The shell keeps this page alive: when it is shown again it
  /// receives a fresh widget, so it rebinds the search of the shell
  /// here instead of on a remount that would refetch everything.
  @override
  void didUpdateWidget(BannerPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    widget.searchController.bind(_onSearch);
  }

  @override
  void dispose() {
    widget.searchController.bind(null);
    if (_ownsCubit) _cubit.close();
    super.dispose();
  }

  void _onSearch(String query) {
    setState(() => _searchQuery = query.trim());
  }

  Future<void> _togglePublished(AdminBanner banner) async {
    if (!widget.canManage) return;
    try {
      await _cubit.togglePublished(banner);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showAppToast(SnackBar(content: Text(adminErrorMessage(error))));
    }
  }

  /// الحذف تُرفضه القاعدة (صلاحية أو بانر ما زال معلّقًا)، والرفض يجب أن يصل
  /// لمن ضغط: سطر `catchError((_) {})` كان يترك البانر في مكانه بلا كلمة.
  Future<void> _deleteBanner(AdminBanner banner) async {
    if (!widget.canManage) return;
    showUndoableDelete(
      context,
      deletedMessage: S.deleted,
      onCommit: () => _cubit.deleteBanner(banner.id),
      onCommitError: (error) {
        if (!mounted) return;
        ScaffoldMessenger.of(context)
            .showAppToast(SnackBar(content: Text(adminErrorMessage(error))));
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider<AdminBannerCubit>.value(
      value: _cubit,
      child: BlocBuilder<AdminBannerCubit, AdminBannerState>(
        builder: (context, state) {
          if (state.isLoading && !state.hasBanners) {
            return const AdminLoadingView();
          }
          if (state.status == AdminBannerStatus.failure && !state.hasBanners) {
            return AdminFailureView(
              message: state.errorMessage,
              onRetry: _cubit.load,
            );
          }
          return BannerPageBody(
            banners: state.banners,
            search: _searchQuery,
            onAdd: widget.canManage
                ? () => showBannerCreateDialog(context: context, cubit: _cubit)
                : null,
            onEdit: widget.canManage
                ? (banner) => showBannerEditDialog(
                    context: context,
                    cubit: _cubit,
                    banner: banner,
                  )
                : null,
            onDelete: widget.canManage ? _deleteBanner : null,
            onTogglePublished: widget.canManage ? _togglePublished : null,
            onChangeImage: widget.canManage
                ? (banner) => showBannerImageDialog(
                    context: context,
                    cubit: _cubit,
                    banner: banner,
                  )
                : null,
          );
        },
      ),
    );
  }
}
