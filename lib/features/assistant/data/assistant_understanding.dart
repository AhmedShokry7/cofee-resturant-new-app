import 'package:new_coffee/features/assistant/data/assistant_engine.dart';
import 'package:new_coffee/features/assistant/data/assistant_intents.dart';
import 'package:new_coffee/features/assistant/data/assistant_language.dart';
import 'package:new_coffee/features/assistant/data/assistant_memory.dart';
import 'package:new_coffee/features/assistant/data/assistant_order.dart';
import 'package:new_coffee/features/assistant/data/assistant_phrases.dart';
import 'package:new_coffee/features/assistant/data/assistant_snapshot.dart';

/// Who is allowed to answer one sentence.
enum AnswerOwner {
  /// Live app data answers it: the menu, the cart, this customer's own orders.
  liveData,

  /// A fact the shop wrote down answers it: the hours, delivery, payment, what
  /// a drink is made of.
  shopKnowledge,

  /// Nothing local is sure enough. The language model reads the sentence, and
  /// the offline engine stays as the fallback for when it cannot be reached.
  languageModel,
}

/// What the sentence is about, matched from its own words.
///
/// The keyword scorer the offline engine answers with picked the wrong subject
/// for most of the thirty measured customer sentences: "الطلب اللي عملته امبارح
/// وصل ولا لاء" (order status) scored a drink suggestion, "الموكا بكام" (a
/// price) scored the coupon page, "ممكن طلبين لاتيه واحد سادة والتاني نيس" (an
/// order) scored order status and was answered with "لسه معندكش طلبات". The
/// subject cannot come from the winning intent, then: it is matched against the
/// sentence, and the intent stays as one signal among them.
enum SentenceSubject {
  /// Something only the app knows: this customer's order or its delivery.
  ownOrder,

  /// The basket on the screen.
  cart,

  /// An ingredient/allergen question. Missing catalogue labels are treated as
  /// unverified; the app must not infer that the ingredient is absent.
  ingredient,

  /// A product that is on the menu.
  menuItem,

  /// A fact the shop wrote down: the hours, delivery, payment, refunds.
  shopFact,

  /// Stable directions to customer screens, such as My Orders or Help.
  appHelp,

  /// A request the menu can be searched for.
  recommendation,

  /// Nothing above matched: the customer asked about something the app holds no
  /// record of, or in words it cannot place.
  none,
}

/// Reads a sentence before anyone answers it.
///
/// The offline engine answers by scoring keywords against an intent table, and
/// it always found *some* intent, so it always answered with confidence:
/// measured on thirty real customer sentences, twenty-eight were answered
/// locally and two reached the language model — which is how "عايز اشترك في
/// الاشتراك الشهري" and "ايه احسن حاجة للاولاد الصغار؟" both came back as the
/// default three-drink list. This layer owns the one question the engine cannot
/// answer about itself: does the app actually hold the data this sentence asks
/// about?
class AssistantUnderstanding {
  const AssistantUnderstanding({
    required this.intent,
    required this.subject,
    required this.owner,
    required this.reason,
    required this.knowledgeScore,
    required this.mentionsMenuItem,
    required this.safeToLearn,
    this.deviceIntent,
  });

  /// Intents answered by the shape of the conversation, not by data.
  static const Set<AssistantIntent> discourse = {
    AssistantIntent.greeting,
    AssistantIntent.thanks,
    AssistantIntent.farewell,
    AssistantIntent.affirm,
    AssistantIntent.deny,
    AssistantIntent.selectOrdinal,
    AssistantIntent.memory,
  };

  /// Words that point at this customer's own order.
  ///
  /// Whole-word matching keeps "توصل" (does delivery reach) out of "وصل" (did
  /// mine arrive), so the delivery-zone question stays a shop fact and only a
  /// question about an order that exists becomes live data.
  static const List<String> ownOrderWords = [
    'وصل',
    'اتأخر',
    'تأخر',
    'طلبي',
    'طلبته',
    'مشيت',
    'اتجهز',
    // Saudi / Egyptian ways of asking about one's own order.
    'اوردرى',
    'طلبيه',
    'طلبيتي',
    'فينه',
    'وينه',
    'اتشحن',
    'الشحنه',
    'اتسلم',
    'استلمتها',
    'خرج للتوصيل',
    'في الطريق',
    'my order',
    'delivered',
    'arrived',
    'tracking',
    'out for delivery',
  ];

