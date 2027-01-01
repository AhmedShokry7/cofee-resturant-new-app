import 'package:new_coffee/features/design/presentation/design_screen_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/auth/presentation/manager/current_user/current_user_cubit.dart';
import 'package:new_coffee/features/home/data/greeting.dart';
import 'package:new_coffee/features/design/data/model/published_design.dart';
import 'package:new_coffee/features/design/presentation/manager/design/design_cubit.dart';
import 'package:new_coffee/features/loyalty/presentation/manager/loyalty/loyalty_cubit.dart';
import 'package:new_coffee/features/loyalty/presentation/views/loyalty_page.dart';
import 'package:new_coffee/features/main/presentation/manager/main/main_cubit.dart';
import 'package:new_coffee/features/profile/presentation/manager/profile/profile_cubit.dart';
import 'package:new_coffee/features/profile/presentation/views/widgets/profile_avatar.dart';
import 'package:new_coffee/features/notifications/presentation/manager/notifications/notifications_cubit.dart';
import 'package:new_coffee/features/notifications/presentation/views/notifications_page.dart';
import 'package:new_coffee/shared/utils/optional_provider.dart';
import 'package:new_coffee/core/theme/tokens.dart';

/// الجزء العلوي الأخضر من الرئيسية: كتلة ممتدة بعرض الشاشة من شريط الحالة
/// حتى شريط البحث الذي يليها في الصفحة فيكملها كتلةً واحدة بلا فجوة.
///
/// صف التحية في أعلاها: صورة المستخدم في البداية، ونصا التحية
/// والسؤال، ثم زرا الولاء والإشعارات الدائريان في النهاية، ولكل منهما
/// شارة عدد فوقه. اللون واحد من [AppColor] في كلتا الكتلتين، والبحث
/// كتلة بلون طرف التدرج نفسه فلا يظهر خط بينهما.
class HomeHeader extends StatelessWidget {
  const HomeHeader({
    super.key,
    this.greeting,
    this.question,
    this.showGreeting = true,
    this.showLoyaltyPill = true,
    this.showNotification = true,
  });

  /// نص تحية بديل من مستند التصميم؛ الغائب يعني التحية المحسوبة.
  final String? greeting;

  /// سؤال بديل من مستند التصميم؛ الغائب يعني نص التطبيق.
  final String? question;

  /// سؤال الترويسة من المستند المنشور في حالة التصميم (المبذورة
  /// بالكاش في شاشة التحميل): حتى يظهر النص نفسه في التحميل
  /// والاكتمال ولا يتبدل عند وصول البيانات. الغائب يعني افتراضي
  /// التطبيق الموافق لنص المستند الافتراضي أصلًا.
  String? _publishedQuestion(BuildContext context) {
    final sections = context.maybeRead<DesignCubit>()?.state.homeSections;
    if (sections == null) return null;
    for (final section in sections) {
      if (section.type != DesignWidgetTypes.header) continue;
      final text = section.localizedText('question')?.trim();
      if (text != null && text.isNotEmpty) return text;
    }
    return null;
  }

