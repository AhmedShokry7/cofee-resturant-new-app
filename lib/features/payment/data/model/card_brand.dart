enum CardBrand {
  visa('VISA'),
  mastercard('MASTERCARD'),
  amex('AMEX'),
  mada('mada'),
  discover('DISCOVER'),
  unionPay('UNIONPAY'),
  unknown('');

  const CardBrand(this.label);

  final String label;
}

CardBrand detectCardBrand(String number) {
  final digits = number.replaceAll(RegExp(r'\D'), '');
  return detectCardBrandFromDigits(digits);
}

CardBrand detectCardBrandFromDigits(String digits) {
  if (digits.isEmpty) return CardBrand.unknown;

  // Keep these ranges aligned with Moyasar's Mada BIN list. Check Mada before
  // Visa/Mastercard because Mada cards can share their leading network digits.
  if (_madaPrefixes.any(digits.startsWith)) return CardBrand.mada;
  if (digits.startsWith('4')) return CardBrand.visa;
  if (_isMastercard(digits)) return CardBrand.mastercard;
  if (digits.startsWith('34') || digits.startsWith('37')) return CardBrand.amex;
  if (digits.startsWith('6011') ||
      digits.startsWith('65') ||
      digits.startsWith('64')) {
    return CardBrand.discover;
  }
  if (digits.startsWith('62') ||
      digits.startsWith('60') ||
      digits.startsWith('81')) {
    return CardBrand.unionPay;
  }
  return CardBrand.unknown;
}

/// Common lengths accepted by the enabled schemes. Unknown brands stay
/// eligible for provider validation rather than being rejected by UI hints.
bool hasSupportedCardNumberLength(String number) {
  final digits = number.replaceAll(RegExp(r'\D'), '');
  return hasSupportedCardNumberLengthFromDigits(digits);
}

bool hasSupportedCardNumberLengthFromDigits(String digits) {
  return hasSupportedCardLengthForBrand(
    detectCardBrandFromDigits(digits),
    digits.length,
  );
}

bool hasSupportedCardLengthForBrand(CardBrand brand, int length) =>
    switch (brand) {
      CardBrand.visa => length == 13 || length == 16 || length == 19,
      CardBrand.mastercard || CardBrand.mada => length == 16,
      CardBrand.amex => length == 15,
      CardBrand.discover => length == 16 || length == 19,
      CardBrand.unionPay => length >= 16 && length <= 19,
      CardBrand.unknown => length >= 12 && length <= 19,
    };

/// Maximum digits accepted while entering a number for the detected brand.
///
/// Brands with more than one supported length stay editable up to their
/// longest supported number; validation still checks the exact final length.
int maxCardNumberLengthFromDigits(String digits) =>
    switch (detectCardBrandFromDigits(digits)) {
      CardBrand.mastercard || CardBrand.mada => 16,
      CardBrand.amex => 15,
      CardBrand.visa ||
      CardBrand.discover ||
      CardBrand.unionPay ||
      CardBrand.unknown => 19,
    };

bool passesCardNumberChecksum(String number) {
  final digits = number.replaceAll(RegExp(r'\D'), '');
  return passesCardNumberChecksumFromDigits(digits);
}

bool passesCardNumberChecksumFromDigits(String digits) {
  if (digits.isEmpty) return false;
  var sum = 0;
  var doubleDigit = false;
  for (var index = digits.length - 1; index >= 0; index--) {
    var digit = int.parse(digits[index]);
    if (doubleDigit) {
      digit *= 2;
      if (digit > 9) digit -= 9;
    }
    sum += digit;
    doubleDigit = !doubleDigit;
  }
  return sum % 10 == 0;
}

const _madaPrefixes = <String>{
  '22337902',
  '22337986',
  '22402030',
  '242030',
  '403024',
  '40545400',
  '406136',
  '406996',
  '40719700',
  '40739500',
  '407520',
  '409201',
  '410621',
  '410685',
  '410834',
  '412565',
  '417633',
  '419593',
  '420132',
  '421141',
  '422817',
  '422818',
  '422819',
  '428331',
  '428671',
  '428672',
  '428673',
  '431361',
  '432328',
  '434107',
  '439954',
  '440533',
  '440647',
  '440795',
  '442463',
  '445564',
  '446393',
  '446404',
  '446672',
  '45488707',
  '455036',
  '455708',
  '457865',
  '457997',
  '458456',
  '462220',
  '468540',
  '468541',
  '468542',
  '468543',
  '474491',
  '483010',
  '483011',
  '483012',
  '484783',
  '486094',
  '486095',
  '486096',
  '489318',
  '489319',
  '49098000',
  '492464',
  '504300',
  '513213',
  '515079',
  '516138',
  '520058',
  '521076',
  '52166100',
  '524130',
  '524514',
  '524940',
  '529415',
  '529741',
  '530060',
  '531196',
  '535825',
  '535989',
  '536023',
  '537767',
  '53973776',
  '543085',
  '543357',
  '549760',
  '554180',
  '555610',
  '558563',
  '588845',
  '588848',
  '588850',
  '589206',
  '604906',
  '636120',
  '968201',
  '968202',
  '968203',
  '968204',
  '968205',
  '968206',
  '968207',
  '968208',
  '968209',
  '968211',
};

bool _isMastercard(String digits) {
  if (digits.length < 2) return false;
  final firstTwo = int.tryParse(digits.substring(0, 2)) ?? 0;
  if (firstTwo >= 51 && firstTwo <= 55) return true;
  if (digits.length >= 4) {
    final firstFour = int.tryParse(digits.substring(0, 4)) ?? 0;
    if (firstFour >= 2221 && firstFour <= 2720) return true;
  }
  return false;
}
