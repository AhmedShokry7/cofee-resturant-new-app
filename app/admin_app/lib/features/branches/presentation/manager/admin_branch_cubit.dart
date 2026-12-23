import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:admin_app/core/error/admin_error_message.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/models/admin_branch.dart';
import 'package:admin_app/core/services/postgres_changes_feed.dart';
import 'package:admin_app/features/branches/di/branches_dependencies.dart';
import 'package:admin_app/features/branches/domain/entities/admin_branch_draft.dart';
import 'package:admin_app/features/branches/domain/entities/branch_mutation_outcome.dart';
import 'package:admin_app/features/branches/domain/entities/branch_save_outcome.dart';
import 'package:admin_app/features/branches/domain/repositories/branch_repository.dart';
import 'package:admin_app/features/branches/domain/usecases/delete_branch.dart';
import 'package:admin_app/features/branches/domain/usecases/delete_branch_image_file.dart';
import 'package:admin_app/features/branches/domain/usecases/load_branch_metrics.dart';
import 'package:admin_app/features/branches/domain/usecases/load_branches.dart';
import 'package:admin_app/features/branches/domain/usecases/save_branch.dart';
import 'package:admin_app/features/branches/domain/usecases/set_branch_active.dart';
import 'package:admin_app/features/branches/domain/usecases/set_branch_image.dart';
import 'package:admin_app/features/branches/domain/usecases/upload_branch_image.dart';
import 'package:admin_app/features/branches/presentation/manager/admin_branch_state.dart';

class AdminBranchCubit extends Cubit<AdminBranchState> {
  AdminBranchCubit({
    BranchRepository? repository,
    PostgresChangesFeed? liveFeed,
  }) : this._withUseCases(
         repository ?? BranchesDependencies.repository,
         liveFeed ?? BranchesDependencies.newLiveFeed(),
       );

  AdminBranchCubit._withUseCases(BranchRepository repository, this._liveFeed)
    : _loadBranches = LoadBranchesUseCase(repository),
      _loadBranchMetrics = LoadBranchMetricsUseCase(repository),
      _saveBranch = SaveBranchUseCase(repository),
      _setBranchActive = SetBranchActiveUseCase(repository),
      _deleteBranch = DeleteBranchUseCase(repository),
      _setBranchImage = SetBranchImageUseCase(repository),
      _uploadBranchImage = UploadBranchImageUseCase(repository),
      _deleteBranchImageFile = DeleteBranchImageFileUseCase(repository),
      super(const AdminBranchState());

  final LoadBranchesUseCase _loadBranches;
  final LoadBranchMetricsUseCase _loadBranchMetrics;
  final SaveBranchUseCase _saveBranch;
  final SetBranchActiveUseCase _setBranchActive;
  final DeleteBranchUseCase _deleteBranch;
  final SetBranchImageUseCase _setBranchImage;
  final UploadBranchImageUseCase _uploadBranchImage;
  final DeleteBranchImageFileUseCase _deleteBranchImageFile;
  final PostgresChangesFeed? _liveFeed;
  int _requestId = 0;
  bool _liveStarted = false;
  bool _isShown = true;

  void startLiveUpdates() {
    if (isClosed || _liveStarted) return;
    _liveStarted = true;
    _liveFeed?.start(() {
      if (isClosed || !_isShown) return;
      unawaited(refresh());
    });
  }

  void stopLiveUpdates() {
    if (!_liveStarted) return;
    _liveStarted = false;
    unawaited(_liveFeed?.dispose());
  }

  /// Reconcile retained branch data when the page is visible again.
  void setShown(bool shown) {
    if (isClosed || shown == _isShown) return;
    _isShown = shown;
    if (shown) {
      startLiveUpdates();
      unawaited(refresh());
    } else {
      stopLiveUpdates();
    }
  }

  Future<void> load() async {
    if (isClosed) return;
    emit(state.copyWith(status: AdminBranchStatus.loading, clearError: true));
    await _fetch();
  }

  /// Reloads the rows and metrics without replacing them with a spinner.
  Future<void> refresh() => _fetch();

  Future<void> _fetch() async {
    if (isClosed) return;
    final request = ++_requestId;
    try {
      final branches = await _loadBranches();
      var metrics = state.metrics;
      String? metricsError;
      try {
        metrics = await _loadBranchMetrics();
      } catch (_) {
        // صفر مؤشرات يعني «لا توجد بيانات» بينما الحقيقة «لم تصل البيانات»،
        // فالأرقام السابقة تبقى معروضة مع سبب الفشل فوقها.
        metricsError = S.branchesMetricsFailed;
      }
      if (isClosed || request != _requestId) return;
      emit(
        state.copyWith(
          status: AdminBranchStatus.ready,
          branches: branches,
          metrics: metrics,
          errorMessage: metricsError,
          clearError: metricsError == null,
        ),
      );
    } catch (error) {
      if (isClosed || request != _requestId) return;
      emit(
        state.copyWith(
          status: AdminBranchStatus.failure,
          errorMessage: adminErrorMessage(error),
        ),
      );
    }
  }

  Future<BranchSaveOutcome> saveBranch(AdminBranchDraft draft) async {
    final outcome = await _saveBranch(draft);
    if (outcome == BranchSaveOutcome.saved) await refresh();
    return outcome;
  }

  Future<BranchMutationOutcome> setActive(
    AdminBranch branch,
    bool active,
  ) async {
    final outcome = await _setBranchActive(branch.id, active);
    if (outcome == BranchMutationOutcome.success) await refresh();
    return outcome;
  }

  Future<BranchMutationOutcome> deleteBranch(String branchId) async {
    final outcome = await _deleteBranch(branchId);
    if (outcome == BranchMutationOutcome.success) await refresh();
    return outcome;
  }

  Future<BranchMutationOutcome> updateBranchImage(
    String branchId,
    String? imageUrl,
  ) async {
    final outcome = await _setBranchImage(branchId, imageUrl);
    if (outcome == BranchMutationOutcome.success) await refresh();
    return outcome;
  }

  Future<BranchMutationOutcome> uploadBranchImage({
    required String branchId,
    required Uint8List bytes,
    required String fileName,
    required String contentType,
  }) async {
    final outcome = await _uploadBranchImage(
      branchId: branchId,
      bytes: bytes,
      fileName: fileName,
      contentType: contentType,
    );
    if (outcome == BranchMutationOutcome.success) await refresh();
    return outcome;
  }

  Future<void> deleteBranchImageFile(String? imageUrl) async {
    await _deleteBranchImageFile(imageUrl);
  }

  @override
  Future<void> close() async {
    _requestId++;
    await _liveFeed?.dispose();
    await super.close();
  }
}