  final bool showGreeting;
  final bool showLoyaltyPill;
  final bool showNotification;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    // الصفحة بلا حشو علوي (انظر HomePageBody): الكتلة الخضراء تبدأ من خلف
    // شريط الحالة، فتُحسب حافته هنا حشوًا داخلها لا فوقها.
    final topInset = MediaQuery.paddingOf(context).top;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: DesignScreenTheme.header(
            context,
            AppColor.homeHeaderStart,
            AppColor.homeHeaderMid,
          ),
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      // الحشو السفلي `md` هو نفسه حشو ما تحت مربع البحث في شريط
      // البحث: المسافة فوق المربع وتحته واحدة ومن توكن واحد.
      child: Stack(
        children: [
          const Positioned.fill(
            child: IgnorePointer(
              child: ExcludeSemantics(child: _HeaderFlowPattern()),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.lg,
              topInset + AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.md,
            ),
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const _HeaderAvatar(),
                    SizedBox(width: AppSpacing.sm),
                    Expanded(
                      // ارتفاع ثابت من التوكن والنص يصغر داخله عند الحاجة:
                      // بلا هذا كان ارتفاع الكتلة يتبع مقاييس الخط المتغيرة
                      // بين أول إطار واكتمال التحميل فتنكمش الكتلة الخضراء
                      // وكل ما تحتها بعد البدء مباشرة.
                      child: SizedBox(
                        height: AppDimensions.homeGreetingBlockHeight,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (showGreeting)
                                BlocBuilder<CurrentUserCubit, CurrentUserState>(
                                  builder: (context, state) {
                                    final first = firstNameOf(state.name);
                                    final greetingText =
                                        greeting ??
                                        (first == null
                                            ? getGreeting(now)
                                            : '${getGreeting(now)}${AppLocale.instance.isArabic ? '،' : ','} $first');
                                    // شمس النهار أو قمر المساء جنب التحية
                                    // بحسب التوقيت كما كان الهيدر الأصلي.
                                    // بلا أي مرونة هنا: الصف داخل حاوية
                                    // قياس مرن (FittedBox) بعرض غير محدود،
                                    // وأي Flexible فيه يفجّر تخطيطًا على
                                    // الجهاز الحقيقي. النص يأخذ عرضه الطبيعي
                                    // والحاوية تصغّره كله عند الحاجة.
                                    return Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          greetingText,
                                          maxLines: 1,
                                          softWrap: false,
                                          // اللون الثانوي الذهبي: يميّز سطر
                                          // التحية عن السؤال الأبيض تحته.
                                          style: AppFonts.medium16(
                                            context,
                                          ).copyWith(color: AppColor.brandGold),
                                        ),
                                        SizedBox(width: AppSpacing.xs),
                                        Image.asset(
                                          greetingIconAsset(now),
                                          width: AppSizes.px28,
                                          height: AppSizes.px28,
                                        ),
                                      ],
                                    );
                                  },
                                ),
                              if (showGreeting)
                                SizedBox(height: AppSpacing.xxs),
                              Text(
                                question ??
                                    _publishedQuestion(context) ??
                                    S.homeQuestion,
                                maxLines: 1,
                                softWrap: false,
                                style: AppFonts.bold20(context)
                                    .copyWith(color: AppColor.whiteColor),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (showLoyaltyPill) ...[
                      SizedBox(width: AppSpacing.sm),
                      // زر دائري كزر الجرس المجاور تمامًا، ورصيد النقاط
                      // شارة عدد فوقه كشارة غير المقروء فوق الجرس.
                      Semantics(
                        button: true,
                        label: S.loyaltyPoints,
                        child: Material(
                          color: AppColor.onPrimarySurface,
                          shape: CircleBorder(
                            side: BorderSide(
                              color: AppColor.onPrimaryRing,
                              width: AppSizes.px1,
                            ),
                          ),
                          child: InkWell(
                            onTap: () =>
                                Navigator.of(context)
                                    .pushNamed(LoyaltyPage.routeName),
                            customBorder: const CircleBorder(),
                            child: const SizedBox(
                              height: AppSizes.px44,
                              width: AppSizes.px44,
                              child: _LoyaltyGift(),
                            ),
                          ),
                        ),
                      ),
                    ],
                    if (showNotification) ...[
                      SizedBox(width: AppSpacing.sm),
                      Semantics(
                        button: true,
                        label: S.notifications,
                        child: Material(
                          color: AppColor.onPrimarySurface,
                          shape: CircleBorder(
                            side: BorderSide(
                              color: AppColor.onPrimaryRing,
                              width: AppSizes.px1,
                            ),
                          ),
                          child: InkWell(
                            onTap: () =>
                                Navigator.of(context)
                                    .pushNamed(NotificationsPage.routeName),
                            customBorder: const CircleBorder(),
                            child: const SizedBox(
                              height: AppSizes.px44,
                              width: AppSizes.px44,
                              child: _NotificationBell(),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// صورة المستخدم في بداية صف التحية: صورة الحساب نفسه من
/// [ProfileCubit] الموفّر عالميًا — يقرؤها عند البدء وعند تسجيل الدخول
/// وبعد الرفع — وإن لم توجد صورة فالمكان لرمز شخص بديل، وهو السلوك
/// نفسه الذي في [ProfileAvatar] بصفحة الحساب حتى لا تختلف الصورة
/// بين الموضعين. ولمسة الدائرة تفتح تبويب الحساب حيث تُدار الصورة.
class _HeaderAvatar extends StatelessWidget {
  const _HeaderAvatar();

  @override
  Widget build(BuildContext context) {
    // بلا ProfileCubit فوق الرأس (معاينات واختبارات معزولة) يبقى رمز
    // الشخص وحده، ولا تُلقى استثناءات غياب موفّر على الشاشة.
    final cubit = context.maybeRead<ProfileCubit>();
    final Widget avatar = cubit == null
        ? CircleAvatar(
            radius: AppSizes.px30,
            backgroundColor: AppColor.lightGreyColor,
            child: Icon(
              AppIcons.user,
              size: AppSizes.px30,
              color: AppColor.greyColor,
            ),
          )
        : BlocProvider.value(
            value: cubit,
            child: BlocBuilder<ProfileCubit, ProfileState>(
              builder: (context, state) =>
                  ProfileAvatar(state: state, radius: AppSizes.px30),
            ),
          );
    return Semantics(
      button: true,
      label: S.navSettings,
      child: Material(
        color: AppColor.transparent,
        shape: CircleBorder(
          side: BorderSide(
            color: AppColor.onPrimaryRing,
            width: AppSizes.px1_5,
          ),
        ),
        child: InkWell(
          onTap: () =>
              context.maybeRead<MainCubit>()?.changeTab(MainTab.settings.index),
          customBorder: const CircleBorder(),
          child: SizedBox(
            height: AppSizes.px56,
            width: AppSizes.px56,
            child: avatar,
          ),
        ),
      ),
    );
  }
}

/// أيقونة الهدية داخل الزر الدائري، ورصيد النقاط شارة عدد فوقها
/// كشارة غير المقروء فوق الجرس المجاور. بلا [LoyaltyCubit] (معاينات
/// واختبارات معزولة) تبقى الهدية وحدها بلا شارة.
class _LoyaltyGift extends StatelessWidget {
  const _LoyaltyGift();

  @override
  Widget build(BuildContext context) {
    // لون الأيقونة أبيض كلون جرس الإشعارات المجاور تمامًا: الزرّان
    // توأمان في الشكل والمقاس والألوان، والفرق في الأيقونة والشارة.
    final gift = Icon(
      AppIcons.gift,
      size: AppSizes.px22,
      color: AppColor.whiteColor,
    );
    final cubit = context.maybeRead<LoyaltyCubit>();
    if (cubit == null) return gift;
    // الرقم كاملًا كما هو: شارة النقاط معلومة يطلبها الزبون بنفسه
    // فوق الزر، فلا تُقصّ عند حد بعيد كما تُقصّ شارة غير المقروء.
    final balance = context.select<LoyaltyCubit, int>(
      (cubit) => cubit.state.balance,
    );
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        gift,
        Positioned(
          top: -AppSpacing.xs,
          right: -AppSizes.px6,
          child: _CountBadge(label: '$balance'),
        ),
      ],
    );
  }
}

/// شارة العدد الحمراء فوق زر دائري في الهيدر: واحدة للجرس وواحدة
/// للولاء حتى لا تختلف الشارتان أبدًا في الشكل أو الموضع.
class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    constraints: BoxConstraints(
      minWidth: AppSizes.px18,
      minHeight: AppSizes.px18,
    ),
    padding: EdgeInsets.symmetric(horizontal: AppSpacing.xs),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: AppColor.unreadBadgeColor,
      borderRadius: BorderRadius.circular(AppRadius.pill),
      border: Border.all(color: AppColor.whiteColor, width: AppSizes.px1_5),
    ),
    child: Text(
      label,
      style: AppFonts.medium12(context)
          .copyWith(color: AppColor.whiteColor, height: AppTextHeights.inset),
    ),
  );
}

/// Bell with an unread counter stacked over it (layout untouched).
/// Falls back to a plain bell when no [NotificationsCubit] is provided
/// (previews, isolated widget tests).
class _NotificationBell extends StatelessWidget {
  const _NotificationBell();

  @override
  Widget build(BuildContext context) {
    final bell = Icon(
      AppIcons.notification,
      size: AppSizes.px22,
      color: AppColor.whiteColor,
    );
    if (context.maybeRead<NotificationsCubit>() == null) return bell;
    final count = context.select<NotificationsCubit, int>(
      (cubit) => cubit.unreadCount,
    );
    if (count == 0) return bell;
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        bell,
        Positioned(
          top: -AppSpacing.xs,
          right: -AppSizes.px6,
          child: _CountBadge(label: count > 99 ? '99+' : '$count'),
        ),
      ],
    );
  }
}

/// Static, low-contrast curves inspired by coffee steam and soft organic
/// movement. Kept to the header's outer edges, away from content and controls.
class _HeaderFlowPattern extends StatelessWidget {
  const _HeaderFlowPattern();

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _HeaderFlowPainter(
      light: AppColor.whiteColor.withValues(alpha: 0.07),
      warm: AppColor.brandGold.withValues(alpha: 0.065),
    ),
  );
}

class _HeaderFlowPainter extends CustomPainter {
  const _HeaderFlowPainter({required this.light, required this.warm});

