import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

// This file deliberately contains raw art-direction values: it is an isolated
// visual study, not a production route or a new theme/token source.
// ignore_for_file: avoid_raw_color, avoid_inline_text_style, avoid_raw_radius

import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/motion_tokens.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/payment/data/model/card_brand.dart';
import 'package:new_coffee/features/payment/presentation/views/widgets/card_preview.dart';

/// Design studies rendered with production Flutter widgets, isolated from the
/// payment route until a visual direction is approved.
enum CardDesignConcept { signatureCoffee, premiumGlass, midnightMetal }

extension CardDesignConceptStyle on CardDesignConcept {
  String get title => switch (this) {
    CardDesignConcept.signatureCoffee => 'Signature Coffee',
    CardDesignConcept.premiumGlass => 'Premium Glass',
    CardDesignConcept.midnightMetal => 'Midnight Metal',
  };

  String get description => switch (this) {
    CardDesignConcept.signatureCoffee =>
      'Deep coffee tones with quiet champagne detailing.',
    CardDesignConcept.premiumGlass =>
      'Translucent evergreen layers with a soft reflected edge.',
    CardDesignConcept.midnightMetal =>
      'Graphite metal with restrained warm highlights.',
  };

  List<Color> get colors => switch (this) {
    CardDesignConcept.signatureCoffee => [
      const Color(0xff172C27),
      const Color(0xff314840),
      const Color(0xff75604A),
    ],
    CardDesignConcept.premiumGlass => [
      const Color(0xff12382F),
      const Color(0xff1F6652),
      const Color(0xff739185),
    ],
    CardDesignConcept.midnightMetal => [
      const Color(0xff171A19),
      const Color(0xff343A37),
      const Color(0xff59534A),
    ],
  };

  Color get metallic => switch (this) {
    CardDesignConcept.signatureCoffee => const Color(0xffD8BA80),
    CardDesignConcept.premiumGlass => const Color(0xffDBD1AF),
    CardDesignConcept.midnightMetal => const Color(0xffC1A982),
  };
}

/// A visual-review screen only. It uses synthetic, already-masked preview
/// data and does not connect to a payment controller or provider.
class CardDesignConceptPage extends StatelessWidget {
  const CardDesignConceptPage({
    super.key,
    required this.concept,
    required this.cardData,
  });

  final CardDesignConcept concept;
  final CardPreviewData cardData;

  @override
  Widget build(BuildContext context) {
    final colors = concept.colors;
    return Scaffold(
      backgroundColor: const Color(0xffF2EFE8),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: AppColor.primaryColor,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.coffee_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'GHEM & SOHOB',
                    style: TextStyle(
                      fontFamily: AppFontFamily.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.6,
                      color: const Color(0xff293731),
                    ),
                  ),
                  const Spacer(),
                  const Icon(Icons.lock_outline_rounded, size: 16),
                  const SizedBox(width: 5),
                  Text(
                    'SECURE PAYMENT',
                    style: TextStyle(
                      fontFamily: AppFontFamily.primary,
                      fontSize: 9,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.8,
                      color: const Color(0xff66716B),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                concept.title,
                style: TextStyle(
                  fontFamily: AppFontFamily.primary,
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xff1D2A24),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                concept.description,
                style: TextStyle(
                  fontFamily: AppFontFamily.primary,
                  fontSize: 13,
                  height: 1.35,
                  color: const Color(0xff68726C),
                ),
              ),
              const SizedBox(height: 18),
              _ConceptFaceLabel(
                label: 'FRONT FACE',
                color: colors.first,
                trailing: 'Tap or swipe to flip',
              ),
              const SizedBox(height: 8),
              _InteractiveConceptCard(concept: concept, cardData: cardData),
              const SizedBox(height: 15),
              _ConceptFaceLabel(
                label: 'REVERSE',
                color: colors.first,
                trailing: 'Security code stays masked',
              ),
              const SizedBox(height: 8),
              AspectRatio(
                aspectRatio: AppDimensions.paymentCardAspect,
                child: _PremiumCardSurface(
                  concept: concept,
                  face: _CardFace.back,
                  cardData: cardData,
                  cvvFocused: true,
                ),
              ),
              const SizedBox(height: 20),
              const _FormComposition(),
            ],
          ),
        ),
      ),
    );
  }
}

