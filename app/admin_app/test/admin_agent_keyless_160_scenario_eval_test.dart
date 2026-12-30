import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/features/admin_assistant/data/admin_assistant_offline_responder.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const lanes = <String, Map<AdminAssistantOfflineIntent, List<String>>>{
    'Arabic': {
      AdminAssistantOfflineIntent.greeting: [
        'السلام عليكم', 'مرحبا يا مساعد', 'صباح الخير', 'مساء الخير', 'أهلا بك',
      ],
      AdminAssistantOfflineIntent.thanks: [
        'شكرا لك', 'شكرا على المساعدة', 'شكرا جزيلا', 'تسلم يدك', 'مشكور',
      ],
      AdminAssistantOfflineIntent.compareDrinks: [
        'قارن بين اللاتيه والكابتشينو', 'ما الفرق بين موكا ولاتيه',
        'قارن بين الاسبريسو والامريكانو', 'قارن بين V60 والكولد برو',
        'ما الفرق بين أرابيكا وروبوستا',
      ],
      AdminAssistantOfflineIntent.productCopy: [
        'اكتب وصفا لمنتج جديد', 'اكتب وصفا جذابا للاتيه', 'اعمل إعلان للكابتشينو',
        'اكتب كابشن لموكا كراميل', 'صيغ وصف منتج بحليب الشوفان',
      ],
      AdminAssistantOfflineIntent.recommendation: [
        'رشح لي مشروب بارد', 'بماذا تنصحني من القهوة؟', 'رشح لي قهوة قوية',
        'اقترح لي مشروبا', 'أبغى شيء حلو',
      ],
      AdminAssistantOfflineIntent.liveBusinessData: [
        'كم مبيعات اليوم؟', 'ما إيرادات الشهر', 'اعرض الطلبات النشطة',
        'ما المنتجات الأعلى مبيعا', 'ما المواد منخفضة المخزون؟',
      ],
      AdminAssistantOfflineIntent.cafeKnowledge: [
        'ما معنى أرابيكا؟', 'كيف تختلف القهوة المختصة؟', 'اشرح طريقة V60',
        'ما هو الكولد برو؟', 'ما هو التحميص المتوسط؟',
      ],
      AdminAssistantOfflineIntent.clarify: [
        'ساعدني في شيء', 'أريد معرفة بعض المعلومات', 'ممكن توضح لي هذا الأمر',
        'لدي سؤال عام', 'ما الذي يمكنك فعله؟',
      ],
    },
    'Egyptian Arabic': {
      AdminAssistantOfflineIntent.greeting: [
        'ازيك يا مساعد', 'ازيك', 'صباح الفل', 'مساء الفل', 'اهلا بيك',
      ],
      AdminAssistantOfflineIntent.thanks: [
        'شكرا يا فندم', 'متشكر جدا', 'تسلم ايدك', 'شكرا على المساعدة', 'مشكور',
      ],
      AdminAssistantOfflineIntent.compareDrinks: [
        'ايه الفرق بين اللاتيه والكابتشينو؟', 'قارن بين موكا ولاتيه',
        'اللاتيه والكابتشينو مين احسن', 'ايه الفرق بين v60 وكولد برو',
        'قارن طعم الاسبريسو والامريكانو',
      ],
      AdminAssistantOfflineIntent.productCopy: [
        'اكتب وصف جذاب لمنتج جديد', 'اكتبلي وصف للاتيه', 'اعمل اعلان للكابتشينو',
        'محتاج كابشن لموكا كراميل', 'صيغ وصف منتج بحليب الشوفان',
      ],
      AdminAssistantOfflineIntent.recommendation: [
        'رشحلي حاجة ساقعة', 'تنصحني بمشروب قهوة قوي؟', 'عايز حاجة تصحصحني',
        'رشحلي مشروب حلو', 'اقترح عليا مشروب',
      ],
      AdminAssistantOfflineIntent.liveBusinessData: [
        'كم مبيعات النهاردة؟', 'ايه ايرادات الشهر', 'كم طلب عندنا النهاردة',
        'ايه اكتر منتجات مبيعا الاسبوع ده', 'ايه المواد الخام اللي قربت تخلص',
      ],
      AdminAssistantOfflineIntent.cafeKnowledge: [
        'يعني ايه ارابيكا؟', 'اشرحلي الكولد برو', 'ايه طريقة v60',
        'ما هو التحميص المتوسط؟', 'القهوة المختصة يعني ايه؟',
      ],
      AdminAssistantOfflineIntent.clarify: [
        'محتاج مساعدة في موضوع', 'عايز اعرف شوية معلومات', 'ممكن توضحلي ده',
        'عندي سؤال عام', 'محتاج مساعدة في موضوع',
      ],
    },
    'Saudi Arabic': {
      AdminAssistantOfflineIntent.greeting: [
        'هلا والله', 'يا هلا فيك', 'صباح النور', 'مساء النور', 'شلونك يا مساعد',
      ],
      AdminAssistantOfflineIntent.thanks: [
        'مشكور يا غالي', 'مشكور', 'شكرا على المساعدة', 'ما قصرت', 'شكرا لك',
      ],
      AdminAssistantOfflineIntent.compareDrinks: [
        'وش الفرق بين اللاتيه والكابتشينو', 'قارن بين موكا ولاتيه',
        'ايهم اقوى الاسبريسو ولا الامريكانو', 'وش الفرق بين v60 والكولد برو',
        'قارن ارابيكا وروبوستا',
      ],
      AdminAssistantOfflineIntent.productCopy: [
        'اكتب وصف لمنتج جديد', 'اكتب وصف للاتيه', 'اعمل اعلان للكابتشينو',
        'اكتب كابشن لموكا كراميل', 'اكتب وصف منتج بحليب الشوفان',
      ],
      AdminAssistantOfflineIntent.recommendation: [
        'وش تنصحني بمشروب بارد', 'ابغى شي بارد', 'ابغى شي حلو',
        'وش تنصحني بشي', 'رشح لي قهوة جديدة',
      ],
      AdminAssistantOfflineIntent.liveBusinessData: [
        'كم مبيعات اليوم؟', 'وش إيرادات الشهر', 'اعرض الطلبات النشطة',
        'ما هي المنتجات الأعلى مبيعا', 'وش المواد الناقصة بالمخزون؟',
      ],
      AdminAssistantOfflineIntent.cafeKnowledge: [
        'وش معنى ارابيكا؟', 'اشرح طريقة الكولد برو', 'كيف اسوي v60',
        'كيف يتم تحميص القهوة؟', 'ما معنى القهوة المختصة؟',
      ],
      AdminAssistantOfflineIntent.clarify: [
        'ساعدني في موضوع', 'أبي أعرف بعض المعلومات', 'ممكن توضح لي هذا',
        'عندي استفسار عام', 'وش تقدر تسوي؟',
      ],
    },
    'English': {
      AdminAssistantOfflineIntent.greeting: [
        'hello there', 'hi assistant', 'good morning', 'good evening', 'how are you',
      ],
      AdminAssistantOfflineIntent.thanks: [
        'thanks a lot', 'thank you for helping', 'thank you', 'thanks', 'you are helpful, thanks',
      ],
      AdminAssistantOfflineIntent.compareDrinks: [
        'compare latte and cappuccino', 'what is the difference between mocha and latte',
        'which is stronger, espresso or americano', 'compare v60 and cold brew',
        'compare arabica with robusta',
      ],
      AdminAssistantOfflineIntent.productCopy: [
        'write a product description', 'write product copy for a new drink',
        'create a latte caption', 'create a caption for cappuccino', 'write a description for caramel mocha',
      ],
      AdminAssistantOfflineIntent.recommendation: [
        'recommend a cold drink', 'what strong coffee do you suggest', 'recommend something sweet',
        'what drink should I try', 'suggest something new',
      ],
      AdminAssistantOfflineIntent.liveBusinessData: [
        'how much did we sell today', 'show monthly revenue', 'how many active orders',
        'what are the top selling products', 'list low stock materials',
      ],
      AdminAssistantOfflineIntent.cafeKnowledge: [
        'what does arabica mean', 'explain cold brew', 'how is v60 prepared',
        'what is a medium roast', 'explain specialty coffee',
      ],
      AdminAssistantOfflineIntent.clarify: [
        'help me with something', 'I need some information', 'could you clarify this',
        'I have a general question', 'what can you do for me',
      ],
    },
  };

  test('160 independent Admin prompts classify in four language lanes', () {
    AppLocale.instance.debugSet(AppLanguage.arabic);
    var total = 0;
    for (final lane in lanes.entries) {
      var laneTotal = 0;
      for (final intent in lane.value.entries) {
        for (final query in intent.value) {
          expect(
            AdminAssistantOfflineResponder.understand(query).intent,
            intent.key,
            reason: '${lane.key}: $query',
          );
          total++;
          laneTotal++;
        }
      }
      // ignore: avoid_print
      print('admin_eval ${lane.key}: $laneTotal/$laneTotal');
    }
    expect(total, 160);
    // ignore: avoid_print
    print('admin_eval total: $total/$total');
  });
}