  final Color light;
  final Color warm;

  @override
  void paint(Canvas canvas, Size size) {
    // A soft, wide ribbon gives the lower edge a recognizable organic shape
    // while leaving the greeting and action row in a quiet field of green.
    final ribbon = Path()
      ..moveTo(0, size.height * 0.72)
      ..cubicTo(
        size.width * 0.18,
        size.height * 0.62,
        size.width * 0.31,
        size.height * 0.91,
        size.width * 0.52,
        size.height * 0.88,
      )
      ..cubicTo(
        size.width * 0.72,
        size.height * 0.85,
        size.width * 0.83,
        size.height * 0.63,
        size.width,
        size.height * 0.70,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(ribbon, Paint()..color = light.withValues(alpha: 0.045));

    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = AppSizes.px2;

    // Three layered sweeps rise and fall along the lower edge like slow coffee
    // steam. Their bounds stay below the greeting and interactive controls.
    stroke.color = warm;
    final firstSweep = Path()
      ..moveTo(0, size.height * 0.76)
      ..cubicTo(
        size.width * 0.20,
        size.height * 0.62,
        size.width * 0.32,
        size.height * 0.96,
        size.width * 0.54,
        size.height * 0.91,
      );
    canvas.drawPath(firstSweep, stroke);

    stroke.color = light;
    final secondSweep = Path()
      ..moveTo(size.width * 0.10, size.height * 0.89)
      ..cubicTo(
        size.width * 0.28,
        size.height * 0.73,
        size.width * 0.39,
        size.height,
        size.width * 0.61,
        size.height * 0.94,
      );
    canvas.drawPath(secondSweep, stroke);

    stroke.color = warm;
    final thirdSweep = Path()
      ..moveTo(size.width * 0.50, size.height * 0.96)
      ..cubicTo(
        size.width * 0.71,
        size.height * 0.98,
        size.width * 0.82,
        size.height * 0.67,
        size.width,
        size.height * 0.73,
      );
    canvas.drawPath(thirdSweep, stroke);

    // Small ring-and-dot constellations finish the side edges. They sit in the
    // lower decorative band and stay clear of the text and action row.
    final rings = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = AppSizes.px1_5;
    rings.color = light;
    canvas.drawCircle(
      Offset(size.width * 0.055, size.height * 0.72),
      AppSizes.px4,
      rings,
    );
    canvas.drawCircle(
      Offset(size.width * 0.13, size.height * 0.89),
      AppSizes.px3,
      rings,
    );
    canvas.drawCircle(
      Offset(size.width * 0.945, size.height * 0.74),
      AppSizes.px4,
      rings,
    );
    canvas.drawCircle(
      Offset(size.width * 0.87, size.height * 0.88),
      AppSizes.px3,
      rings,
    );

    // Subtle bean silhouettes strengthen the premium coffee detail without
    // entering the greeting or action-button bands.
    rings.color = warm;
    for (var index = 0; index < 5; index++) {
      final x = size.width * (0.28 + index * 0.105);
      final y = size.height * (0.79 + (index.isEven ? 0.025 : 0.07));
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(x, y),
          width: AppSizes.px6,
          height: AppSizes.px11,
        ),
        rings,
      );
      canvas.drawLine(
        Offset(x - AppSizes.px1_5, y + AppSizes.px3),
        Offset(x + AppSizes.px1_5, y - AppSizes.px3),
        rings,
      );
    }

    final dots = Paint()..color = warm;
    canvas.drawCircle(
      Offset(size.width * 0.105, size.height * 0.79),
      AppSizes.px1_5,
      dots,
    );
    canvas.drawCircle(
      Offset(size.width * 0.19, size.height * 0.72),
      AppSizes.px2,
      dots,
    );
    canvas.drawCircle(
      Offset(size.width * 0.895, size.height * 0.80),
      AppSizes.px1_5,
      dots,
    );
    canvas.drawCircle(
      Offset(size.width * 0.81, size.height * 0.73),
      AppSizes.px2,
      dots,
    );
  }

  @override
  bool shouldRepaint(covariant _HeaderFlowPainter oldDelegate) =>
      oldDelegate.light != light || oldDelegate.warm != warm;
}
