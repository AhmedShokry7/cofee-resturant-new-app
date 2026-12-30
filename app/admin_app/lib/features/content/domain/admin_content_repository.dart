import 'admin_content_record.dart';

abstract interface class AdminContentRepository {
  Future<List<LegalDocumentContent>> loadLegalDocuments();
  Future<List<FaqContent>> loadFaqItems();
  Future<List<OnboardingSlideContent>> loadOnboardingSlides();

  Future<void> saveLegalDocument(LegalDocumentContent document);
  Future<void> deleteLegalDocument(String id);
  Future<void> setLegalPublished(String id, bool published);

  Future<void> saveFaqItem(FaqContent item);
  Future<void> saveFaqItems(List<FaqContent> items);
  Future<void> deleteFaqItem(String id);
  Future<void> setFaqActive(String id, bool active);

  Future<void> saveOnboardingSlide(OnboardingSlideContent slide);
  Future<void> deleteOnboardingSlide(String id);
  Future<void> setOnboardingActive(String id, bool active);
}
