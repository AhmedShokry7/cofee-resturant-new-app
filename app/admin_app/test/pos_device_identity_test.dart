import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:admin_app/features/pos/data/pos_device_identity.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('POS device reference is a stable non-secret UUID', () async {
    SharedPreferences.setMockInitialValues({});

    final first = await PosDeviceIdentity.current();
    final second = await PosDeviceIdentity.current();

    expect(
      first,
      matches(
        RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
        ),
      ),
    );
    expect(second, first);
    expect(
      (await SharedPreferences.getInstance()).getString(
        'admin_pos_device_reference_v1',
      ),
      first,
    );
  });
}
