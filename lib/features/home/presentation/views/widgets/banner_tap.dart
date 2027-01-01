import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:new_coffee/features/home/data/model/banner_model.dart';
import 'package:new_coffee/features/home/presentation/manager/home/home_cubit.dart';

import '../banner_details_page.dart';
import '../banner_opener.dart';

class BannerTap extends StatefulWidget {
  const BannerTap({
    super.key,
    required this.banner,
    required this.radius,
    required this.child,
  });
  final BannerModel banner;
  final double radius;
  final Widget child;

  @override
  State<BannerTap> createState() => _BannerTapState();
}

class _BannerTapState extends State<BannerTap> {
  bool opening = false;

  @override
  void initState() {
    super.initState();
    context.read<HomeCubit>().prepareTarget(widget.banner);
  }

  @override
  void didUpdateWidget(BannerTap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.banner != widget.banner) {
      context.read<HomeCubit>().prepareTarget(widget.banner);
    }
  }

  Future<void> open() async {
    if (opening) return;
    final banner = widget.banner;
    setState(() => opening = true);
    try {
      await openBanner(
        context,
        banner,
        fallback: () =>
            Navigator.of(context)
                .pushNamed(BannerDetailsPage.routeName, arguments: banner),
      );
    } finally {
      if (mounted) setState(() => opening = false);
    }
  }

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: open,
    borderRadius: BorderRadius.circular(widget.radius),
    child: Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (opening) const Center(child: CircularProgressIndicator.adaptive()),
      ],
    ),
  );
}
