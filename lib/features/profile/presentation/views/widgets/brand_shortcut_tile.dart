import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:new_coffee/core/feedback/app_toastification.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/features/design/data/brand_shortcut.dart';
import 'package:new_coffee/features/design/presentation/manager/design/design_cubit.dart';

import 'profile_menu_tile.dart';

class BrandShortcutTile extends StatefulWidget {
  const BrandShortcutTile({super.key});
  @override
  State<BrandShortcutTile> createState() => _BrandShortcutTileState();
}

class _BrandShortcutTileState extends State<BrandShortcutTile> {
  final supported = BrandShortcut.supported();
  bool busy = false;
  @override
  Widget build(BuildContext context) {
    final state = context.watch<DesignCubit?>()?.state;
    if (state == null || !state.theme.hasBrand) return const SizedBox.shrink();
    return FutureBuilder<bool>(
      future: supported,
      builder: (context, snapshot) {
        if (snapshot.data != true) return const SizedBox.shrink();
        return ProfileMenuTile(
          icon: AppIcons.home,
          label: S.brandShortcut,
          opensPage: false,
          showDivider: false,
          subtitle: state.brandName(AppLocale.instance.isArabic) ?? S.appName,
          onTap: () async {
            if (busy) return;
            busy = true;
            final ok = await BrandShortcut.update(state, pin: true);
            busy = false;
            if (context.mounted) {
              ScaffoldMessenger.of(context).showAppToast(
                SnackBar(
                  content: Text(ok ? S.shortcutRequested : S.shortcutFailed),
                ),
              );
            }
          },
        );
      },
    );
  }
}
