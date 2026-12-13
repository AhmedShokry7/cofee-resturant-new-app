import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/theme/app_icons.dart';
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
        // نصف التدرج الأول: من الدرجة الأغمق في الأعلى إلى الدرجة
        // الوسطى عند أسفل الترويسة، حيث يكمل شريط البحث النصف الثاني
        // بالدرجات نفسها فيبدو تدرجًا واحدًا عبر الكتلة كلها.
        gradient: LinearGradient(
          colors: [AppColor.homeHeaderStart, AppColor.homeHeaderMid],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      // الحشو السفلي `md` هو نفسه حشو ما تحت مربع البحث في شريط
      // البحث: المسافة فوق المربع وتحته واحدة ومن توكن واحد.
      child: Stack(
        children: [
          // Fine botanical accents stay near the edges so the header content
          // remains the visual focus.
          PositionedDirectional(
            top: AppSpacing.md,
            end: AppSpacing.sm,
            child: Transform.rotate(
              angle: -0.35,
              child: const _HeaderBean(size: 72, opacity: 0.13),
            ),
          ),
          PositionedDirectional(
            bottom: AppSpacing.sm,
            start: AppSpacing.md,
            child: Transform.rotate(
              angle: 0.38,
              child: const _HeaderBean(size: 48, opacity: 0.11),
            ),
          ),
          const Positioned(
            bottom: AppSpacing.xs,
            left: 0,
            right: 0,
            child: Center(child: _HeaderCoffeeMark()),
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
                                            : '${getGreeting(now)}، $first');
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
                                          style: AppFonts.regular14(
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
            radius: AppSizes.px24,
            backgroundColor: AppColor.lightGreyColor,
            child: Icon(
              AppIcons.user,
              size: AppSizes.px24,
              color: AppColor.greyColor,
            ),
          )
        : BlocProvider.value(
            value: cubit,
            child: BlocBuilder<ProfileCubit, ProfileState>(
              builder: (context, state) =>
                  ProfileAvatar(state: state, radius: AppSizes.px24),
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
            height: AppSizes.px48,
            width: AppSizes.px48,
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

/// A small, fine-lined leaf sprig.
class _HeaderBean extends StatelessWidget {
  const _HeaderBean({required this.size, required this.opacity});

  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: CustomPaint(
      size: Size(size, size * 0.76),
      painter: _HeaderBeanPainter(
        color: AppColor.whiteColor.withValues(alpha: opacity),
      ),
    ),
  );
}

class _HeaderBeanPainter extends CustomPainter {
  const _HeaderBeanPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final outline = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final branch = Path()
      ..moveTo(size.width * 0.08, size.height * 0.90)
      ..cubicTo(
        size.width * 0.36,
        size.height * 0.68,
        size.width * 0.63,
        size.height * 0.38,
        size.width * 0.94,
        size.height * 0.08,
      );
    final leafPaths = <Path>[
      Path()
        ..moveTo(size.width * 0.30, size.height * 0.72)
        ..cubicTo(
          size.width * 0.09,
          size.height * 0.68,
          size.width * 0.08,
          size.height * 0.55,
          size.width * 0.38,
          size.height * 0.58,
        )
        ..cubicTo(
          size.width * 0.37,
          size.height * 0.65,
          size.width * 0.34,
          size.height * 0.69,
          size.width * 0.30,
          size.height * 0.72,
        )
        ..close(),
      Path()
        ..moveTo(size.width * 0.56, size.height * 0.47)
        ..cubicTo(
          size.width * 0.53,
          size.height * 0.27,
          size.width * 0.67,
          size.height * 0.18,
          size.width * 0.82,
          size.height * 0.23,
        )
        ..cubicTo(
          size.width * 0.77,
          size.height * 0.36,
          size.width * 0.68,
          size.height * 0.44,
          size.width * 0.56,
          size.height * 0.47,
        )
        ..close(),
      Path()
        ..moveTo(size.width * 0.72, size.height * 0.30)
        ..cubicTo(
          size.width * 0.72,
          size.height * 0.12,
          size.width * 0.85,
          size.height * 0.04,
          size.width * 0.98,
          size.height * 0.07,
        )
        ..cubicTo(
          size.width * 0.93,
          size.height * 0.19,
          size.width * 0.84,
          size.height * 0.27,
          size.width * 0.72,
          size.height * 0.30,
        )
        ..close(),
    ];
    canvas.drawPath(branch, outline);
    for (final leaf in leafPaths) {
      canvas.drawPath(leaf, outline);
    }
  }

  @override
  bool shouldRepaint(covariant _HeaderBeanPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Tiny center mark: three coffee beans kept deliberately understated.
class _HeaderCoffeeMark extends StatelessWidget {
  const _HeaderCoffeeMark();

  @override
  Widget build(BuildContext context) => SizedBox(
    width: AppSpacing.paymentSectionGap,
    height: AppSpacing.iconLabelGap,
    child: CustomPaint(
      painter: _CoffeeMarkPainter(
        color: AppColor.whiteColor.withValues(alpha: 0.10),
      ),
    ),
  );
}

class _CoffeeMarkPainter extends CustomPainter {
  const _CoffeeMarkPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var i = 0; i < 3; i++) {
      final rect = Rect.fromCenter(
        center: Offset(size.width * (0.22 + i * 0.28), size.height / 2),
        width: 5,
        height: 8,
      );
      canvas.drawOval(rect, paint);
      canvas.drawLine(
        Offset(rect.center.dx - 1, rect.top + 1.5),
        Offset(rect.center.dx + 1, rect.bottom - 1.5),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CoffeeMarkPainter oldDelegate) =>
      oldDelegate.color != color;
}
