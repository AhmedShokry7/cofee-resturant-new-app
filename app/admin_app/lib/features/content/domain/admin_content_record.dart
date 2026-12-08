enum AdminContentKind { legalDocument, faq, onboardingSlide }

sealed class AdminContentRecord {
  const AdminContentRecord({this.id});

  final String? id;
}

final class LegalDocumentContent extends AdminContentRecord {
  const LegalDocumentContent({
    super.id,
    required this.slug,
    required this.titleAr,
    required this.titleEn,
    required this.contentAr,
    required this.contentEn,
    required this.version,
    required this.isPublished,
    this.publishedAt,
    this.updatedAt,
  });

  final String slug;
  final String titleAr;
  final String titleEn;
  final String contentAr;
  final String contentEn;
  final String version;
  final bool isPublished;
  final DateTime? publishedAt;
  final DateTime? updatedAt;
}

final class FaqContent extends AdminContentRecord {
  const FaqContent({
    super.id,
    required this.category,
    required this.questionAr,
    required this.questionEn,
    required this.answerAr,
    required this.answerEn,
    required this.sortOrder,
    required this.isActive,
    this.updatedAt,
  });

  final String category;
  final String questionAr;
  final String questionEn;
  final String answerAr;
  final String answerEn;
  final int sortOrder;
  final bool isActive;
  final DateTime? updatedAt;
}

final class OnboardingSlideContent extends AdminContentRecord {
  const OnboardingSlideContent({
    super.id,
    required this.imageUrl,
    required this.titleAr,
    required this.titleEn,
    required this.bodyAr,
    required this.bodyEn,
    required this.sortOrder,
    required this.isActive,
  });

  final String imageUrl;
  final String titleAr;
  final String titleEn;
  final String bodyAr;
  final String bodyEn;
  final int sortOrder;
  final bool isActive;
}
