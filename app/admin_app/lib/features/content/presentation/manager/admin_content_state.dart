import 'package:admin_app/features/content/domain/admin_content_record.dart';

enum AdminContentStatus { initial, loading, ready, failure }

class AdminContentState {
  const AdminContentState({
    this.status = AdminContentStatus.initial,
    this.legalDocuments = const <LegalDocumentContent>[],
    this.faqItems = const <FaqContent>[],
    this.onboardingSlides = const <OnboardingSlideContent>[],
    this.errorMessage,
  });

  final AdminContentStatus status;
  final List<LegalDocumentContent> legalDocuments;
  final List<FaqContent> faqItems;
  final List<OnboardingSlideContent> onboardingSlides;
  final String? errorMessage;

  bool get isLoading => status == AdminContentStatus.loading;
  bool get isFailure => status == AdminContentStatus.failure;
  bool get hasContent =>
      legalDocuments.isNotEmpty ||
      faqItems.isNotEmpty ||
      onboardingSlides.isNotEmpty;

  AdminContentState copyWith({
    AdminContentStatus? status,
    List<LegalDocumentContent>? legalDocuments,
    List<FaqContent>? faqItems,
    List<OnboardingSlideContent>? onboardingSlides,
    String? errorMessage,
    bool clearError = false,
  }) => AdminContentState(
    status: status ?? this.status,
    legalDocuments: legalDocuments ?? this.legalDocuments,
    faqItems: faqItems ?? this.faqItems,
    onboardingSlides: onboardingSlides ?? this.onboardingSlides,
    errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
  );
}
