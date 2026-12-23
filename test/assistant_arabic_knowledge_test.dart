// The shop's facts, in the customer's language.
//
// The knowledge base used to be English only, so an Arabic question about the
// hours, the delivery or the payment could not find its article and the
// language model had to answer instead. These tests pin the Arabic side.
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/features/assistant/data/assistant_engine.dart';
import 'package:new_coffee/features/assistant/data/assistant_memory.dart';
import 'package:new_coffee/features/assistant/data/assistant_snapshot.dart';
import 'package:new_coffee/features/assistant/data/knowledge/coffee_knowledge.dart';
import 'package:new_coffee/features/assistant/data/knowledge/app_help_knowledge.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';

import 'support/mock_product_repository.dart';

import 'package:new_coffee/features/orders/data/model/order_item_model.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    AppLocale.instance.debugSet(AppLanguage.arabic);
  });

  late AssistantSnapshot snapshot;

  setUpAll(() async {
    snapshot = await AssistantSnapshot.load(
      catalog: const MockProductRepository(),
      activeOrders: () async => const <OrderItemModel>[],
    );
  });

  AssistantAnswer ask(String query) => AssistantEngine.answer(
    query,
    snapshot: snapshot,
    memory: AssistantMemory(replyArabic: true),
    now: DateTime.now(),
  );

  group('business facts without a current shop article', () {
    test('hours are not answered from compiled values', () {
      final answer = ask('امتى بتقفلوا؟');

      expect(answer.sourceId, isNot('faq-hours'));
      expect(answer.text, isNot(contains('9:00')));
      expect(answer.text, isNot(contains('10:00')));
    });

    test('delivery time is not answered from a compiled range', () {
      final answer = ask('بتعملوا توصيل؟');

      expect(answer.sourceId, isNot('faq-delivery'));
      expect(answer.text, isNot(contains('25')));
      expect(answer.text, isNot(contains('45')));
    });

    test('payment methods are not asserted from a compiled list', () {
      final answer = ask('كيف بدفع؟');

      expect(answer.sourceId, isNot('faq-payment'));
      expect(answer.text, isNot(contains('كاش')));
    });

    test('refund policy is not asserted from a compiled answer', () {
      final answer = ask('هل أقدر أسترجع فلوسي؟');

      expect(answer.sourceId, isNot('faq-refund'));
      expect(answer.text, isNot(contains('إعادة تحضير')));
    });

    test('coupon wording does not claim offers are active', () {
      final answer = ask('عندكم عروض؟');

      expect(answer.text, isNot(contains('عروض شغالة')));
      expect(answer.text, isNot(contains('active coupons')));
    });
  });

  group('stable app navigation help', () {
    test('the account page can explain its reset route', () {
      final answer = ask('نسيت كلمة المرور');
      expect(answer.sourceId, 'app-help-account');
      expect(answer.text, contains('تسجيل الدخول'));
    });

    test('support and favorites point to app destinations', () {
      expect(ask('بتكلم حد؟').sourceId, 'app-help-contact');
      expect(ask('ازاي احفظ المفضلة؟').sourceId, 'app-help-favorites');
    });
  });

  group('Arabic drink knowledge', () {
    test('a drink question is answered from the menu knowledge', () {
      final answer = ask('كام كافيين في Shot واحد؟');

      expect(answer.sourceId, 'caffeine-guide');
      expect(answer.text, contains('كافيين'));
    });

    test('what to eat with the coffee is answered from the knowledge', () {
      final answer = ask('ايه احسن حاجة مع القهوة؟');

      expect(answer.sourceId, 'snacks-pairing');
    });

    test(
      'Egyptian, Saudi and simple Arabic phrasings find the same answer',
      () {
        for (final query in [
          'ايه ناكل مع القهوه',
          'وش يناسب القهوه',
          'شو بناكل مع القهوه',
          'what to eat with coffee',
        ]) {
          expect(
            ask(query).sourceId,
            'snacks-pairing',
            reason: 'the knowledge should understand "$query"',
          );
        }
      },
    );
  });

  group('ingredient data not verified by the database', () {
    test('does not claim an ingredient is absent, in Arabic', () {
      final answer = ask('عايز حاجه بالمكسرات');

      expect(answer.sourceId, 'ingredient-info-unavailable');
      expect(
        answer.text,
        contains('مكسرات'),
        reason: 'the ingredient is named in the customer language',
      );
      expect(answer.text, isNot(contains('nuts')));
      expect(answer.text, isNot(contains('ما عندنا')));
    });

    test('a server product description can support a positive match', () {
      final answer = ask('عايز حاجه بالشوكولاتة');

      expect(answer.sourceId, isNot('ingredient-info-unavailable'));
    });
  });

  group('a nut allergen the shop does carry', () {
    // A synthetic backend row with an explicit, verified nut allergen.
    const pistachioMenu = AssistantSnapshot(
      products: [
        ProductModel(
          id: 'p1',
          name: 'Pistachio Latte',
          nameEn: 'Pistachio Latte',
          slug: 'pistachio-latte',
          category: 'Hot Coffee',
          price: 18,
          image: '',
          allergens: ['nuts'],
        ),
      ],
    );

    AssistantAnswer askWithMenu(String query) => AssistantEngine.answer(
      query,
      snapshot: pistachioMenu,
      memory: AssistantMemory(replyArabic: true),
      now: DateTime.now(),
    );

    test('a generic nuts question is not falsely denied', () {
      final answer = askWithMenu('عايز حاجه بالمكسرات');
      expect(answer.products.map((product) => product.id), contains('p1'));
      expect(answer.sourceId, isNot('ingredient-info-unavailable'));
    });

    test('pistachio by name matches the pistachio latte', () {
      final answer = askWithMenu('عايز حاجه بالفستق');
      expect(answer.products.map((product) => product.id), contains('p1'));
      expect(answer.sourceId, isNot('ingredient-info-unavailable'));
    });

    test('an unmatched ingredient is described as unverified', () {
      final answer = askWithMenu('عايز حاجه بالفراولة');
      expect(answer.sourceId, 'ingredient-info-unavailable');
      expect(answer.text, isNot(contains('ما عندنا')));
    });
  });

  group('the knowledge base itself', () {
    test('every article has an Arabic body and Arabic keywords', () {
      final articles = [...appHelpKnowledge, ...coffeeKnowledge];
      for (final article in articles) {
        expect(
          article.bodyAr,
          isNotNull,
          reason: '${article.id} has no Arabic body',
        );
        expect(
          article.keywordsAr,
          isNotEmpty,
          reason: '${article.id} cannot be found by an Arabic question',
        );
        expect(
          article.bodyFor(arabic: true),
          isNot(article.body),
          reason: '${article.id} answers in English for an Arabic customer',
        );
      }
    });

    test('the Arabic bodies have no English left in them', () {
      final articles = [...appHelpKnowledge, ...coffeeKnowledge];
      for (final article in articles) {
        final body = article.bodyAr.replaceAll(RegExp(r'https?://\S+'), '');
        // A stray Latin word reads as broken to a customer. Product and menu
        // names are allowed; ordinary English words are not.
        final latinWords = RegExp(r'[A-Za-z]{3,}')
            .allMatches(body)
            .map((m) => m.group(0)!)
            .toSet();
        final allowed = {
          'Cappuccino',
          'Latte',
          'Iced',
          'Mocha',
          'Cheesecake',
          'Chocolate',
          'Milkshake',
          'Green',
          'Tea',
          'Masala',
          'Espresso',
          'Americano',
          'Shot',
          'French',
          'press',
          // Official regulator names are retained as source citations.
          'FDA',
          'EFSA',
        };
        for (final word in latinWords) {
          expect(
            allowed.contains(word),
            isTrue,
            reason:
                '${article.id} has the English word "$word" in its Arabic body',
          );
        }
      }
    });
  });
}
