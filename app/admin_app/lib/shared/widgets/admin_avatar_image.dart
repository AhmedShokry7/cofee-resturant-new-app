import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/typography.dart';

/// A person's photo with a neutral placeholder behind it.
///
/// Rendered exactly like the customer app's profile photo: a [CircleAvatar]
/// whose background image fills the circle (the decoration's cover fit), so
/// a wide photo fills the circle instead of letterboxing with empty bands
/// above and below it. The initials/icon fallback stays underneath while
/// the photo loads and whenever it cannot be loaded.
///
/// The dashboard only fetches a picture when the value is a real `http(s)`
/// URL. `identity.profiles.avatar_url` and `identity.staff_members.avatar_url`
/// both hold a PATH inside the PRIVATE `avatars` bucket (migrations
/// `084_customer_profile_avatars.sql` and `209_staff_profile_edit_and_avatar.sql`),
/// and a path is never turned into a request that is certain to fail: the
/// repositories run those paths through `AdminAvatarLinks`, which exchanges
/// them for short-lived signed urls, so a screen either receives a displayable
/// URL or shows the placeholder.
class AdminAvatarImage extends StatefulWidget {
  const AdminAvatarImage({
    super.key,
    this.url,
    this.size = 48,
    this.borderRadius,
    this.fallbackText,
    this.placeholderColor,
    this.fallbackColor,
  });

  /// The stored value: a full URL, a storage path, or nothing.
  final String? url;

  final double size;

  /// Kept for call-site compatibility; avatars are always circles, matching
  /// the customer app's profile photo.
  final BorderRadius? borderRadius;

  /// Shown instead of the generic person icon when there is no photo.
  final String? fallbackText;

  final Color? placeholderColor;
  final Color? fallbackColor;

  @override
  State<AdminAvatarImage> createState() => _AdminAvatarImageState();
}

class _AdminAvatarImageState extends State<AdminAvatarImage> {
  CachedNetworkImageProvider? _provider;
  ImageStream? _stream;
  ImageStreamListener? _listener;
  bool _loaded = false;
  bool _failed = false;

  bool get _isFetchable {
    final value = widget.url?.trim() ?? '';
    return value.startsWith('http://') || value.startsWith('https://');
  }

  /// The placeholder keeps the same proportions the screens used before.
  double get _iconSize => widget.size >= 48 ? 24 : 18;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(AdminAvatarImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _release();
      _loaded = false;
      _failed = false;
      _resolve();
    }
  }

  @override
  void dispose() {
    _release();
    super.dispose();
  }

  void _release() {
    if (_stream != null && _listener != null) {
      _stream!.removeListener(_listener!);
    }
    _stream = null;
    _listener = null;
    _provider = null;
  }

  void _resolve() {
    if (!_isFetchable) return;
    final provider = CachedNetworkImageProvider(
      widget.url!.trim(),
      maxWidth: 256,
      maxHeight: 256,
    );
    _provider = provider;
    final stream = provider.resolve(createLocalImageConfiguration(context));
    final listener = ImageStreamListener(
      (_, _) {
        if (!mounted) return;
        setState(() => _loaded = true);
      },
      onError: (object, stackTrace) {
        if (!mounted) return;
        setState(() => _failed = true);
      },
    );
    _stream = stream;
    _listener = listener;
    stream.addListener(listener);
  }

  @override
  Widget build(BuildContext context) {
    final text = widget.fallbackText?.trim() ?? '';
    final fetchable = _isFetchable && !_failed;
    final fallback = Center(
      child: text.isEmpty
          ? Icon(AppIcons.user, size: _iconSize)
          : Text(
              text,
              maxLines: 1,
              style: TextStyle(
                color: widget.fallbackColor ?? AppColor.primaryColor,
                fontSize: widget.size * 0.34,
                fontWeight: AppFontWeights.semiBold,
                height: AppTextHeights.line1_1,
              ),
            ),
    );
    return CircleAvatar(
      radius: widget.size / 2,
      backgroundColor: widget.placeholderColor ?? AppColor.secondaryColor,
      backgroundImage: fetchable ? _provider : null,
      onBackgroundImageError: fetchable ? (_, _) {} : null,
      child: fetchable && _loaded ? null : fallback,
    );
  }
}

/// خلفية وحبر الصورة الأولية لمعرف بعينه.
///
/// نفس المعرف يعطي نفس اللون دائمًا في كل الشاشات، فاللون يصير علامة صاحب
/// السجل لا رقمًا يتغير بين جدول وآخر.
(Color, Color) adminInitialTint(String id) {
  var hash = 0;
  for (final code in id.codeUnits) {
    hash = (hash * 31 + code) & 0x7fffffff;
  }
  return AppColor.initialTints[hash % AppColor.initialTints.length];
}