  /// Words that ask whether something is allowed, or when and where. They turn
  /// a verb like "اطلب" into a question about the rules instead of an order.
  static const List<String> interrogativeWords = [
    'مقدر',
    'اقدر',
    'ينفع',
    'يمدي',
    'هل',
    'ازاي',
    'ازاى',
    'اين',
    'فين',
    'امتى',
    'متى',
    'كيف',
    'ليه',
    // Gulf / Egyptian question words.
    'وين',
    'ليش',
    'وشلون',
    'why',
    'when',
    'where',
    'how',
    'can',
  ];

  /// Words that ask the assistant to search the menu for the customer.
  static const List<String> recommendationWords = [
    'اقترح',
    'اقتراح',
    'رشح',
    'ترشيح',
    'نصح',
    'اجرب',
    // Dialect recommendation verbs. "تنصحني" and "تنصحني" put the verb
    // behind a prefix, so the bare stems never matched as whole words.
    'نصحني',
    'انصحني',
    'تنصحني',
    'تنصحني',
    'تنصحلي',
    'رشحلي',
    'اقترحلي',
    'suggest',
    'recommend',
  ];

  /// A limit about the customer's own body or household: a child, a pregnancy,
  /// diabetes, a caffeine intolerance.
  ///
  /// "عايز حاجة تفتح المخ" and "عايز احسن قهوه" both ask the menu to be
  /// searched, but only one of them can be answered by the menu. Sorting the
  /// shop's drinks says nothing about whether a three-year-old should have
  /// espresso, and the default three-drink list was exactly what came back.
  static const List<String> customerLimits = [
    'اولاد',
    'اطفال',
    'طفل',
    'عيال',
    'صغار',
    'رضيع',
    'حامل',
    'كافيين',
    'كافاين',
    'منشط',
    'سكري',
    'ضغط',
    'قلب',
    'حساسية',
    'حساس',
    'دايت',
    'ديت',
    'كيتو',
    'رجيم',
    'kids',
    'child',
    'pregnant',
    'allergic',
  ];

  /// Programmes the assistant is given no data for.
  ///
  /// These are the two domains the customer asks about most and the assistant
  /// cannot answer in any owner's voice: it holds no subscription record and no
  /// loyalty balance, and the only destinations it can open are the coupon page,
  /// the orders, the checkout and its own memory. The sentence still reaches the
  /// language model, which can at least say where in the app to look.
  static const List<String> outOfScopeWords = [
    'اشتراك',
    'اشتراكات',
    'باقة',
    'نقاط',
    'نقاطي',
    'نقاطك',
    'نقطتي',
    'رصيد',
    'رصيدي',
    'الولاء',
    'محفظه',
    'المحفظه',
    'كاش باك',
    'subscription',
    'points',
    'wallet',
    'loyalty',
  ];

  /// Query terms that identify a shop fact without asserting its answer.
  /// The answer must come from a current server article or be marked unknown.
  static const List<String> shopFactWords = [
    'hours',
    'opening time',
    'closing time',
    'open',
    'close',
    'مواعيد العمل',
    'ساعات العمل',
    'مفتوح',
    'بتفتحوا',
    'تفتحوا',
    'بتقفلوا',
    'تقفلوا',
    'delivery time',
    'how long delivery',
    'delivery zone',
    'delivery fee',
    'delivery fees',
    'shipping fee',
    'deliver to',
    'delivery',
    'توصيل',
    'دليفري',
    'منطقة التوصيل',
    'رسوم التوصيل',
    'تكلفة التوصيل',
    'بتوصل',
    'توصل',
    'بياخد وقت',
    'كم وقت',
    'كم يستغرق',
    'payment method',
    'payment methods',
    'payment options',
    'cash on delivery',
    'cash payment',
    'do you accept cash',
    'do you take cash',
    'accept cash',
    'accept cards',
    'pay cash',
    'pay with cash',
    'pay by card',
    'cash',
    'card',
    'cards',
    'apple pay',
    'google pay',
    'visa',
    'mastercard',
    'كيف ادفع',
    'كيف بدفع',
    'وسيلة الدفع',
    'طرق الدفع',
    'الدفع عند الاستلام',
    'كاش',
    'هل بتقبلوا كاش',
    'تقبلون كاش',
    'هل تقبلوا كاش',
    'استرجاع',
    'استرجع',
    'استرداد',
    'refund',
    'return policy',
    'refund policy',
    'refund my money',
    'service fee',
    'minimum order',
    'رسوم الخدمة',
    'الحد الادنى للطلب',
    'هتردوا امتى',
    'متى تردون',
    'وقت رد الدعم',
    'response time',
    'when will support reply',
    'price',
    'prices',
    'cost',
    'how much are drinks',
    'اسعار',
    'الاسعار',
    'بكام',
  ];

