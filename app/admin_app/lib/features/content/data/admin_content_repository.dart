import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:admin_app/core/services/supabase_service.dart';
import 'package:admin_app/features/content/domain/admin_content_record.dart';
import 'package:admin_app/features/content/domain/admin_content_repository.dart';

/// Uses the existing public security-invoker bridge views. Their pending
/// authenticated grants are expected to retain the base-table `settings.write`
/// RLS checks; this client never uses a service credential or the `core` schema.
class SupabaseAdminContentRepository implements AdminContentRepository {
  SupabaseAdminContentRepository([this._client]);

  final SupabaseClient? _client;

  SupabaseClient get _supabase => _client ?? SupabaseService.client;

  @override
  Future<List<LegalDocumentContent>> loadLegalDocuments() async {
    final rows = await _supabase.from('legal_documents').select().order('slug');
    return rows.map(_legalFromRow).toList(growable: false);
  }

  @override
  Future<List<FaqContent>> loadFaqItems() async {
    final rows = await _supabase
        .from('faq_items')
        .select()
        .order('sort_order')
        .order('question_en');
    return rows.map(_faqFromRow).toList(growable: false);
  }

  @override
  Future<List<OnboardingSlideContent>> loadOnboardingSlides() async {
    final rows = await _supabase
        .from('onboarding_slides')
        .select()
        .order('sort_order');
    return rows.map(_slideFromRow).toList(growable: false);
  }

  @override
  Future<void> saveLegalDocument(LegalDocumentContent document) async {
    final values = <String, Object?>{
      'slug': document.slug.trim(),
      'title_ar': document.titleAr.trim(),
      'title_en': document.titleEn.trim(),
      'content_ar': document.contentAr.trim(),
      'content_en': document.contentEn.trim(),
      'version': document.version.trim(),
      'is_published': document.isPublished,
      'published_at': document.isPublished
          ? (document.publishedAt ?? DateTime.now().toUtc()).toIso8601String()
          : document.publishedAt?.toIso8601String(),
    };
    final query = _supabase.from('legal_documents');
    if (document.id == null) {
      await query.insert(values);
    } else {
      await query.update(values).eq('id', document.id!);
    }
  }

  @override
  Future<void> deleteLegalDocument(String id) async {
    await _supabase.from('legal_documents').delete().eq('id', id);
  }

  @override
  Future<void> setLegalPublished(String id, bool published) async {
    await _supabase
        .from('legal_documents')
        .update({
          'is_published': published,
          'published_at': published
              ? DateTime.now().toUtc().toIso8601String()
              : null,
        })
        .eq('id', id);
  }

  @override
  Future<void> saveFaqItem(FaqContent item) async {
    final values = _faqValues(item);
    final query = _supabase.from('faq_items');
    if (item.id == null) {
      await query.insert(values);
    } else {
      await query.update(values).eq('id', item.id!);
    }
  }

  @override
  Future<void> saveFaqItems(List<FaqContent> items) async {
    if (items.isEmpty) return;
    await _supabase.from('faq_items').insert(items.map(_faqValues).toList());
  }

  @override
  Future<void> deleteFaqItem(String id) async {
    await _supabase.from('faq_items').delete().eq('id', id);
  }

  @override
  Future<void> setFaqActive(String id, bool active) async {
    await _supabase
        .from('faq_items')
        .update({'is_active': active})
        .eq('id', id);
  }

  @override
  Future<void> saveOnboardingSlide(OnboardingSlideContent slide) async {
    final values = <String, Object?>{
      'image_url': slide.imageUrl.trim(),
      'title_ar': slide.titleAr.trim(),
      'title_en': slide.titleEn.trim(),
      'body_ar': slide.bodyAr.trim(),
      'body_en': slide.bodyEn.trim(),
      'sort_order': slide.sortOrder,
      'is_active': slide.isActive,
    };
    final query = _supabase.from('onboarding_slides');
    if (slide.id == null) {
      await query.insert(values);
    } else {
      await query.update(values).eq('id', slide.id!);
    }
  }

  @override
  Future<void> deleteOnboardingSlide(String id) async {
    await _supabase.from('onboarding_slides').delete().eq('id', id);
  }

  @override
  Future<void> setOnboardingActive(String id, bool active) async {
    await _supabase
        .from('onboarding_slides')
        .update({'is_active': active})
        .eq('id', id);
  }

  static LegalDocumentContent _legalFromRow(Map<String, dynamic> row) =>
      LegalDocumentContent(
        id: row['id'] as String,
        slug: row['slug'] as String? ?? '',
        titleAr: row['title_ar'] as String? ?? '',
        titleEn: row['title_en'] as String? ?? '',
        contentAr: row['content_ar'] as String? ?? '',
        contentEn: row['content_en'] as String? ?? '',
        version: row['version'] as String? ?? '1.0',
        isPublished: row['is_published'] == true,
        publishedAt: DateTime.tryParse(row['published_at']?.toString() ?? ''),
        updatedAt: DateTime.tryParse(row['updated_at']?.toString() ?? ''),
      );

  static FaqContent _faqFromRow(Map<String, dynamic> row) => FaqContent(
    id: row['id'] as String,
    category: row['category'] as String? ?? 'general',
    questionAr: row['question_ar'] as String? ?? '',
    questionEn: row['question_en'] as String? ?? '',
    answerAr: row['answer_ar'] as String? ?? '',
    answerEn: row['answer_en'] as String? ?? '',
    sortOrder: (row['sort_order'] as num?)?.toInt() ?? 0,
    isActive: row['is_active'] == true,
    updatedAt: DateTime.tryParse(row['updated_at']?.toString() ?? ''),
  );

  static Map<String, Object?> _faqValues(FaqContent item) => {
    'category': item.category.trim(),
    'question_ar': item.questionAr.trim(),
    'question_en': item.questionEn.trim(),
    'answer_ar': item.answerAr.trim(),
    'answer_en': item.answerEn.trim(),
    'sort_order': item.sortOrder,
    'is_active': item.isActive,
  };

  static OnboardingSlideContent _slideFromRow(Map<String, dynamic> row) =>
      OnboardingSlideContent(
        id: row['id'] as String,
        imageUrl: row['image_url'] as String? ?? '',
        titleAr: row['title_ar'] as String? ?? '',
        titleEn: row['title_en'] as String? ?? '',
        bodyAr: row['body_ar'] as String? ?? '',
        bodyEn: row['body_en'] as String? ?? '',
        sortOrder: (row['sort_order'] as num?)?.toInt() ?? 0,
        isActive: row['is_active'] == true,
      );
}
