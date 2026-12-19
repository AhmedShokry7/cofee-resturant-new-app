import 'package:file_picker/file_picker.dart';

import 'package:admin_app/core/error/admin_error_message.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/features/loyalty/data/loyalty_points_excel_mapper.dart';
import 'package:admin_app/features/loyalty/data/loyalty_points_excel_service.dart';
import 'package:admin_app/features/loyalty/domain/entities/admin_loyalty_member.dart';
import 'package:admin_app/features/loyalty/domain/repositories/loyalty_repository.dart';
import 'package:admin_app/features/loyalty/presentation/manager/admin_loyalty_cubit.dart';

class LoyaltyPointsImportReport {
  const LoyaltyPointsImportReport({
    required this.rowCount,
    required this.updated,
    required this.unchanged,
    required this.errors,
  });

  final int rowCount;
  final int updated;
  final int unchanged;
  final List<LoyaltyPointsExcelRowError> errors;
}

/// Imports exact loyalty point balances and exports the member directory.
class AdminLoyaltyExcelController {
  AdminLoyaltyExcelController({required this.cubit, required this.onProgress});

  final AdminLoyaltyCubit cubit;
  final void Function(double? progress) onProgress;

  bool importing = false;
  bool exporting = false;
  String? lastError;

  Future<LoyaltyPointsImportReport?> importFile({
    required List<AdminLoyaltyMember> members,
  }) async {
    if (importing || exporting) return null;
    importing = true;
    lastError = null;
    onProgress(0);
    try {
      final file = await FilePicker.pickFile(
        dialogTitle: S.importExcel,
        // ignore: deprecated_member_use
        type: FileType.custom,
        // ignore: deprecated_member_use
        allowedExtensions: const <String>['xlsx'],
      );
      if (file == null) return null;

      onProgress(0.15);
      final parsed = LoyaltyPointsExcelMapper.fromRows(
        LoyaltyPointsExcelService.parseWorkbook(await file.readAsBytes()),
        members: members,
      );
      final errors = List<LoyaltyPointsExcelRowError>.from(parsed.errors);
      var updated = 0;
      var unchanged = 0;
      final total = parsed.balances.length;

      for (var index = 0; index < total; index++) {
        final balance = parsed.balances[index];
        try {
          final outcome = await cubit.setMemberPointsBalance(
            userId: balance.member.userId,
            pointsBalance: balance.pointsBalance,
            note: balance.note ?? S.loyaltyExcelImportNote,
            reload: false,
          );
          switch (outcome) {
            case LoyaltyPointsBalanceImportOutcome.updated:
              updated++;
              break;
            case LoyaltyPointsBalanceImportOutcome.unchanged:
              unchanged++;
              break;
            case LoyaltyPointsBalanceImportOutcome.memberNotFound:
            case LoyaltyPointsBalanceImportOutcome.invalidBalance:
            case LoyaltyPointsBalanceImportOutcome.failed:
              errors.add(
                LoyaltyPointsExcelRowError(
                  rowNumber: balance.rowNumber,
                  customer: balance.member.displayName,
                  reason: _outcomeMessage(outcome),
                ),
              );
              break;
          }
        } catch (error) {
          errors.add(
            LoyaltyPointsExcelRowError(
              rowNumber: balance.rowNumber,
              customer: balance.member.displayName,
              reason: adminErrorMessage(
                error,
                fallback: S.loyaltyExcelAdjustmentFailed,
              ),
            ),
          );
        }
        onProgress(0.15 + 0.75 * (index + 1) / total);
      }

      if (updated > 0) {
        onProgress(0.95);
        await cubit.load();
      }
      onProgress(1);
      return LoyaltyPointsImportReport(
        rowCount: parsed.rowCount,
        updated: updated,
        unchanged: unchanged,
        errors: errors,
      );
    } catch (error) {
      lastError = adminErrorMessage(error, fallback: S.invalidExcelFile);
      return null;
    } finally {
      importing = false;
      onProgress(null);
    }
  }

  Future<bool> exportFile(Iterable<AdminLoyaltyMember> members) async {
    if (importing || exporting) return false;
    exporting = true;
    lastError = null;
    onProgress(0);
    try {
      final rows = LoyaltyPointsExcelMapper.toRows(members);
      onProgress(0.5);
      final date = DateTime.now().toIso8601String().split('T').first;
      final path = await FilePicker.saveFile(
        dialogTitle: S.exportExcel,
        fileName: 'loyalty-members-$date.xlsx',
        bytes: LoyaltyPointsExcelService.buildWorkbook(rows),
        // ignore: deprecated_member_use
        mimeType:
            'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        // ignore: deprecated_member_use
        type: FileType.custom,
        // ignore: deprecated_member_use
        allowedExtensions: const <String>['xlsx'],
      );
      if (path == null) return false;
      onProgress(1);
      return true;
    } catch (error) {
      lastError = adminErrorMessage(error, fallback: S.exportExcel);
      return false;
    } finally {
      exporting = false;
      onProgress(null);
    }
  }

  Future<bool> downloadSample() async {
    if (importing || exporting) return false;
    exporting = true;
    lastError = null;
    onProgress(0);
    try {
      final date = DateTime.now().toIso8601String().split('T').first;
      final path = await FilePicker.saveFile(
        dialogTitle: S.downloadSampleFile,
        fileName: 'loyalty-points-sample-$date.xlsx',
        bytes: LoyaltyPointsExcelService.buildWorkbook([
          LoyaltyPointsExcelService.headers,
        ]),
        // ignore: deprecated_member_use
        mimeType:
            'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        // ignore: deprecated_member_use
        type: FileType.custom,
        // ignore: deprecated_member_use
        allowedExtensions: const <String>['xlsx'],
      );
      if (path == null) return false;
      onProgress(1);
      return true;
    } catch (error) {
      lastError = adminErrorMessage(error, fallback: S.exportExcel);
      return false;
    } finally {
      exporting = false;
      onProgress(null);
    }
  }

  static String _outcomeMessage(
    LoyaltyPointsBalanceImportOutcome outcome,
  ) => switch (outcome) {
    LoyaltyPointsBalanceImportOutcome.updated => S.loyaltyExcelAdjustmentFailed,
    LoyaltyPointsBalanceImportOutcome.unchanged =>
      S.loyaltyExcelAdjustmentFailed,
    LoyaltyPointsBalanceImportOutcome.memberNotFound =>
      S.loyaltyExcelMemberNotFound,
    LoyaltyPointsBalanceImportOutcome.invalidBalance =>
      S.loyaltyExcelInvalidBalance,
    LoyaltyPointsBalanceImportOutcome.failed => S.loyaltyExcelAdjustmentFailed,
  };
}
