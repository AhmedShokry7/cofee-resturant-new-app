import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/search/admin_search_controller.dart';
import 'package:admin_app/features/content/domain/admin_content_record.dart';
import 'package:admin_app/features/content/domain/admin_content_repository.dart';
import 'package:admin_app/features/content/presentation/manager/admin_content_cubit.dart';
import 'package:admin_app/features/content/presentation/manager/admin_content_state.dart';
import 'package:admin_app/features/content/presentation/pages/admin_content_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _MemoryContentRepository implements AdminContentRepository {
  _MemoryContentRepository({bool empty = false}) {
    if (empty) return;
    legalDocuments.add(
      const LegalDocumentContent(
        id: 'legal-1',
        slug: 'privacy_policy',
        titleAr: 'سياسة الخصوصية',
        titleEn: 'Privacy policy',
        contentAr: 'النص العربي',
        contentEn: 'English policy text',
        version: '1.0',
        isPublished: true,
      ),
    );
    faqItems.add(
      const FaqContent(
        id: 'faq-1',
        category: 'general',
        questionAr: 'السؤال الأول',
        questionEn: 'Question one',
        answerAr: 'الإجابة الأولى',
        answerEn: 'First answer',
        sortOrder: 0,
        isActive: true,
      ),
    );
    onboardingSlides.add(
      const OnboardingSlideContent(
        id: 'slide-1',
        imageUrl: 'https://example.test/slide.png',
        titleAr: 'ابدأ',
        titleEn: 'Get started',
        bodyAr: 'الوصف',
        bodyEn: 'Slide description',
        sortOrder: 0,
        isActive: true,
      ),
    );
  }

  final legalDocuments = <LegalDocumentContent>[];
  final faqItems = <FaqContent>[];
  final onboardingSlides = <OnboardingSlideContent>[];

  int _nextId = 1;

  @override
  Future<List<LegalDocumentContent>> loadLegalDocuments() async =>
      List.of(legalDocuments);

  @override
  Future<List<FaqContent>> loadFaqItems() async => List.of(faqItems);

  @override
  Future<List<OnboardingSlideContent>> loadOnboardingSlides() async =>
      List.of(onboardingSlides);

  @override
  Future<void> saveLegalDocument(LegalDocumentContent document) async {
    _save(legalDocuments, document);
  }

  @override
  Future<void> deleteLegalDocument(String id) async {
    legalDocuments.removeWhere((item) => item.id == id);
  }

  @override
  Future<void> setLegalPublished(String id, bool published) async {
    final index = legalDocuments.indexWhere((item) => item.id == id);
    final old = legalDocuments[index];
    legalDocuments[index] = LegalDocumentContent(
      id: id,
      slug: old.slug,
      titleAr: old.titleAr,
      titleEn: old.titleEn,
      contentAr: old.contentAr,
      contentEn: old.contentEn,
      version: old.version,
      isPublished: published,
    );
  }

  @override
  Future<void> saveFaqItem(FaqContent item) async {
    _save(faqItems, item);
  }

  @override
  Future<void> saveFaqItems(List<FaqContent> items) async {
    for (final item in items) {
      _save(faqItems, item);
    }
  }

  @override
  Future<void> deleteFaqItem(String id) async {
    faqItems.removeWhere((item) => item.id == id);
  }

  @override
  Future<void> setFaqActive(String id, bool active) async {
    final index = faqItems.indexWhere((item) => item.id == id);
    final old = faqItems[index];
    faqItems[index] = FaqContent(
      id: id,
      category: old.category,
      questionAr: old.questionAr,
      questionEn: old.questionEn,
      answerAr: old.answerAr,
      answerEn: old.answerEn,
      sortOrder: old.sortOrder,
      isActive: active,
    );
  }

  @override
  Future<void> saveOnboardingSlide(OnboardingSlideContent slide) async {
    _save(onboardingSlides, slide);
  }

  @override
  Future<void> deleteOnboardingSlide(String id) async {
    onboardingSlides.removeWhere((item) => item.id == id);
  }

  @override
  Future<void> setOnboardingActive(String id, bool active) async {
    final index = onboardingSlides.indexWhere((item) => item.id == id);
    final old = onboardingSlides[index];
    onboardingSlides[index] = OnboardingSlideContent(
      id: id,
      imageUrl: old.imageUrl,
      titleAr: old.titleAr,
      titleEn: old.titleEn,
      bodyAr: old.bodyAr,
      bodyEn: old.bodyEn,
      sortOrder: old.sortOrder,
      isActive: active,
    );
  }

  void _save<T extends AdminContentRecord>(List<T> rows, T item) {
    final index = item.id == null
        ? -1
        : rows.indexWhere((row) => row.id == item.id);
    final copy = switch (item) {
      LegalDocumentContent value => LegalDocumentContent(
        id: item.id ?? 'created-${_nextId++}',
        slug: value.slug,
        titleAr: value.titleAr,
        titleEn: value.titleEn,
        contentAr: value.contentAr,
        contentEn: value.contentEn,
        version: value.version,
        isPublished: value.isPublished,
        publishedAt: value.publishedAt,
        updatedAt: value.updatedAt,
      ),
      FaqContent value => FaqContent(
        id: item.id ?? 'created-${_nextId++}',
        category: value.category,
        questionAr: value.questionAr,
        questionEn: value.questionEn,
        answerAr: value.answerAr,
        answerEn: value.answerEn,
        sortOrder: value.sortOrder,
        isActive: value.isActive,
      ),
      OnboardingSlideContent value => OnboardingSlideContent(
        id: item.id ?? 'created-${_nextId++}',
        imageUrl: value.imageUrl,
        titleAr: value.titleAr,
        titleEn: value.titleEn,
        bodyAr: value.bodyAr,
        bodyEn: value.bodyEn,
        sortOrder: value.sortOrder,
        isActive: value.isActive,
      ),
    };
    if (index < 0) {
      rows.add(copy as T);
    } else {
      rows[index] = copy as T;
    }
  }
}