  /// Words about the app itself rather than what it sells. The screen is not
  /// something the menu can be searched for, and the assistant has no idea what
  /// the customer is looking at.
  ///
  /// Only forms of three letters or more: whole-word matching ignores a
  /// two-letter entry, and "زر" is how the customer says it. The phrase list
  /// below carries that case.
  static const List<String> aboutTheAppWords = [
    'الزر',
    'ازرار',
    'شاشة',
    'الشاشة',
    'تطبيق',
    'التطبيق',
    'اضغط',
    'الواجهه',
    'السطر',
    'button',
    'screen',
    'app',
  ];

  /// The customer says they cannot find or cannot do something. This is a
  /// complaint about the screen in front of them, and the answer is never a
  /// drink list.
  static const List<String> stuckOnAppPhrases = [
    'مش لاقي',
    'ما لقيت',
    'مش قادر',
    'مش شايف',
    'مش ظاهر',
    // Saudi / Egyptian "I cannot find it".
    'مالقيتش',
    'مش موجود',
    'ما حصلت',
    'ما حصلته',
    'ما يبين لي',
    'ما يظهر لي',
    'ماقدر',
    'can\'t find',
    'cannot find',
  ];

  /// Questions about the origin, history, or preparation of a named drink are
  /// informational even though the drink is also a menu item. Without this
  /// distinction, the order parser's default quantity of one turns a question
  /// such as "who invented espresso?" into a fabricated order draft.
  static const List<String> generalInformationPhrases = [
    'مين اخترع',
    'من اخترع',
    'من هو',
    'من هي',
    'تاريخ',
    'اصل',
    'معنى',
    'اشرح',
    'علمني',
    'طريقة عمل',
    'طريقة تحضير',
    'كيف اعمل',
    'كيف اسوي',
    'ازاي اعمل',
    'ازاي اسوي',
    'في البيت',
    'who invented',
    'who created',
    'history of',
    'origin of',
    'how to make',
    'recipe',
    'at home',
  ];

  final AssistantIntent intent;
  final SentenceSubject subject;
  final AnswerOwner owner;

  /// The template the offline engine must answer with, or null to keep the one
  /// its keyword scorer picked.
  ///
  /// Routing the sentence was only half the complaint: the scorer picks the
  /// template, and it reads a tie as a drink suggestion. Measured on the same
  /// thirty sentences, "الطلب اللي عملته امبارح وصل ولا لاء" scored
  /// suggestDrink and orderStatus at the same strength and was answered with
  /// "دي ترشيحاتي ليك دلوقتي: Cappuccino, Iced Latte, Cheesecake", and
  /// "ممكن طلبين لاتيه واحد سادة والتاني نيس" — two drinks, spelled out — was
  /// answered with "لسه معندكش طلبات". The subject is read from the sentence's
  /// own words, so where the subject is something the app holds, the subject
  /// chooses the answer.
  final AssistantIntent? deviceIntent;

  /// Why this owner won — the string the tests and the escalated-question log
  /// read, so a wrong decision traces back to one rule.
  final String reason;
  final double knowledgeScore;
  final bool mentionsMenuItem;

  /// Whether the answer may join the shared cache every other customer reads.
  ///
  /// The shape of the question decides, not who answered it: an answer about a
  /// price, an order or a payment is true for one customer and stale or wrong
  /// for the next, and none of them belong in a cache keyed by question text.
  /// Everything the language model is asked is a question the app could not
  /// ground, so it is exactly what the cache is for.
  final bool safeToLearn;

