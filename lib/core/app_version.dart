/// The customer build version used by the published-design compatibility gate.
///
/// Keep [current] aligned with the customer `pubspec.yaml` version and release
/// `--build-name`. Build numbers do not affect theme compatibility.
abstract final class AppVersion {
  static const String current = '1.0.0';

  static final RegExp _semanticVersion = RegExp(
    r'^(0|[1-9][0-9]{0,8})\.(0|[1-9][0-9]{0,8})\.(0|[1-9][0-9]{0,8})$',
  );

  static List<int>? _parts(String? value) {
    if (value == null || !_semanticVersion.hasMatch(value)) return null;
    return value.split('.').map(int.parse).toList(growable: false);
  }

  static bool isValid(String? value) => _parts(value) != null;

  /// Whether [currentVersion] meets [minimumVersion], comparing numeric
  /// major/minor/patch components rather than lexicographic strings.
  static bool isAtLeast(String? currentVersion, String? minimumVersion) {
    final current = _parts(currentVersion);
    final minimum = _parts(minimumVersion);
    if (current == null || minimum == null) return false;
    for (var index = 0; index < current.length; index++) {
      if (current[index] != minimum[index]) {
        return current[index] > minimum[index];
      }
    }
    return true;
  }
}
