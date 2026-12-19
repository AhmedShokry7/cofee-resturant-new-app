/// Normalized position of a fixed item on one branch's dining floor plan.
class DiningFloorElementPosition {
  const DiningFloorElementPosition({required this.x, required this.y});

  final double x;
  final double y;

  factory DiningFloorElementPosition.fromJson(Map<String, dynamic> json) {
    return DiningFloorElementPosition(
      x: _coordinate(json['x']),
      y: _coordinate(json['y']),
    );
  }

  Map<String, double> toJson() => <String, double>{'x': x, 'y': y};
}

double _coordinate(Object? value) {
  final number = value is num ? value.toDouble() : double.tryParse('$value');
  if (number == null || !number.isFinite) return 0;
  return number.clamp(0, 1).toDouble();
}