class _ConceptFaceLabel extends StatelessWidget {
  const _ConceptFaceLabel({
    required this.label,
    required this.color,
    required this.trailing,
  });

  final String label;
  final Color color;
  final String trailing;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 6,
        height: 6,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 7),
      Text(
        label,
        style: TextStyle(
          fontFamily: AppFontFamily.primary,
          fontSize: 9,
          fontWeight: FontWeight.w700,
          letterSpacing: 1,
          color: const Color(0xff48554D),
        ),
      ),
      const Spacer(),
      Text(
        trailing,
        style: TextStyle(
          fontFamily: AppFontFamily.primary,
          fontSize: 9,
          color: const Color(0xff7C857F),
        ),
      ),
    ],
  );
}

class _InteractiveConceptCard extends StatefulWidget {
  const _InteractiveConceptCard({
    required this.concept,
    required this.cardData,
  });

  final CardDesignConcept concept;
  final CardPreviewData cardData;

  @override
  State<_InteractiveConceptCard> createState() =>
      _InteractiveConceptCardState();
}

class _InteractiveConceptCardState extends State<_InteractiveConceptCard> {
  bool _showBack = false;
  double _dragDistance = 0;

  void _flip() => setState(() => _showBack = !_showBack);

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return GestureDetector(
      onTap: _flip,
      onHorizontalDragStart: (_) => _dragDistance = 0,
      onHorizontalDragUpdate: (details) => _dragDistance += details.delta.dx,
      onHorizontalDragEnd: (_) {
        if (_dragDistance.abs() > 36) _flip();
      },
      child: AspectRatio(
        aspectRatio: AppDimensions.paymentCardAspect,
        child: AnimatedSwitcher(
          duration: reduceMotion ? Duration.zero : MotionTokens.paymentCardFlip,
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, animation) => AnimatedBuilder(
            animation: animation,
            child: child,
            builder: (context, child) {
              final isBack = child?.key == const ValueKey('reverse');
              final angle = (1 - animation.value) * math.pi / 2;
              return Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.0014)
                  ..rotateY(isBack ? -angle : angle),
                child: child,
              );
            },
          ),
          child: _PremiumCardSurface(
            key: ValueKey(_showBack ? 'reverse' : 'front'),
            concept: widget.concept,
            face: _showBack ? _CardFace.back : _CardFace.front,
            cardData: widget.cardData,
            cvvFocused: _showBack,
          ),
        ),
      ),
    );
  }
}

enum _CardFace { front, back }

class _PremiumCardSurface extends StatelessWidget {
  const _PremiumCardSurface({
    super.key,
    required this.concept,
    required this.face,
    required this.cardData,
    this.cvvFocused = false,
  });

  final CardDesignConcept concept;
  final _CardFace face;
  final CardPreviewData cardData;
  final bool cvvFocused;

  @override
  Widget build(BuildContext context) {
    final colors = concept.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(19),
        boxShadow: [
          BoxShadow(
            color: colors.first.withValues(alpha: 0.24),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
          BoxShadow(
            color: Colors.white.withValues(alpha: 0.62),
            blurRadius: 0,
            spreadRadius: 1,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(19),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (concept == CardDesignConcept.premiumGlass)
              Positioned.fill(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 4, sigmaY: 4),
                  child: ColoredBox(
                    color: Colors.white.withValues(alpha: 0.035),
                  ),
                ),
              ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: concept == CardDesignConcept.premiumGlass
                      ? colors
                            .map((color) => color.withValues(alpha: 0.74))
                            .toList()
                      : colors,
                  stops: const [0, 0.55, 1],
                ),
              ),
            ),
            CustomPaint(
              painter: _CardPatternPainter(concept: concept),
              isComplex: false,
            ),
            if (concept == CardDesignConcept.premiumGlass)
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.centerRight,
                      colors: [
                        Colors.white.withValues(alpha: 0.13),
                        Colors.white.withValues(alpha: 0.025),
                        Colors.transparent,
                      ],
                    ),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.26),
                    ),
                    borderRadius: BorderRadius.circular(19),
                  ),
                ),
              ),
            if (face == _CardFace.front)
              _FrontFace(concept: concept, cardData: cardData)
            else
              _BackFace(concept: concept, cvvFocused: cvvFocused),
          ],
        ),
      ),
    );
  }
}

