import 'package:admin_app/features/branches/presentation/widgets/branch_location_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'package:admin_app/core/locale/app_strings.dart';

void main() {
  testWidgets('typing an address does not invent branch coordinates', (
    tester,
  ) async {
    LatLng? pickedPoint;
    String? typedAddress;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AdminLocationPicker(
            onPicked: (point, _) => pickedPoint = point,
            onAddressChanged: (value) => typedAddress = value,
          ),
        ),
      ),
    );

    final addressField = find.byWidgetPredicate(
      (widget) =>
          widget is TextField &&
          widget.decoration?.labelText == S.branchAddress,
    );
    expect(addressField, findsOneWidget);
    await tester.enterText(addressField, 'عنوان فرع جدة');

    expect(typedAddress, 'عنوان فرع جدة');
    expect(pickedPoint, isNull);
    expect(find.text('OpenStreetMap contributors'), findsOneWidget);
  });
}
