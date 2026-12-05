import 'dart:convert';
import 'dart:io';

void main() {
  final file = File('assets/review/v3_candidate_tokens.json');
  final token = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  final geometry = token['geometry'] as Map<String, dynamic>;
  final type = token['typography'] as Map<String, dynamic>;
  final responsive = token['responsive'] as Map<String, dynamic>;
  final gate = token['publishedThemeGate'] as Map<String, dynamic>;
  final errors = <String>[];

  if (token['status'] !=
      'visual review candidate; not approved and not applied to production') {
    errors.add('Candidate status must remain review-only.');
  }
  final identity = token['identity'] as Map<String, dynamic>;
  if (identity['publishedLightPrimary'] != '#007C63' ||
      identity['candidateLightPrimary'] != '#007E69' ||
      identity['candidateDarkPrimary'] != '#65D6BD') {
    errors.add('Published identity and candidate colors must remain distinct.');
  }
  if (type['fontFamily'] != 'IBM Plex Sans Arabic') {
    errors.add('The catalog must use IBM Plex Sans Arabic.');
  }
  if (geometry['minimumInteractiveTarget'] != 48 ||
      geometry['compactButtonVisualHeight'] != 44 ||
      geometry['productTileMinWidth'] != 150 ||
      geometry['productImageAspectRatio'] != 1) {
    errors.add('Required V3 geometry drifted.');
  }
  if ((responsive['gridFormula'] as String).isEmpty ||
      geometry['otp'] is! Map ||
      (geometry['otp'] as Map)['singleInteractiveField'] != true) {
    errors.add('Grid and OTP interaction contracts must stay explicit.');
  }
  if (gate['preserveExistingPublishedDocumentOnFailure'] != true ||
      gate['mustNotAutoReplaceCurrentTheme'] != true ||
      gate['rejectNewPublishWhenAnyApplicablePairFails'] != true) {
    errors.add(
      'Publish gate must block unsafe new publish without mutating current theme.',
    );
  }
  if (errors.isNotEmpty) {
    stderr.writeln('V3 token lint failed:\n- ${errors.join('\n- ')}');
    exitCode = 1;
    return;
  }
  stdout.writeln('V3 catalog token lint passed; published colors remain preserved.');
}