class _FrontFace extends StatelessWidget {
  const _FrontFace({required this.concept, required this.cardData});

  final CardDesignConcept concept;
  final CardPreviewData cardData;

  @override
  Widget build(BuildContext context) {
    final foreground = Colors.white.withValues(alpha: 0.94);
    final quiet = Colors.white.withValues(alpha: 0.66);
    final metallic = concept.metallic;
    return Padding(
      padding: const EdgeInsets.fromLTRB(23, 19, 23, 17),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'GHEM & SOHOB',
            textAlign: TextAlign.right,
            style: TextStyle(
              fontFamily: AppFontFamily.primary,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.1,
              color: foreground,
            ),
          ),
          const SizedBox(height: 19),
          Row(
            children: [
              _MetallicChip(color: metallic),
              const SizedBox(width: 14),
              CustomPaint(
                size: const Size(23, 25),
                painter: _ContactlessPainter(color: foreground),
              ),
            ],
          ),
          const Spacer(),
          AnimatedSwitcher(
            duration: MotionTokens.paymentNetworkLogo,
            child: Text(
              cardData.maskedNumber,
              key: ValueKey(cardData.maskedNumber),
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                fontFamily: AppFontFamily.primary,
                fontSize: 20,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.55,
                color: foreground,
              ),
            ),
          ),
          const SizedBox(height: 11),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'CARD HOLDER',
                      style: TextStyle(
                        fontFamily: AppFontFamily.primary,
                        fontSize: 7,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.7,
                        color: quiet,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'AHMED ALHARBI',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: AppFontFamily.primary,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.5,
                        color: foreground,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'VALID THRU',
                    style: TextStyle(
                      fontFamily: AppFontFamily.primary,
                      fontSize: 6.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.55,
                      color: quiet,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '08/29',
                    style: TextStyle(
                      fontFamily: AppFontFamily.primary,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.7,
                      color: foreground,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 17),
              _NetworkMark(brand: cardData.brand, color: foreground),
            ],
          ),
        ],
      ),
    );
  }
}

class _BackFace extends StatelessWidget {
  const _BackFace({required this.concept, required this.cvvFocused});

  final CardDesignConcept concept;
  final bool cvvFocused;

  @override
  Widget build(BuildContext context) {
    final colors = concept.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 38,
            margin: const EdgeInsets.only(top: 4),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [colors.first.withValues(alpha: 0.98), colors.first],
              ),
            ),
          ),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    height: 35,
                    padding: const EdgeInsetsDirectional.only(start: 10),
                    alignment: Alignment.centerLeft,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          concept.metallic.withValues(alpha: 0.66),
                          Colors.white.withValues(alpha: 0.75),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      'AUTHORIZED SIGNATURE',
                      style: TextStyle(
                        fontFamily: AppFontFamily.primary,
                        fontSize: 7,
                        letterSpacing: 0.55,
                        color: colors.first.withValues(alpha: 0.75),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 9),
                AnimatedContainer(
                  duration: MotionTokens.paymentFocus,
                  width: 48,
                  height: 35,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: cvvFocused
                        ? concept.metallic.withValues(alpha: 0.28)
                        : Colors.black.withValues(alpha: 0.17),
                    border: Border.all(
                      color: cvvFocused
                          ? concept.metallic
                          : Colors.white.withValues(alpha: 0.25),
                    ),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    '•••',
                    style: TextStyle(
                      fontFamily: AppFontFamily.primary,
                      fontSize: 12,
                      letterSpacing: 2,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 11),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 23),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'For customer service, use the secure help centre.',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: AppFontFamily.primary,
                      fontSize: 7,
                      color: Colors.white.withValues(alpha: 0.68),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _NetworkMark(
                  brand: CardBrand.visa,
                  color: Colors.white.withValues(alpha: 0.87),
                  small: true,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MetallicChip extends StatelessWidget {
  const _MetallicChip({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 42,
    height: 32,
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [color.withValues(alpha: 0.75), color, const Color(0xffF0DDA9)],
      ),
      borderRadius: BorderRadius.circular(6),
      border: Border.all(color: Colors.white.withValues(alpha: 0.42)),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.18),
          blurRadius: 5,
          offset: const Offset(0, 2),
        ),
      ],
    ),
    child: CustomPaint(painter: _ChipCircuitPainter()),
  );
}

