import 'package:toastification/toastification.dart';
import 'package:admin_app/core/feedback/admin_toastification.dart';

/// Toastification keeps managers between widget tests, so clear any overlay
/// tied to a disposed MaterialApp before the next harness is mounted.
void resetToastificationForTest() {
  AdminToastification.disableAutoCloseForTests = true;
  for (final manager in toastification.managers.values) {
    for (final notification in manager.notifications) {
      notification.stop();
    }
    manager.notifications.clear();
  }
  toastification.managers.clear();
}
