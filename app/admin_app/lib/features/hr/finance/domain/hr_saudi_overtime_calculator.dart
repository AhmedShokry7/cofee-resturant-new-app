/// Calculates overtime under Saudi Labor Law Article 107.
///
/// The hourly amount is the effective hourly wage plus half of the basic
/// hourly wage. Monthly rates use 30 days × 8 hours.
class HrSaudiOvertimeCalculator {
  const HrSaudiOvertimeCalculator._();

  static double? amount({
    required double hours,
    required double? basicMonthlyWage,
    required double? effectiveMonthlyWage,
  }) {
    if (!hours.isFinite ||
        hours <= 0 ||
        basicMonthlyWage == null ||
        !basicMonthlyWage.isFinite ||
        basicMonthlyWage < 0 ||
        effectiveMonthlyWage == null ||
        !effectiveMonthlyWage.isFinite ||
        effectiveMonthlyWage < 0) {
      return null;
    }
    final hourly = effectiveMonthlyWage / 240 + basicMonthlyWage / 480;
    return (hours * hourly * 100).roundToDouble() / 100;
  }
}
