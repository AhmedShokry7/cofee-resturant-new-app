import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:admin_app/core/error/admin_error_message.dart';
import 'package:admin_app/features/hr/documents/hr_employee_document.dart';
import 'package:admin_app/features/hr/documents/hr_employee_documents_repository.dart';
import 'package:admin_app/features/hr/documents/supabase_hr_employee_documents_repository.dart';

class HrEmployeeDocumentsState {
  const HrEmployeeDocumentsState({
    this.loading = false,
    this.saving = false,
    this.documents = const [],
    this.errorMessage,
  });

  final bool loading;
  final bool saving;
  final List<HrEmployeeDocument> documents;
  final String? errorMessage;

  HrEmployeeDocumentsState copyWith({
    bool? loading,
    bool? saving,
    List<HrEmployeeDocument>? documents,
    String? errorMessage,
    bool clearError = false,
  }) => HrEmployeeDocumentsState(
    loading: loading ?? this.loading,
    saving: saving ?? this.saving,
    documents: documents ?? this.documents,
    errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
  );
}

class HrEmployeeDocumentsCubit extends Cubit<HrEmployeeDocumentsState> {
  HrEmployeeDocumentsCubit({HrEmployeeDocumentsRepository? repository})
    : _repository = repository ?? SupabaseHrEmployeeDocumentsRepository(),
      super(const HrEmployeeDocumentsState());

  final HrEmployeeDocumentsRepository _repository;

  Future<void> load(String staffId) async {
    emit(state.copyWith(loading: true, clearError: true));
    try {
      final documents = await _repository.load(staffId);
      if (!isClosed) {
        emit(
          state.copyWith(
            loading: false,
            documents: documents,
            clearError: true,
          ),
        );
      }
    } catch (error) {
      if (!isClosed) {
        emit(
          state.copyWith(
            loading: false,
            errorMessage: adminErrorMessage(error),
          ),
        );
      }
    }
  }

  Future<bool> upload({
    required String staffId,
    required String documentKey,
    required String title,
    required String fileName,
    required Uint8List bytes,
    DateTime? expiresOn,
    String? sourceReference,
  }) async {
    emit(state.copyWith(saving: true, clearError: true));
    try {
      await _repository.upload(
        staffId: staffId,
        documentKey: documentKey,
        title: title,
        fileName: fileName,
        bytes: bytes,
        expiresOn: expiresOn,
        sourceReference: sourceReference,
      );
      final documents = await _repository.load(staffId);
      if (!isClosed) {
        emit(
          state.copyWith(saving: false, documents: documents, clearError: true),
        );
      }
      return true;
    } catch (error) {
      if (!isClosed) {
        emit(
          state.copyWith(saving: false, errorMessage: adminErrorMessage(error)),
        );
      }
      return false;
    }
  }

  Future<Uri?> access(String documentId) async {
    try {
      return await _repository.access(documentId);
    } catch (error) {
      if (!isClosed) {
        emit(state.copyWith(errorMessage: adminErrorMessage(error)));
      }
      return null;
    }
  }

  Future<bool> archive(String staffId, String documentId) async {
    emit(state.copyWith(saving: true, clearError: true));
    try {
      await _repository.archive(documentId);
      final documents = await _repository.load(staffId);
      if (!isClosed) {
        emit(
          state.copyWith(saving: false, documents: documents, clearError: true),
        );
      }
      return true;
    } catch (error) {
      if (!isClosed) {
        emit(
          state.copyWith(saving: false, errorMessage: adminErrorMessage(error)),
        );
      }
      return false;
    }
  }
}
