import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/features/assistant/data/assistant_intents.dart';

void main() {
  const lanes = <String, Map<AssistantIntent, List<String>>>{
    'Arabic': {
      AssistantIntent.greeting: [
        'مرحبا', 'السلام عليكم', 'صباح الخير', 'مساء الخير',
        'أهلا', 'ممكن توضحلي', 'ساعدني لو سمحت', 'كيفك',
      ],
      AssistantIntent.suggestDrink: [
        'اقترح مشروب', 'رشح لي قهوة', 'أفضل مشروب عندكم', 'أريد أجرب حاجة جديدة',
        'شو عندكم اليوم', 'فاجئني بمشروب', 'أبغى شيء بارد', 'أفضل مشروب عندكم',
      ],
      AssistantIntent.orderStatus: [
        'أين طلبي', 'الطلب فين', 'تتبع الطلب', 'هل وصل طلبي',
        'هل الطلب جاهز', 'وين الطلب', 'طلبي السابق', 'هل تم توصيل طلبي؟',
      ],
      AssistantIntent.showCoupons: [
        'هل يوجد كوبون', 'أرني العروض', 'كود خصم', 'هل عندكم تخفيض؟',
        'ما هي العروض المتاحة', 'أحتاج خصم', 'هل يوجد برومو', 'عروضكم اليوم؟',
      ],
      AssistantIntent.memory: [
        'ايه اللي فاكره عني', 'اعرض ذاكرتي', 'اوريني ذاكرتي', 'صفحة الذاكرة',
        'امسح ذاكرتي', 'احذف ذاكرتي', 'اللي فاكره عني', 'انسى كل حاجة عني',
      ],
    },
    'Egyptian Arabic': {
      AssistantIntent.greeting: [
        'ازيك يا مساعد', 'عامل ايه', 'صباح الفل', 'مساء الفل',
        'اهلا بيك', 'محتاج مساعدة', 'ساعدني لو سمحت', 'اخبارك ايه',
      ],
      AssistantIntent.suggestDrink: [
        'رشحلي حاجة', 'اقترح عليا مشروب', 'عايز اشرب ايه', 'عاوز حاجة ساقعة',
        'عايز قهوة قوية', 'عايز اجرب حاجة جديدة', 'تشرب ايه مكاني', 'عايز حاجة حلوة',
      ],
      AssistantIntent.orderStatus: [
        'الاوردر فين', 'طلبي اتعمل ولا لسه', 'الاوردر وصل', 'هو الاوردر جاهز',
        'طلبي بيتحضر', 'فين طلبي', 'طلبت امبارح وصل؟', 'لسه الطلب متجهز؟',
      ],
      AssistantIntent.showCoupons: [
        'في خصم', 'عندكم عروض', 'فيه كوبونات', 'السعر كام',
        'عايز كود خصم', 'ايه العروض', 'في تخفيضات النهاردة', 'في برومو؟',
      ],
      AssistantIntent.memory: [
        'ايه اللي فاكره عني', 'اعرض ذاكرتي', 'اوريني ذاكرتي', 'صفحة الذاكرة',
        'امسح ذاكرتي', 'احذف ذاكرتي', 'اللي فاكره عني', 'انسى كل حاجة عني',
      ],
    },
    'Saudi Arabic': {
      AssistantIntent.greeting: [
        'هلا والله', 'يا هلا فيك', 'صباح النور', 'مساء النور',
        'شلونك', 'شحالك', 'الله يحييك', 'هلا بالمساعد',
      ],
      AssistantIntent.suggestDrink: [
        'وش تنصحني', 'وش احسن شي', 'ابي قهوة قوية', 'ابغى شي بارد',
        'ودي اجرب مشروب جديد', 'وش متوفر عندكم', 'ابي شي حلو', 'رشح لي مشروب',
      ],
      AssistantIntent.orderStatus: [
        'وين طلبي', 'طلبي وصل', 'جهز طلبي', 'وين الطلب',
        'عندي طلبية وينها', 'تتبع طلبي', 'هل طلبي جاهز', 'الطلب السابق وصل؟',
      ],
      AssistantIntent.showCoupons: [
        'في خصم', 'كود خصم', 'عروضكم', 'بكم السعر',
        'وش العروض المتاحة', 'عندكم كوبون', 'فيه تخفيض', 'كم سعره مع العرض؟',
      ],
      AssistantIntent.memory: [
        'ايه اللي تعرفه عني', 'اعرض ذاكرتي', 'اوريني ذاكرتي', 'صفحة الذاكرة',
        'امسح ذاكرتي', 'احذف ذاكرتي', 'ايه اللي فاكره عني', 'انسى كل حاجة عني',
      ],
    },
    'English': {
      AssistantIntent.greeting: [
        'hello there', 'hi', 'good morning', 'good evening',
        'hey assistant', 'how are you', 'help me please', 'whats up',
      ],
      AssistantIntent.suggestDrink: [
        'recommend a drink', 'what should I try', 'suggest a coffee', 'something cold please',
        'I want a strong coffee', 'surprise me with a drink', 'suggest a popular drink', 'something sweet to drink',
      ],
      AssistantIntent.orderStatus: [
        'where is my order', 'track my order', 'what is my order status', 'has my order arrived',
        'is my order ready', 'is my order being prepared', 'check my previous order', 'did my package arrive',
      ],
      AssistantIntent.showCoupons: [
        'show me coupons', 'any discounts', 'what offers are available', 'promo code please',
        'do you have a deal', 'is there a sale', 'show current offers', 'can I get a discount',
      ],
      AssistantIntent.memory: [
        'what do you remember about me', 'show my memory', 'delete my memory', 'forget everything about me',
        'what do you know about me', 'open my memory settings', 'erase my memory', 'what are my memory settings',
      ],
    },
  };

  test('160 independent customer prompts classify in four language lanes', () {
    var total = 0;
    for (final lane in lanes.entries) {
      var laneTotal = 0;
      for (final intent in lane.value.entries) {
        for (final query in intent.value) {
          expect(
            detectIntent(query),
            intent.key,
            reason: '${lane.key}: $query',
          );
          total++;
          laneTotal++;
        }
      }
      // ignore: avoid_print
      print('customer_eval ${lane.key}: $laneTotal/$laneTotal');
    }
    expect(total, 160);
    // ignore: avoid_print
    print('customer_eval total: $total/$total');
  });
}