  bool get wantsLanguageModel => owner == AnswerOwner.languageModel;

  /// Whether a remote model adds value after the local engine has answered.
  /// A reviewed article is enough evidence for stable knowledge; changing
  /// business facts and ungrounded questions still use the server path.
  bool shouldUseExternalModel({
    required AssistantAnswer answer,
    required String query,
    required bool modelAvailable,
    required bool sensitiveAction,
  }) {
    if (!modelAvailable || sensitiveAction) return false;
    return (wantsLanguageModel && !answer.isGroundedKnowledge) ||
        (subject == SentenceSubject.shopFact &&
            knowledgeScore < AssistantEngine.factFloor &&
            !answer.isGroundedKnowledge) ||
        (subject == SentenceSubject.menuItem &&
            !AssistantEngine.asksPrice(query) && !answer.isGroundedKnowledge) ||
        (subject == SentenceSubject.recommendation &&
            !answer.isGroundedKnowledge);
  }

  static AssistantUnderstanding analyse(
    String query, {
    required AssistantSnapshot snapshot,
    required AssistantMemory memory,
    bool? arabic,
  }) => AssistantSnapshot.run(
    snapshot,
    () => _analyse(
      query,
      memory: memory,
      arabic: arabic ?? AssistantEngine.arabicReplyFor(query),
    ),
  );