void main() {
  group('Admin content Cubit', () {
    test(
      'loads all sections and applies CRUD and visibility mutations',
      () async {
        final repository = _MemoryContentRepository();
        final cubit = AdminContentCubit(repository: repository);
        addTearDown(cubit.close);

        await cubit.load();
        expect(cubit.state.status, AdminContentStatus.ready);
        expect(cubit.state.legalDocuments, hasLength(1));
        expect(cubit.state.faqItems, hasLength(1));
        expect(cubit.state.onboardingSlides, hasLength(1));

        final saved = await cubit.saveFaqItem(
          const FaqContent(
            category: 'delivery',
            questionAr: 'سؤال التوصيل',
            questionEn: 'Delivery question',
            answerAr: 'إجابة التوصيل',
            answerEn: 'Delivery answer',
            sortOrder: 1,
            isActive: true,
          ),
        );
        expect(saved, isTrue);
        expect(cubit.state.faqItems, hasLength(2));

        expect(await cubit.setFaqActive('faq-1', false), isTrue);
        expect(
          cubit.state.faqItems
              .singleWhere((item) => item.id == 'faq-1')
              .isActive,
          isFalse,
        );
        expect(await cubit.deleteFaqItem('faq-1'), isTrue);
        expect(cubit.state.faqItems, hasLength(1));

        expect(await cubit.setLegalPublished('legal-1', false), isTrue);
        expect(cubit.state.legalDocuments.single.isPublished, isFalse);
        expect(await cubit.setOnboardingActive('slide-1', false), isTrue);
        expect(cubit.state.onboardingSlides.single.isActive, isFalse);
      },
    );
  });

  group('Admin content page', () {
    testWidgets('creates a bilingual FAQ and respects the search query', (
      tester,
    ) async {
      final repository = _MemoryContentRepository();
      final cubit = AdminContentCubit(repository: repository);
      final search = AdminSearchController();
      addTearDown(cubit.close);
      addTearDown(search.dispose);
      await cubit.load();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AdminContentPage(
              searchController: search,
              canManage: true,
              cubit: cubit,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('content-section-faq')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('content-add')));
      await tester.pumpAndSettle();

      Future<void> enter(String key, String value) async {
        final field = find.byKey(ValueKey('content-field-$key'));
        await tester.ensureVisible(field);
        await tester.enterText(field, value);
        await tester.pump();
      }

      await enter('question_ar', 'سؤال جديد');
      await enter('question_en', 'New question');
      await enter('answer_ar', 'إجابة جديدة');
      await enter('answer_en', 'New answer');
      await tester.ensureVisible(
        find.byKey(const ValueKey('content-editor-save')),
      );
      await tester.tap(find.byKey(const ValueKey('content-editor-save')));
      await tester.pumpAndSettle();

      expect(repository.faqItems, hasLength(2));
      expect(find.text('New question'), findsOneWidget);
      search.update('not found');
      await tester.pumpAndSettle();
      expect(find.text('No matching content.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('hides mutation controls when the route is read-only', (
      tester,
    ) async {
      final cubit = AdminContentCubit(repository: _MemoryContentRepository());
      final search = AdminSearchController();
      addTearDown(cubit.close);
      addTearDown(search.dispose);
      await cubit.load();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AdminContentPage(
              searchController: search,
              canManage: false,
              cubit: cubit,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('content-add')), findsNothing);
      expect(find.byTooltip('Edit'), findsNothing);
      expect(find.byTooltip('Delete'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('shows and publishes the Customer starter content', (
      tester,
    ) async {
      final repository = _MemoryContentRepository(empty: true);
      final cubit = AdminContentCubit(repository: repository);
      final search = AdminSearchController();
      var openedVisualEditor = false;
      addTearDown(cubit.close);
      addTearDown(search.dispose);
      await cubit.load();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AdminContentPage(
              searchController: search,
              canManage: true,
              cubit: cubit,
              onOpenVisualEditor: () => openedVisualEditor = true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Privacy policy'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('content-publish-starter')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('content-publish-starter')));
      await tester.pumpAndSettle();
      expect(repository.legalDocuments, hasLength(1));
      expect(cubit.state.usesStarterLegalDocument, isFalse);

      await tester.tap(find.byKey(const ValueKey('content-section-faq')));
      await tester.pumpAndSettle();
      expect(find.text('How do I reserve a table or space?'), findsOneWidget);
      expect(find.text('How can I follow my order?'), findsOneWidget);
      expect(repository.faqItems, isEmpty);
      expect(find.byTooltip(S.edit), findsNothing);
      expect(find.byTooltip(S.delete), findsNothing);
      expect(find.byType(Switch), findsNothing);

      await tester.tap(find.byKey(const ValueKey('content-publish-starter')));
      await tester.pumpAndSettle();
      expect(repository.faqItems, hasLength(5));
      expect(cubit.state.usesStarterFaqItems, isFalse);
      expect(
        find.byKey(const ValueKey('content-publish-starter')),
        findsNothing,
      );

      await tester.tap(
        find.byKey(const ValueKey('content-section-onboardingSlide')),
      );
      await tester.pumpAndSettle();
      expect(
        find.text(S.contentOnboardingManagedByVisualEditor),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const ValueKey('content-open-visual-editor')),
      );
      expect(openedVisualEditor, isTrue);
      expect(tester.takeException(), isNull);
    });
  });
}
