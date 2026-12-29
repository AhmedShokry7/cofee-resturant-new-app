import 'package:flutter/animation.dart';

import 'package:new_coffee/features/design/data/model/published_design.dart';

/// The lengths and curves a transition in the app is allowed to take.
///
/// Screen code kept restating its own milliseconds, so a screen could end up
/// slower than the UI it hands over to. Anything with the same feel picks from
/// here instead of writing a fresh literal.
class MotionTokens {
  /// Applies the selected design's timing to a semantic motion token.
  /// Reduced motion is resolved by [DesignMotionScope] at the widget boundary;
  /// this mapping adjusts standard versus expressive timing.
  static Duration forPreset(Duration base, DesignMotionPreset preset) =>
      switch (preset) {
        DesignMotionPreset.reduced => Duration.zero,
        DesignMotionPreset.standard => base,
        DesignMotionPreset.expressive => Duration(
          microseconds: (base.inMicroseconds * 1.12).round(),
        ),
      };

  /// An entrance the customer watches: a fade, a scale, or both together.
  static const Duration entrance = Duration(milliseconds: 300);

  /// Subtle image decode reveal; deliberately shorter than a content entrance.
  static const Duration imageReveal = Duration(milliseconds: 180);

  /// The curve that belongs with [entrance]: it arrives quickly and settles.
  static const Curve entranceCurve = Curves.easeOutCubic;
  static const Curve easeOutCurve = Curves.easeOut;
  static const Curve easeInCurve = Curves.easeIn;
  static const Curve easeInOutCurve = Curves.easeInOut;
  static const Curve overshootCurve = Curves.easeOutBack;
  static const double splashStartScale = 0.92;

  /// A control changing colour for its own state: focus, press, disabled.
  ///
  /// Shorter than [entrance] on purpose - it answers an action the customer
  /// already took, so it must register rather than arrive.
  static const Duration stateChange = Duration(milliseconds: 200);
  static const Duration paymentCardEntrance = Duration(milliseconds: 480);
  static const Duration paymentCardFlip = Duration(milliseconds: 220);
  static const Duration paymentNetworkLogo = Duration(milliseconds: 170);
  static const Duration paymentFocus = Duration(milliseconds: 180);
  static const Duration addToCartPendingHold = Duration(milliseconds: 600);
  static const Duration addToCartSuccessHold = Duration(milliseconds: 1600);
  static const Duration addToCartErrorHold = Duration(milliseconds: 1000);
  static const Duration cartPress = Duration(milliseconds: 100);
  static const Duration cartLift = Duration(milliseconds: 120);
  static const Duration cartFlight = Duration(milliseconds: 500);
  static const Duration cartFlightTotal = Duration(milliseconds: 620);
  static const Duration cartBounce = Duration(milliseconds: 240);
  static const Duration cartBadge = Duration(milliseconds: 180);
  static const Curve cartLiftCurve = Curves.easeOutCubic;
  static const Curve cartFlightCurve = Curves.easeInOutCubic;

  /// How long a page indicator's dots take to change shape. It is shorter than
  /// [entrance] on purpose: the row has to be settled before the page it
  /// describes arrives, or the two look out of step.
  static const Duration contentMorph = Duration(milliseconds: 220);

  /// A page moving under the customer's finger, or under the app's own timer.
  ///
  /// Roughly a third of a second is the ceiling before a slide reads as a wait
  /// rather than a cut, and it pairs with [entranceCurve] so the movement starts
  /// the moment it is asked for instead of easing in.
  static const Duration pageSlide = Duration(milliseconds: 280);

  /// A destination change should begin immediately and settle before it reads
  /// as a pause. Platform route builders use this shorter token for push/pop.
  static const Duration routeTransition = Duration(milliseconds: 180);

  /// A product card morphing into its details page (expandable transition).
  ///
  /// Slower than [pageSlide] on purpose: the customer watches the card itself
  /// travel, lift and reshape, so the eye needs time to follow the image.
  /// The collapse is quicker — the customer already knows the destination.
  static const Duration productExpand = Duration(milliseconds: 420);
  static const Duration productCollapse = Duration(milliseconds: 340);
  static const Curve productExpandCurve = Curves.easeInOutCubic;
  static const Curve productCollapseCurve = Curves.easeInOutCubic;

  /// A confirmed purchase arriving at its resting success state.
  ///
  /// The checkmark scales and fades in once; reduced-motion users see the
  /// same final state immediately.
  static const Duration successReveal = Duration(milliseconds: 420);
  static const Duration assistantTypingCycle = Duration(milliseconds: 900);
  static const Duration shimmerCycle = Duration(milliseconds: 1500);

  /// How long an auto-advancing carousel holds one page before moving on.
  ///
  /// Long enough to read a banner's picture and its headline, short enough that
  /// a customer who is not interested is back at the content within a beat.
  static const Duration carouselHold = Duration(seconds: 5);

  /// How long a row that walks on its own stays where the customer left it
  /// before it starts again.
  ///
  /// They stopped it to read something, so the pause has to outlast that look -
  /// a row that slid off while their finger was still on the glass would move
  /// out from under them.
  static const Duration marqueeResumeHold = Duration(milliseconds: 2500);

  /// How long a transient message (a snackbar) stays up.
  ///
  /// Long enough to read a sentence without interrupting what the customer was
  /// doing, short enough that it is gone before they expect to act on it. A
  /// snackbar that must disappear on a timer uses this same length for both, or
  /// the timer and the widget disagree about when the message is over.
  static const Duration messageHold = Duration(seconds: 3);
}
