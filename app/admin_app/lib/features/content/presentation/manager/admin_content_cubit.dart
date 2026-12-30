import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:admin_app/core/error/admin_error_message.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/features/content/data/admin_content_repository.dart';
import 'package:admin_app/features/content/data/admin_content_starter_content.dart';
import 'package:admin_app/features/content/domain/admin_content_record.dart';
import 'package:admin_app/features/content/domain/admin_content_repository.dart';
import 'package:admin_app/features/content/presentation/manager/admin_content_state.dart';

class AdminContentCubit extends Cubit<AdminContentState> {
  AdminContentCubit({AdminContentRepository? repository})
    : _repository = repository ?? SupabaseAdminContentRepository(),
      super(const AdminContentState());

  final AdminContentRepository _repository;
  int _loadGeneration = 0;

  Future<void> load() async {
    final generation = ++_loadGeneration;
    emit(state.copyWith(status: AdminContentStatus.loading, clearError: true));
    try {
      final results = await Future.wait<Object>([
        _repository.loadLegalDocuments(),
        _repository.loadFaqItems(),
        _repository.loadOnboardingSlides(),
      ]);
      if (isClosed || generation != _loadGeneration) return;
      final legalDocuments = results[0] as List<LegalDocumentContent>;
      final faqItems = results[1] as List<FaqContent>;
      emit(
        state.copyWith(
          status: AdminContentStatus.ready,
          legalDocuments: legalDocuments.isEmpty
              ? [AdminContentStarterContent.privacyPolicy]
              : legalDocuments,
          faqItems: faqItems.isEmpty
              ? AdminContentStarterContent.faqItems
              : faqItems,
          onboardingSlides: results[2] as List<OnboardingSlideContent>,
          usesStarterLegalDocument: legalDocuments.isEmpty,
          usesStarterFaqItems: faqItems.isEmpty,
          clearError: true,
        ),
      );
    } catch (error) {
      if (isClosed || generation != _loadGeneration) return;
      emit(
        state.copyWith(
          status: AdminContentStatus.failure,
          errorMessage: adminErrorMessage(error, fallback: S.contentLoadFailed),
        ),
      );
    }
  }

  Future<bool> saveLegalDocument(LegalDocumentContent document) =>
      _mutate(() => _repository.saveLegalDocument(document));

  Future<bool> deleteLegalDocument(String id) =>
      _mutate(() => _repository.deleteLegalDocument(id));

  Future<bool> setLegalPublished(String id, bool published) =>
      _mutate(() => _repository.setLegalPublished(id, published));

  Future<bool> saveFaqItem(FaqContent item) =>
      _mutate(() => _repository.saveFaqItem(item));

  Future<bool> publishStarterFaqItems() => _mutate(
    () => _repository.saveFaqItems(AdminContentStarterContent.faqItems),
  );

  Future<bool> publishStarterLegalDocument() => _mutate(
    () =>
        _repository.saveLegalDocument(AdminContentStarterContent.privacyPolicy),
  );

  Future<bool> deleteFaqItem(String id) =>
      _mutate(() => _repository.deleteFaqItem(id));

  Future<bool> setFaqActive(String id, bool active) =>
      _mutate(() => _repository.setFaqActive(id, active));

  Future<bool> saveOnboardingSlide(OnboardingSlideContent slide) =>
      _mutate(() => _repository.saveOnboardingSlide(slide));

  Future<bool> deleteOnboardingSlide(String id) =>
      _mutate(() => _repository.deleteOnboardingSlide(id));

  Future<bool> setOnboardingActive(String id, bool active) =>
      _mutate(() => _repository.setOnboardingActive(id, active));

  Future<bool> _mutate(Future<void> Function() operation) async {
    try {
      await operation();
      if (isClosed) return false;
      await load();
      return !isClosed;
    } catch (error) {
      if (!isClosed) {
        emit(
          state.copyWith(
            errorMessage: adminErrorMessage(
              error,
              fallback: S.contentActionFailed,
            ),
          ),
        );
      }
      return false;
    }
  }
}