class _NetworkMark extends StatelessWidget {
  const _NetworkMark({
    required this.brand,
    required this.color,
    this.small = false,
  });

  final CardBrand brand;
  final Color color;
  final bool small;

  @override
  Widget build(BuildContext context) {
    if (brand == CardBrand.mastercard) {
      return SizedBox(
        width: small ? 28 : 34,
        height: small ? 18 : 22,
        child: Stack(
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: _NetworkCircle(
                color: const Color(0xffD87855),
                size: small ? 16 : 20,
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: _NetworkCircle(
                color: const Color(0xffE7BD77),
                size: small ? 16 : 20,
              ),
            ),
          ],
        ),
      );
    }
    final label = brand == CardBrand.mada ? 'mada' : brand.label;
    return Text(
      label.isEmpty ? 'CARD' : label,
      style: TextStyle(
        fontFamily: AppFontFamily.primary,
        fontSize: small ? 9 : 13,
        fontWeight: FontWeight.w700,
        fontStyle: brand == CardBrand.visa
            ? FontStyle.italic
            : FontStyle.normal,
        letterSpacing: brand == CardBrand.visa ? 0.3 : 0.6,
        color: color,
      ),
    );
  }
}

class _NetworkCircle extends StatelessWidget {
  const _NetworkCircle({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}

class _FormComposition extends StatelessWidget {
  const _FormComposition();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Text(
            'Payment details',
            style: TextStyle(
              fontFamily: AppFontFamily.primary,
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: const Color(0xff24352D),
            ),
          ),
          const Spacer(),
          Icon(
            Icons.verified_user_outlined,
            size: 14,
            color: AppColor.primaryColor,
          ),
          const SizedBox(width: 4),
          Text(
            'Encrypted',
            style: TextStyle(
              fontFamily: AppFontFamily.primary,
              fontSize: 10,
              fontWeight: FontWeight.w500,
              color: const Color(0xff627168),
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      const _PreviewInput(
        label: 'Cardholder name',
        hint: 'Name on card',
        icon: Icons.person_outline_rounded,
      ),
      const SizedBox(height: 7),
      const _PreviewInput(
        label: 'Card number',
        hint: '••••  ••••  ••••  ••••',
        icon: Icons.credit_card_rounded,
      ),
      const SizedBox(height: 7),
      const Row(
        children: [
          Expanded(
            child: _PreviewInput(
              label: 'Expiry date',
              hint: 'MM / YY',
              icon: Icons.calendar_today_outlined,
            ),
          ),
          SizedBox(width: 9),
          Expanded(
            child: _PreviewInput(
              label: 'Security code',
              hint: '•••',
              icon: Icons.lock_outline_rounded,
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      Row(
        children: [
          Container(
            width: 17,
            height: 17,
            decoration: BoxDecoration(
              color: AppColor.primaryColor,
              borderRadius: BorderRadius.circular(5),
            ),
            child: const Icon(
              Icons.check_rounded,
              size: 13,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Save this card securely for next time',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: AppFontFamily.primary,
                fontSize: 10,
                color: const Color(0xff515D55),
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'TOTAL',
                  style: TextStyle(
                    fontFamily: AppFontFamily.primary,
                    fontSize: 8,
                    letterSpacing: 1,
                    color: const Color(0xff79817C),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'SAR 128.00',
                  style: TextStyle(
                    fontFamily: AppFontFamily.primary,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xff26382F),
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [AppColor.primaryColor, AppColor.primaryColorDeep],
              ),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Text(
              'Pay securely',
              style: TextStyle(
                fontFamily: AppFontFamily.primary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    ],
  );
}

class _PreviewInput extends StatelessWidget {
  const _PreviewInput({
    required this.label,
    required this.hint,
    required this.icon,
  });

  final String label;
  final String hint;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    height: 48,
    padding: const EdgeInsets.symmetric(horizontal: 10),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.86),
      borderRadius: BorderRadius.circular(9),
      border: Border.all(color: const Color(0xffDDE1DC)),
    ),
    child: Row(
      children: [
        Icon(icon, size: 15, color: const Color(0xff77827B)),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontFamily: AppFontFamily.primary,
                  fontSize: 8,
                  fontWeight: FontWeight.w500,
                  color: const Color(0xff718078),
                ),
              ),
              Text(
                hint,
                style: TextStyle(
                  fontFamily: AppFontFamily.primary,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: const Color(0xff59665E),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _CardPatternPainter extends CustomPainter {
  const _CardPatternPainter({required this.concept});

  final CardDesignConcept concept;

  @override
  void paint(Canvas canvas, Size size) {
    final lineColor = Colors.white.withValues(
      alpha: concept == CardDesignConcept.midnightMetal ? 0.095 : 0.12,
    );
    final paint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = concept == CardDesignConcept.midnightMetal ? 0.7 : 0.85;
    for (var line = 0; line < 5; line++) {
      final path = Path();
      final y = size.height * (0.68 + line * 0.075);
      path.moveTo(-8, y - 24);
      path.cubicTo(
        size.width * 0.28,
        y + 27,
        size.width * 0.46,
        y - 52,
        size.width * 0.70,
        y - 4,
      );
      path.cubicTo(
        size.width * 0.84,
        y + 20,
        size.width * 0.93,
        y + 1,
        size.width + 10,
        y - 19,
      );
      canvas.drawPath(path, paint);
    }

    if (concept == CardDesignConcept.midnightMetal) {
      final gloss = Paint()
        ..shader =
            RadialGradient(
              colors: [
                concept.metallic.withValues(alpha: 0.20),
                concept.metallic.withValues(alpha: 0.02),
                Colors.transparent,
              ],
              stops: const [0, 0.44, 1],
            ).createShader(
              Rect.fromCircle(
                center: Offset(size.width * 0.74, size.height * 0.20),
                radius: size.width * 0.52,
              ),
            );
      canvas.drawRect(Offset.zero & size, gloss);
    }
    if (concept == CardDesignConcept.signatureCoffee) {
      final glow = Paint()
        ..shader =
            RadialGradient(
              colors: [
                concept.metallic.withValues(alpha: 0.16),
                Colors.transparent,
              ],
            ).createShader(
              Rect.fromCircle(
                center: Offset(size.width * 0.94, size.height * 0.02),
                radius: size.width * 0.56,
              ),
            );
      canvas.drawRect(Offset.zero & size, glow);
    }
  }

  @override
  bool shouldRepaint(covariant _CardPatternPainter oldDelegate) =>
      concept != oldDelegate.concept;
}

class _ChipCircuitPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xff8E744A).withValues(alpha: 0.58)
      ..strokeWidth = 0.8
      ..style = PaintingStyle.stroke;
    final bounds = RRect.fromRectAndRadius(
      Rect.fromLTWH(3, 3, size.width - 6, size.height - 6),
      const Radius.circular(4),
    );
    canvas.drawRRect(bounds, paint);
    canvas.drawLine(
      Offset(size.width * 0.34, 3),
      Offset(size.width * 0.34, size.height - 3),
      paint,
    );
    canvas.drawLine(
      Offset(size.width * 0.66, 3),
      Offset(size.width * 0.66, size.height - 3),
      paint,
    );
    canvas.drawLine(
      Offset(3, size.height * 0.5),
      Offset(size.width - 3, size.height * 0.5),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ContactlessPainter extends CustomPainter {
  const _ContactlessPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: 0.86)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round;
    for (var index = 0; index < 3; index++) {
      final left = size.width * (0.15 + index * 0.22);
      final rect = Rect.fromLTWH(
        left,
        2 + index * 2,
        size.width * 0.78,
        size.height - 4 - index * 4,
      );
      canvas.drawArc(rect, -math.pi / 3, math.pi * 2 / 3, false, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ContactlessPainter oldDelegate) =>
      oldDelegate.color != color;
}
