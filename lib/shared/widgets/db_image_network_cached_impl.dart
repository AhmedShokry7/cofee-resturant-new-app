import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/theme/design_motion_scope.dart';
import 'package:new_coffee/core/theme/motion_tokens.dart';
import 'package:new_coffee/shared/widgets/db_image_network.dart';
import 'package:new_coffee/shared/widgets/shimmer/shimmer.dart';

/// The default network picture: cached bytes on the device.
///
/// الشكل الافتراضي لصورة الشبكة: تحميل مخزّن مؤقتًا على القرص، مع مؤشر تحميل
/// ومكانه المحايد عند الفشل — نفس سلوك DbImage قبل أن تُقسَم المنصّات.
///
/// This class is imported directly (not through the conditional export) so
/// the web build can still choose it for CORS-friendly hosts.
class DbCachedNetworkImage extends DbNetworkImage {
  const DbCachedNetworkImage({
    super.key,
    required super.url,
    required super.fit,
    required super.alignment,
    super.width,
    super.height,
    super.memCacheWidth,
    super.memCacheHeight,
    super.cacheKey,
    required super.iconSize,
    super.fallbackBuilder,
  });

  @override
  Widget build(BuildContext context) {
    return CachedNetworkImage(
      imageUrl: url,
      fit: fit,
      alignment: alignment,
      width: width,
      height: height,
      cacheKey: cacheKey,
      memCacheWidth:
          memCacheWidth ??
          (width != null && width!.isFinite && width! > 0
              ? width!.toInt()
              : null),
      memCacheHeight:
          memCacheHeight ??
          (height != null && height!.isFinite && height! > 0
              ? height!.toInt()
              : null),
      fadeInDuration: Duration.zero,
      fadeOutDuration: Duration.zero,
      imageBuilder: (context, imageProvider) {
        final alreadyDecoded = PaintingBinding.instance.imageCache.containsKey(
          imageProvider,
        );
        return DbImageReveal(
          image: imageProvider,
          fit: fit,
          alignment: alignment,
          width: width,
          height: height,
          alreadyDecoded: alreadyDecoded,
        );
      },
      // Shimmer fills the exact image bounds so the layout never jumps
      // when the photo arrives. The error/empty states stay static and
      // neutral on purpose: a missing picture is not loading.
      placeholder: (context, url) => Shimmer(
        child: ShimmerBox(width: width, height: height),
      ),
      errorWidget: (context, url, error) =>
          fallbackBuilder?.call(context) ??
          _UnavailableDbImage(iconSize: iconSize),
    );
  }
}

/// Applies the tokenized decode reveal after CachedNetworkImage has delivered
/// its provider. A provider already in Flutter's decoded memory cache paints
/// immediately; a newly decoded image fades in once and keeps its parent box.
class DbImageReveal extends StatelessWidget {
  const DbImageReveal({
    super.key,
    required this.image,
    required this.alreadyDecoded,
    this.fit,
    this.alignment = Alignment.center,
    this.width,
    this.height,
  });

  final ImageProvider image;
  final bool alreadyDecoded;
  final BoxFit? fit;
  final AlignmentGeometry alignment;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final reduced = DesignMotionScope.isReduced(context);
    final duration = reduced || alreadyDecoded
        ? Duration.zero
        : MotionTokens.forPreset(
            MotionTokens.imageReveal,
            DesignMotionScope.presetOf(context),
          );
    return _ImageOpacityReveal(
      key: ValueKey(image),
      duration: duration,
      child: Image(
        image: image,
        fit: fit,
        alignment: alignment,
        width: width,
        height: height,
      ),
    );
  }
}

class _ImageOpacityReveal extends StatefulWidget {
  const _ImageOpacityReveal({
    super.key,
    required this.duration,
    required this.child,
  });

  final Duration duration;
  final Widget child;

  @override
  State<_ImageOpacityReveal> createState() => _ImageOpacityRevealState();
}

class _ImageOpacityRevealState extends State<_ImageOpacityReveal> {
  late double _opacity = widget.duration == Duration.zero ? 1 : 0;

  @override
  void didUpdateWidget(covariant _ImageOpacityReveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.duration == Duration.zero) {
      _opacity = 1;
    } else if (oldWidget.duration == Duration.zero) {
      _opacity = 0;
      _revealAfterLayout();
    }
  }

  @override
  void initState() {
    super.initState();
    if (widget.duration != Duration.zero) _revealAfterLayout();
  }

  void _revealAfterLayout() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _opacity = 1);
    });
  }

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
    opacity: _opacity,
    duration: widget.duration,
    curve: MotionTokens.entranceCurve,
    child: widget.child,
  );
}

class _UnavailableDbImage extends StatelessWidget {
  const _UnavailableDbImage({required this.iconSize});

  final double iconSize;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: AppColor.surfaceColor,
    child: Center(
      child: Icon(
        AppIcons.imageMissing,
        color: AppColor.greyColor,
        size: iconSize,
      ),
    ),
  );
}