  static AssistantUnderstanding _analyse(
    String query, {
    required AssistantMemory memory,
    required bool arabic,
  }) {
    final normalized = normalizeText(query);
    final ranked = scoreIntents(normalized, tokenize(query)).entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final intent = ranked.isEmpty || ranked.first.value == 0
        ? AssistantIntent.unknown
        : ranked.first.key;
    final asksByQuestionForm =
        mentionsWord(query, interrogativeWords) ||
        RegExp(r'[?؟]').hasMatch(query);

    final mentioned = AssistantEngine.mentionedProducts(query);
    final namesMenuItem = mentioned.wanted.isNotEmpty;
    final fact = AssistantEngine.factMatch(query, memory, arabic: arabic);
    final appHelp = fact?.article.topic == 'app-help';
    // The menu is the only authority for "what should I have", and the app is
    // the only place that can put the drinks on screen to tap. A sentence is
    // still a menu question only while it is really about the menu: a limit
    // about the customer's body, a question about the app's own screen, a rule
    // question and a programme the assistant has no record of are each answered
    // by something else.
    final asksAboutMenu =
        intent == AssistantIntent.suggestDrink &&
        !mentionsWord(query, customerLimits) &&
        !mentionsWord(query, interrogativeWords) &&
        !mentionsWord(query, aboutTheAppWords) &&
        !mentionsWord(query, outOfScopeWords) &&
        !mentionsFragment(query, stuckOnAppPhrases);
    final subject = _subjectOf(
      query,
      intent: intent,
      namesMenuItem: namesMenuItem,
      ingredientInformationUnverified:
          AssistantEngine.ingredientInformationIsUnverified(query),
      mentionsCategory: mentioned.categories.isNotEmpty,
      matchesFact: fact != null,
      matchesAppHelp: appHelp,
      asksShopFact:
          mentionsWord(query, shopFactWords) &&
          !(namesMenuItem && AssistantEngine.asksPrice(query)) &&
          (!(intent == AssistantIntent.payNow ||
                  intent == AssistantIntent.payCash) ||
              asksByQuestionForm),
      asksAboutMenu: asksAboutMenu,
    );

    final deviceIntent = switch (subject) {
      SentenceSubject.ownOrder => AssistantIntent.orderStatus,
      SentenceSubject.menuItem =>
        AssistantEngine.asksPrice(query) || !namesAnOrder(query)
            ? null
            : AssistantIntent.placeOrder,
      SentenceSubject.recommendation => AssistantIntent.suggestDrink,
      _ => null,
    };

    AssistantUnderstanding decide(AnswerOwner owner, String reason) {
      return AssistantUnderstanding(
        intent: intent,
        subject: subject,
        owner: owner,
        reason: reason,
        knowledgeScore: fact?.score ?? 0,
        mentionsMenuItem: namesMenuItem,
        deviceIntent: deviceIntent,
        safeToLearn:
            // Shared answers have no link to the catalogue/article version
            // they were based on. Never reuse them for a fact that can change
            // in the shop; those answers must use this turn's live data.
            subject == SentenceSubject.none &&
            !AssistantEngine.isPerishableQuestion(query) &&
            !isWeatherQuestion(query) &&
            !isHealthQuestion(query),
      );
    }

    if (normalized.isEmpty) {
      return decide(AnswerOwner.languageModel, 'empty');
    }
    // Small talk is answered in the app's own voice; the model would only
    // improvise a greeting.
    if (discourse.contains(intent)) {
      return decide(AnswerOwner.liveData, 'discourse:${intent.name}');
    }
    // Live data first: the model can only guess at this customer's order,
    // their cart, or what is on the menu right now.
    if (subject == SentenceSubject.ownOrder) {
      return decide(AnswerOwner.liveData, 'own-order');
    }
    if (subject == SentenceSubject.cart) {
      return decide(AnswerOwner.liveData, 'cart-state');
    }
    // For a customer who says they are allergic, a fluent guess is worse than
    // no answer at all: only the shop's own recipe may reply.
    if (subject == SentenceSubject.ingredient) {
      return decide(AnswerOwner.liveData, 'ingredient-fact');
    }
    if (subject == SentenceSubject.appHelp) {
      return decide(AnswerOwner.liveData, 'app-help');
    }
    if (isWeatherQuestion(query)) {
      return decide(AnswerOwner.languageModel, 'coffee-weather-expertise');
    }
    if (isHealthQuestion(query) && !AssistantEngine.asksPrice(query)) {
      return decide(AnswerOwner.languageModel, 'coffee-health-expertise');
    }
    if (subject == SentenceSubject.menuItem) {
      return decide(AnswerOwner.liveData, 'menu-item');
    }
    if (subject == SentenceSubject.shopFact) {
      return decide(AnswerOwner.shopKnowledge, 'shop-fact');
    }
    // Searching the menu is the app's job, and its answer carries the products
    // to tap. An order request is the same case through the order flow — unless
    // the sentence is a question about the rules ("مقدر اغير عنوان الطلب؟").
    if (subject == SentenceSubject.recommendation) {
      return decide(AnswerOwner.liveData, 'recommendation');
    }
    if (intent == AssistantIntent.placeOrder &&
        !mentionsFragment(query, generalInformationPhrases) &&
        !mentionsWord(query, interrogativeWords)) {
      return decide(AnswerOwner.liveData, 'order-flow');
    }
    // The offers on screen are live data, whatever the sentence scored.
    if (intent == AssistantIntent.showCoupons) {
      return decide(AnswerOwner.liveData, 'offers');
    }
    // A complaint about the prices is about this shop's prices, and the engine
    // answers it with the cheapest things on the real menu. The model would
    // apologise about numbers it has never seen.
    if (intent == AssistantIntent.complaint) {
      return decide(AnswerOwner.liveData, 'complaint');
    }
    return decide(AnswerOwner.languageModel, 'no-grounding:${intent.name}');
  }

  static bool isWeatherQuestion(String query) => mentionsWord(query, const [
    'طقس',
    'الجو',
    'الحرارة',
    'درجة الحرارة',
    'مطر',
    'تمطر',
    'جو حار',
    'جو بارد',
    'الجو حر',
    'الجو برد',
    'الحر',
    'صيف',
    'الصيف',
    'شتا',
    'الشتا',
    'شتاء',
    'weather',
    'temperature',
    'rain',
    'hot outside',
    'cold outside',
  ]);

