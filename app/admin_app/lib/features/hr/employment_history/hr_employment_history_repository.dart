import 'package:admin_app/features/hr/employment_history/hr_employment_change.dart';

abstract interface class HrEmploymentHistoryRepository {
  Future<List<HrEmploymentChange>> load(String staffId);
}