  static bool isHealthQuestion(String query) => mentionsWord(query, const [
    'فايدة',
    'فوائد',
    'وظيفة القهوة',
    'اضرار',
    'أضرار',
    'مضر',
    'مضرة',
    'مفيد',
    'مفيدة',
    'صحي',
    'صحية',
    'يضر',
    'ضرر',
    'يسبب',
    'كافيين',
    'تأثير القهوة',
    'تأثيرها',
    'القهوة للجسم',
    'الصحة',
    'قهوة والنوم',
    'القهوة والنوم',
    'ضغط الدم',
    'الضغط',
    'خفقان',
    'قلق',
    'صداع',
    'حموضة',
    'المعدة',
    'القلب',
    'النبض',
    'الحمل',
    'حامل',
    'رضاعة',
    'سكري',
    'مرض',
    'health',
    'healthy',
    'effect of coffee',
    'what does coffee do',
    'benefits',
    'harmful',
    'helpful',
    'cause',
    'side effects',
    'caffeine',
    'blood pressure',
    'headache',
    'heart rate',
    'stomach',
    'pregnant',
    'diabetes',
  ]);

  /// Keep the shared learning queue focused on cafe questions, not unrelated
  /// personal questions that happen to reach the language model.
  static bool isCafeRelatedQuestion(String query) => mentionsWord(query, const [
    'قهوة',
    'بن',
    'كافيه',
    'مشروب',
    'مشروبات',
    'منيو',
    'قائمة',
    'لاتيه',
    'كابتشينو',
    'اسبريسو',
    'اسبرسو',
    'موكا',
    'كولد برو',
    'ديكاف',
    'كافيين',
    'لبن',
    'حليب',
    'سكر',
    'شاي',
    'شوكولاتة',
    'كيك',
    'حلى',
    'حساسية',
    'طلب',
    'فرع',
    'توصيل',
    'سعر',
    'عرض',
    'طقس',
    'الجو',
    'coffee',
    'cafe',
    'drink',
    'menu',
    'latte',
    'cappuccino',
    'espresso',
    'mocha',
    'cold brew',
    'decaf',
    'caffeine',
    'milk',
    'sugar',
    'allergy',
    'order',
    'branch',
    'delivery',
    'price',
    'weather',
    'tea',
    'chocolate',
    'cake',
    'dessert',
    'milkshake',
  ]);

  static SentenceSubject _subjectOf(
    String query, {
    required AssistantIntent intent,
    required bool namesMenuItem,
    required bool ingredientInformationUnverified,
    required bool mentionsCategory,
    required bool matchesFact,
    required bool matchesAppHelp,
    required bool asksShopFact,
    required bool asksAboutMenu,
  }) {
    if (mentionsWord(query, ownOrderWords)) return SentenceSubject.ownOrder;
    if (mentionsWord(query, AssistantPhrases.cartWords)) {
      return SentenceSubject.cart;
    }
    if (ingredientInformationUnverified) return SentenceSubject.ingredient;
    if (asksShopFact && intent != AssistantIntent.suggestDrink) {
      return SentenceSubject.shopFact;
    }
    if (matchesAppHelp) return SentenceSubject.appHelp;
    if (namesMenuItem && mentionsFragment(query, generalInformationPhrases)) {
      return matchesFact ? SentenceSubject.shopFact : SentenceSubject.none;
    }
    if (namesMenuItem) return SentenceSubject.menuItem;
    // A search and a fact question share their words ("حاجة باردة" matches the
    // iced-coffee article but asks for a pick), so the ask is checked first.
    if (mentionsWord(query, recommendationWords) ||
        mentionsCategory ||
        asksAboutMenu) {
      return SentenceSubject.recommendation;
    }
    if (matchesFact && intent != AssistantIntent.suggestDrink) {
      return SentenceSubject.shopFact;
    }
    return SentenceSubject.none;
  }

  /// True when the customer asked the shop to make an order, not when they only
  /// named a drink. "عايز لاتيه من غير سكر" is an order; "اللاتيه فيه مكسرات؟"
  /// names the same drink but asks about it, and answering it as an order would
  /// put an allergen in the basket.
  static bool namesAnOrder(String query) {
    // The order parser is the strictest reader the app has: it returns items
    // only for whole-word menu names carrying a quantity or a variant, which is
    // exactly the shape of "طلبين لاتيه واحد سادة والتاني نيس".
    if (parseOrderMessage(query).items.isEmpty) return false;
    // "فيه سكر" / "كام سعره" ask what the drink is made of or what it costs.
    if (mentionsFragment(query, const [
      'فيه',
      'فيها',
      'بيحتوي',
      'سعر',
      'كام',
    ])) {
      return false;
    }
    return !mentionsWord(query, interrogativeWords);
  }
}
