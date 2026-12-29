import 'package:new_coffee/features/assistant/data/assistant_actions.dart';
import 'package:new_coffee/features/assistant/data/assistant_catalog.dart';
import 'package:new_coffee/features/assistant/data/assistant_composer.dart';
import 'package:new_coffee/features/assistant/data/assistant_draft_flow.dart';
import 'package:new_coffee/features/assistant/data/assistant_greetings.dart';
import 'package:new_coffee/features/assistant/data/assistant_intents.dart';
import 'package:new_coffee/features/assistant/data/assistant_language.dart';
import 'package:new_coffee/features/assistant/data/assistant_memory.dart';
import 'package:new_coffee/features/assistant/data/assistant_order.dart';
import 'package:new_coffee/features/assistant/data/assistant_phrases.dart';
import 'package:new_coffee/features/assistant/data/knowledge/coffee_knowledge.dart';
import 'package:new_coffee/features/assistant/data/knowledge/app_help_knowledge.dart';
import 'package:new_coffee/features/assistant/data/product_knowledge.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/features/home/data/greeting.dart';
import 'package:new_coffee/features/assistant/data/assistant_snapshot.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';

import 'package:new_coffee/shared/utils/formatters.dart';

/// One synonym hit: [start]..[end] in normalized text, [kind] 0 = product
/// name, 1 = generic category word.
typedef _MatchSpan = ({int start, int end, int kind, String value});

class AssistantAnswer {
  const AssistantAnswer({
    required this.text,
    this.sourceId,
    this.topic = 'general',
    this.isGroundedKnowledge = false,
    this.products = const [],
    this.destination,
    this.navigateLabel,
    this.actions = const [],
  });

  final String text;
  final String? sourceId;
  final String topic;

  /// True only when this answer was copied from a reviewed local article.
  /// It allows the router to skip a redundant provider call without treating
  /// ordinary menu or business snapshots as stable knowledge.
  final bool isGroundedKnowledge;
  final List<ProductModel> products;
  final AssistantDestination? destination;
  final String? navigateLabel;

  /// Tool calls the cubit executes once the customer authorised them (e.g. add
  /// items to the cart). An action with no [CartAction.approvedBy] is a proposal
  /// only and is never executed.
  final List<CartAction> actions;
}

class AssistantEngine {
  static AssistantAnswer answer(
    String query, {
    required AssistantSnapshot snapshot,
    required AssistantMemory memory,
    required DateTime now,
    Set<String> favoriteIds = const {},
    Set<String> cartProductIds = const {},
    bool isReturning = false,
    String? firstName,
    AssistantIntent? deviceIntent,
  }) => AssistantSnapshot.run(
    snapshot,
    () => _answer(
      query,
      memory: memory,
      now: now,
      favoriteIds: favoriteIds,
      cartProductIds: cartProductIds,
      isReturning: isReturning,
      firstName: firstName,
      deviceIntent: deviceIntent,
    ),
  );

  static AssistantAnswer _answer(
    String query, {
    required AssistantMemory memory,
    required DateTime now,
    Set<String> favoriteIds = const {},
    Set<String> cartProductIds = const {},
    bool isReturning = false,
    String? firstName,
    AssistantIntent? deviceIntent,
  }) {
    // Corrections first: "مش عايز لاتيه" rejects Latte before anything else.
    final negatedIds = _negatedProductIds(query);
    for (final id in negatedIds) {
      memory.dismissProduct(id);
    }
    // LLM-style accommodation: answer in the user's own language and
    // remember it for the next greeting. Falls back to the app language
    // when the message carries no detectable script (adaptive to customer).
    final arabic = arabicReplyFor(query);
    memory.replyArabic = arabic;
    var leadPrefix = '';
    if (negatedIds.isNotEmpty) {
      final names = negatedIds
          .map(_productNameOf)
          .whereType<String>()
          .join(', ');
      leadPrefix = arabic
          ? (names.isEmpty
                ? 'تمام — مو هذا. تحب نستبدلها بإيش؟ '
                : 'تمام — بلاش $names. تحب نستبدلها بإيش؟ ')
          : (names.isEmpty
                ? 'Got it — not that one. How about these instead? '
                : 'Got it — no $names. How about these instead? ');
    }
    // Refine an in-progress draft ("لا قصدي كبير", "خليه صغير", "من غير سكر")
    // without starting a new order.
    if (memory.draft.items.isNotEmpty) {
      final wanted = _expandAll(query, tokenize(query).toSet()).wanted;
      if (wanted.isEmpty) {
        final normalized = normalizeText(query);
        final cold =
            normalized.contains('ساقع') ||
            normalized.contains('بارد') ||
            normalized.contains('متلج') ||
            normalized.contains('مثلج') ||
            normalized.contains('ثلج') ||
            normalized.contains('cold') ||
            normalized.contains('iced');
        final hot =
            normalized.contains('سخن') ||
            normalized.contains('دافي') ||
            normalized.contains('حار') ||
            normalized.contains('hot');
        if (cold || hot) {
          final last = memory.draft.items.last;
          final lastProduct = AssistantSnapshot.current.productById(
            last.productId,
          );
          if (lastProduct != null) {
            final lastName = AssistantSnapshot.canonicalName(lastProduct);
            final base = normalizeText(lastName).replaceAll('iced', '').trim();
            for (final product in AssistantSnapshot.current.products) {
              final candidate = AssistantSnapshot.canonicalName(product);
              final candidateCold =
                  normalizeText(candidate).contains('iced') ||
                  normalizeText(candidate).contains('cold');
              final candidateBase = normalizeText(candidate)
                  .replaceAll('iced', '')
                  .trim();
              final match = cold
                  ? (candidateCold && candidateBase == base)
                  : (!candidateCold && candidateBase == base);
              if (match) {
                memory.draft.items.removeLast();
                memory.draft.add(
                  OrderDraftItem(
                    productId: product.id,
                    quantity: last.quantity,
                    size: last.size,
                    sugar: last.sugar,
                  ),
                );
                return AssistantDraftFlow.draftTotal(memory, arabic: arabic);
              }
            }
          }
        }
        final newSize = OrderVariants.sizeFromQuery(query);
        final newSugar = OrderVariants.sugarFromQuery(query);
        if (newSize != null || newSugar != null) {
          memory.draft.updateLast(size: newSize, sugar: newSugar);
          return AssistantDraftFlow.draftTotal(memory, arabic: arabic);
        }
      }
    }
    // Draft follow-ups shortcut intent detection (price / clarification).
    if (memory.draft.items.isNotEmpty && asksPrice(query)) {
      return AssistantDraftFlow.draftTotal(memory, arabic: arabic);
    }
    // The subject of the conversation. A follow-up rarely names it: "كام
    // سعره؟" after a suggestion means the thing that was just suggested, and
    // answering about coupons instead was the worst of it.
    final contextProducts = _contextProducts(memory);
    final priceAnswer = _productPriceAnswer(
      query,
      arabic: arabic,
      context: contextProducts,
    );
    if (priceAnswer != null) return priceAnswer;
    final optionsAnswer = _contextOptionsAnswer(
      query,
      contextProducts,
      arabic: arabic,
    );
    if (optionsAnswer != null) return optionsAnswer;
    final confirmAnswer = _confirmSuggestionAnswer(
      query,
      contextProducts,
      arabic: arabic,
    );
    if (confirmAnswer != null) return confirmAnswer;
    // The knowledge base holds the shop's facts: the hours, the delivery, the
    // payment, what each drink is. A question about a fact has to reach it
    // before the intent matcher turns "بتعملوا توصيل؟" into an order status
    // and "كيف بدفع؟" into a greeting.
    final knowledgeAnswer = _knowledgeAnswer(query, memory, arabic: arabic);
    if (knowledgeAnswer != null) return knowledgeAnswer;
    // The cart is asked about in its own words, and the intent matcher reads
    // "شيل اللاتيه من السلة" as an order to place. The cart is checked first.
    final cartAnswer = _cartRequest(
      query,
      memory,
      arabic: arabic,
      cartProductIds: cartProductIds,
    );
    if (cartAnswer != null) return cartAnswer;
    // Ingredient and allergen questions must use current catalogue facts. If
    // the server has no matching product detail, give a bounded uncertainty
    // answer instead of making a claim from a compiled recipe or an LLM guess.
    final ingredientInfo = _unverifiedIngredientAnswer(
      query,
      memory,
      arabic: arabic,
    );
    if (ingredientInfo != null) return ingredientInfo;
    if (memory.pendingQuestion == 'order_clarify') {
      final resolved = AssistantDraftFlow.resolveClarify(
        query,
        memory: memory,
        arabic: arabic,
      );
      if (resolved != null) return resolved;
    }
    var intent = detectIntent(
      query,
      recentQueries: memory.recentQueries,
      lastTopic: memory.lastTopic,
    );
    if (negatedIds.isNotEmpty &&
        (intent == AssistantIntent.deny || intent == AssistantIntent.unknown)) {
      intent = AssistantIntent.suggestDrink;
    }
    // "وكمان هو؟" continues the conversation about what is on screen. Without
    // this the bot answered a question about its own menu instead of the
    // product the customer was looking at.
    if (intent == AssistantIntent.unknown &&
        contextProducts.isNotEmpty &&
        isFollowUpMessage(query)) {
      intent = AssistantIntent.suggestDrink;
    }
    // The subject the reading layer found wins over the keyword scorer, because
    // the scorer reads a tie as a drink suggestion and answers "دي ترشيحاتي"
    // when the customer asked where their order is. It is suppressed while a
    // draft is in progress: there the sentence is a refinement of the previous
    // turn, not a fresh subject, and the draft flow above owns the answer.
    final drafting =
        memory.draft.items.isNotEmpty || memory.pendingQuestion != null;
    if (deviceIntent != null && !drafting && negatedIds.isEmpty) {
      intent = deviceIntent;
    }
    return respond(
      intent,
      query,
      memory: memory,
      now: now,
      favoriteIds: favoriteIds,
      cartProductIds: cartProductIds,
      isReturning: isReturning,
      firstName: firstName,
      leadPrefix: leadPrefix,
      negatedIds: negatedIds,
      arabic: arabic,
    );
  }

  /// Builds the reply for an already-detected [intent]. The smart fallback
  /// reuses this to answer with a recovered intent instead of giving up.
  static AssistantAnswer respond(
    AssistantIntent intent,
    String query, {
    required AssistantMemory memory,
    required DateTime now,
    Set<String> favoriteIds = const {},
    Set<String> cartProductIds = const {},
    bool isReturning = false,
    String? firstName,
    String leadPrefix = '',
    Set<String> negatedIds = const {},
    bool arabic = false,
  }) {
    switch (intent) {
      case AssistantIntent.greeting:
        memory.pendingQuestion = null;
        return AssistantAnswer(
          text: AssistantGreetings.replyToGreeting(
            query: query,
            arabic: arabic,
            isReturning: isReturning || memory.totalChats > 0,
            firstName: firstName,
            now: now,
          ),
          topic: 'greeting',
        );
      case AssistantIntent.thanks:
        return AssistantAnswer(
          text: arabic ? 'العفو.' : 'You are most welcome.',
          topic: 'thanks',
        );
      case AssistantIntent.suggestDrink:
        return _suggest(
          query,
          memory: memory,
          now: now,
          favoriteIds: favoriteIds,
          cartProductIds: cartProductIds,
          leadPrefix: leadPrefix,
          negatedIds: negatedIds,
          arabic: arabic,
        );
      case AssistantIntent.usualOrder:
        return _usual(
          query,
          memory: memory,
          now: now,
          favoriteIds: favoriteIds,
          arabic: arabic,
        );
      case AssistantIntent.orderStatus:
        memory.pendingQuestion = null;
        return _orderStatus(arabic: arabic);
      case AssistantIntent.showCoupons:
        memory.pendingQuestion = null;
        return AssistantAnswer(
          text: arabic
              ? 'افتح صفحة العروض لمراجعة المتاح في التطبيق.'
              : 'Open the Coupons page to review what is available in the app.',
          topic: 'app-help',
          sourceId: 'app-help-coupons',
          destination: AssistantDestination.coupons,
          navigateLabel: arabic ? 'العروض' : 'Open Coupons',
        );
      case AssistantIntent.memory:
        // The customer asks to see, or take back, what was kept about them.
        // The answer opens the review screen rather than deleting in the chat:
        // emptying a memory table is not something a keyword match should do.
        memory.pendingQuestion = null;
        return AssistantAnswer(
          text: arabic
              ? 'كل اللي أعرفه عنك موجود في صفحة الذاكرة. من هناك تشوف كل سطر وتحذفه، أو تحذف الكل.'
              : 'Everything I keep about you is on the Memory page. There you can read each item and delete it, or delete all of it.',
          topic: 'memory',
          destination: AssistantDestination.memory,
          navigateLabel: arabic ? 'الذاكرة' : 'Open Memory',
        );
      case AssistantIntent.botIdentity:
        return AssistantAnswer(
          text: AssistantComposer.pick(
            arabic ? AssistantComposer.identityAr : AssistantComposer.identity,
            memory.totalChats,
          ),
          topic: 'identity',
        );
      case AssistantIntent.farewell:
        return AssistantAnswer(
          text: AssistantComposer.pick(
            arabic ? AssistantComposer.farewellAr : AssistantComposer.farewell,
            memory.totalChats,
          ),
          topic: 'farewell',
        );
      case AssistantIntent.affirm:
        if (memory.pendingQuestion == 'order_confirm') {
          return AssistantDraftFlow.executeConfirm(memory, arabic: arabic);
        }
        return AssistantDraftFlow.affirm(memory, arabic: arabic);
      case AssistantIntent.deny:
        if (memory.pendingQuestion == 'order_confirm') {
          return AssistantDraftFlow.cancelDraft(memory, arabic: arabic);
        }
        if (memory.pendingQuestion == 'order_payment') {
          return AssistantDraftFlow.cancelDraft(
            memory,
            arabic: arabic,
            keptInCart: true,
          );
        }
        if (memory.pendingQuestion == 'order_clarify') {
          // Drops the unclear dessert; confirms whatever is already known.
          memory.pendingDessertSize = null;
          if (memory.draft.items.isNotEmpty) {
            return AssistantDraftFlow.confirmDraftMessage(
              memory,
              arabic: arabic,
            );
          }
          return AssistantDraftFlow.cancelDraft(memory, arabic: arabic);
        }
        return AssistantDraftFlow.deny(memory, arabic: arabic);
      case AssistantIntent.placeOrder:
        return AssistantDraftFlow.takeOrder(
          query,
          memory: memory,
          now: now,
          arabic: arabic,
        );
      case AssistantIntent.addToCart:
        return AssistantDraftFlow.addDirect(
          query,
          memory: memory,
          arabic: arabic,
        );
      case AssistantIntent.cancelOrder:
        return AssistantDraftFlow.cancelDraft(memory, arabic: arabic);
      case AssistantIntent.payNow:
        return AssistantDraftFlow.payChoice(memory, arabic: arabic, now: true);
      case AssistantIntent.payCash:
        return AssistantDraftFlow.payChoice(memory, arabic: arabic, now: false);
      case AssistantIntent.complaint:
        return _complaint(
          query,
          memory: memory,
          now: now,
          favoriteIds: favoriteIds,
          cartProductIds: cartProductIds,
          arabic: arabic,
        );
      case AssistantIntent.selectOrdinal:
        final picked = _pickOrdinal(query, memory);
        if (picked != null) {
          return _selectAnswer(picked, memory, arabic: arabic);
        }
        return _suggest(
          query,
          memory: memory,
          now: now,
          favoriteIds: favoriteIds,
          cartProductIds: cartProductIds,
          arabic: arabic,
        );
      case AssistantIntent.unknown:
        return _smartFallback(
          query,
          memory: memory,
          now: now,
          favoriteIds: favoriteIds,
          cartProductIds: cartProductIds,
          arabic: arabic,
        );
    }
  }

  static String? _productNameOf(String id) {
    for (final product in AssistantSnapshot.current.products) {
      if (product.id == id) return AssistantSnapshot.canonicalName(product);
    }
    return null;
  }

  static String? _productIdOfName(String name) {
    for (final product in AssistantSnapshot.current.products) {
      if (AssistantSnapshot.canonicalName(product) == name) return product.id;
    }
    return null;
  }

  static bool _isWholeWord(String text, int index, int length) {
    final beforeOk = index == 0 || text[index - 1] == ' ';
    final end = index + length;
    final afterOk = end >= text.length || text[end] == ' ';
    return beforeOk && afterOk;
  }

  /// Finds products the user rejected in this very message
  /// ("مش عايز لاتيه", "بلاش موكا", "no latte"): a negation marker with a
  /// product mention starting within a few words after it.
  static Set<String> _negatedProductIds(String query) {
    final normalized = normalizeText(query);
    if (normalized.isEmpty) return {};
    // Mention start index -> product id.
    final spots = <int, String>{};
    void addMention(String phrase, String id) {
      final norm = normalizeText(phrase);
      if (norm.length < 3) return;
      var index = normalized.indexOf(norm);
      while (index >= 0) {
        if (_isWholeWord(normalized, index, norm.length)) {
          spots.putIfAbsent(index, () => id);
        }
        index = normalized.indexOf(norm, index + 1);
      }
    }

    for (final product in AssistantSnapshot.current.products) {
      final canonical = AssistantSnapshot.canonicalName(product);
      addMention(canonical, product.id);
      if (product.name != canonical) addMention(product.name, product.id);
    }
    for (final entry in AssistantPhrases.productSynonyms.entries) {
      final id = _productIdOfName(entry.value);
      if (id != null) addMention(entry.key, id);
    }
    if (spots.isEmpty) return {};
    final hits = <String>{};
    for (final rawMarker in AssistantPhrases.productNegations) {
      final marker = normalizeText(rawMarker);
      if (marker.isEmpty) continue;
      var index = normalized.indexOf(marker);
      while (index >= 0) {
        if (_isWholeWord(normalized, index, marker.length)) {
          final end = index + marker.length;
          for (final spot in spots.entries) {
            if (spot.key >= end && spot.key - end <= 14) {
              hits.add(spot.value);
            }
          }
        }
        index = normalized.indexOf(marker, index + 1);
      }
    }
    return hits;
  }

  static AssistantAnswer _suggest(
    String query, {
    required AssistantMemory memory,
    required DateTime now,
    required Set<String> favoriteIds,
    Set<String> cartProductIds = const {},
    String leadPrefix = '',
    Set<String> negatedIds = const {},
    bool arabic = false,
  }) {
    memory.pendingQuestion = null;
    final tokens = tokenize(query).toSet();
    final expanded = _expandAll(query, tokens);
    final wantedProducts = expanded.wanted;
    final ingredientHits = AssistantCatalog.current.detectIngredients(query);
    // Descriptive ask ("the one with chocolate and cream") → confirm the
    // single best match with its picture instead of a generic list.
    if (wantedProducts.isEmpty && _isDescriptiveAsk(query)) {
      final matches = AssistantCatalog.current.matchByIngredients(
        ingredientHits,
        excludeIds: memory.dismissedIds.toSet(),
      );
      if (matches.isNotEmpty) {
        return _ingredientAnswer(matches.first, memory, arabic: arabic);
      }
    }
    // Explicitly requested products forgive past rejections —
    // unless rejected again in this very message.
    for (final name in wantedProducts) {
      final id = _productIdOfName(name);
      if (id != null && !negatedIds.contains(id)) {
        memory.undismissProduct(id);
      }
    }
    // Taste learned from real order history (completed orders).
    final historyBoost = <String, double>{};
    for (final order in AssistantSnapshot.current.orders) {
      if (order.status.name == 'completed') {
        final key = AssistantSnapshot.categoryKey(order.product);
        historyBoost[key] = (historyBoost[key] ?? 0) + 0.4;
      }
    }
    final scored =
        AssistantSnapshot.current.products
            .where(
              // Dismissed products stay out — unless explicitly requested
              // again (and not re-rejected in this same message).
              (product) =>
                  !memory.dismissedIds.contains(product.id) ||
                  (wantedProducts.contains(
                        AssistantSnapshot.canonicalName(product),
                      ) &&
                      !negatedIds.contains(product.id)),
            )
            .map((product) {
              final canonicalName = AssistantSnapshot.canonicalName(product);
              final categoryKey = AssistantSnapshot.categoryKey(product);
              var score = 1.0;
              score +=
                  AssistantSnapshot.categoryScore(
                    memory.categoryScores,
                    product,
                  ) *
                  0.6;
              score += (memory.productScores[product.id] ?? 0) * 0.5;
              score += historyBoost[categoryKey] ?? 0;
              if (expanded.categories.contains(categoryKey)) score += 2;
              // Ingredient overlap: "the one with chocolate" finds Mocha.
              if (ingredientHits.isNotEmpty &&
                  AssistantCatalog.current.productMatchesIngredients(
                    product,
                    ingredientHits,
                  )) {
                score += 1.5;
              }
              if (favoriteIds.contains(product.id)) score += 0.5;
              if (wantedProducts.contains(canonicalName)) score += 3;
              if (isDaytime(now) &&
                  (categoryKey == 'hot-coffee' || categoryKey == 'tea')) {
                score += 0.4;
              }
              if (!isDaytime(now) && categoryKey == 'cold-coffee') score += 0.3;
              if (tokens.contains('hot') &&
                  (categoryKey == 'hot-coffee' || categoryKey == 'tea')) {
                score += 1;
              }
              if (tokens.contains('cold') &&
                  (categoryKey == 'cold-coffee' ||
                      categoryKey == 'milkshakes' ||
                      categoryKey == 'soft-drinks')) {
                score += 1;
              }
              if (tokens.contains('strong')) {
                if (canonicalName == 'Espresso' ||
                    canonicalName == 'Americano') {
                  score += 1.5;
                }
              }
              if (tokens.contains('sweet') || tokens.contains('chocolate')) {
                if (canonicalName == 'Mocha' || categoryKey == 'desserts') {
                  score += 1.5;
                }
              }
              if (tokens.contains('cheap') || tokens.contains('light')) {
                score += (60 - product.price) / 60;
              }
              if (product.hasDiscount) score += 0.3;
              for (final token in tokens) {
                if (normalizeText(canonicalName).contains(token)) {
                  score += 1;
                }
                if (normalizeText(product.category).contains(token)) {
                  score += 1.5;
                }
              }
              return MapEntry(product, score);
            })
            .toList()
          ..sort((a, b) => b.value.compareTo(a.value));

    final picks = <ProductModel>[];
    for (final entry in scored) {
      if (picks.length >= 3) break;
      if (picks.any(
        (picked) =>
            AssistantSnapshot.categoryKey(picked) ==
            AssistantSnapshot.categoryKey(entry.key),
      )) {
        continue;
      }
      picks.add(entry.key);
    }
    for (final entry in scored) {
      if (picks.length >= 3) break;
      if (!picks.any((picked) => picked.id == entry.key.id)) {
        picks.add(entry.key);
      }
    }

    final names = picks.map(AssistantSnapshot.canonicalName).join(', ');
    var text = AssistantComposer.suggestText(
      names: names,
      preferenceCategory: _categoryNameForReply(
        memory.topCategory(),
        arabic: arabic,
      ),
      seed: memory.totalChats,
      leadPrefix: leadPrefix,
      arabic: arabic,
    );
    final pairing = _pairing(picks, cartProductIds, scored);
    final allPicks = [...picks, ?pairing];
    if (pairing != null) {
      text += arabic
          ? ' يناسب اللي في السلة عندك: ${AssistantSnapshot.canonicalName(pairing)}.'
          : ' It pairs well with what is in your cart: ${AssistantSnapshot.canonicalName(pairing)}.';
    }
    if (!_hasConstraints(tokens, wantedProducts, memory) &&
        ingredientHits.isEmpty) {
      memory.pendingQuestion = 'taste';
      text += AssistantComposer.pick(
        arabic
            ? AssistantComposer.tasteQuestionsAr
            : AssistantPhrases.tasteQuestions,
        memory.totalChats,
      );
    }
    memory.lastSuggestedIds = allPicks.map((p) => p.id).toList();
    return AssistantAnswer(
      text: text,
      topic: 'suggest',
      sourceId: 'suggest',
      products: allPicks,
    );
  }

  static String? _categoryNameForReply(
    String? category, {
    required bool arabic,
  }) {
    if (!arabic || category == null) return category;
    final normalized = normalizeText(category.replaceAll('-', ' '));
    return switch (normalized) {
      'coffee' || 'hot coffee' => 'قهوة',
      'cold coffee' => 'قهوة باردة',
      'hot drinks' => 'مشروبات ساخنة',
      'cold drinks' => 'مشروبات باردة',
      'tea' => 'شاي',
      'dessert' || 'desserts' => 'حلويات',
      'snack' || 'snacks' => 'سناكس',
      'bakery' => 'مخبوزات',
      'donut' || 'donuts' => 'دونات',
      'milkshake' || 'milkshakes' => 'ميلك شيك',
      'beverage' || 'beverages' || 'drinks' => 'مشروبات',
      _ => prefersArabic(category) ? category : 'مشروبات',
    };
  }

  /// True when the request carries any explicit constraint (taste, product)
  /// or the bot already learned this user's taste. Order history silently
  /// steers the picks but never suppresses the clarification question —
  /// like an LLM, the bot still confirms the current mood.
  static bool _hasConstraints(
    Set<String> tokens,
    Set<String> wantedProducts,
    AssistantMemory memory,
  ) {
    if (wantedProducts.isNotEmpty) return true;
    const signals = {
      'sweet',
      'strong',
      'cheap',
      'light',
      'hot',
      'cold',
      'chocolate',
    };
    if (tokens.intersection(signals).isNotEmpty) return true;
    if (memory.preferenceSummary() != null) return true;
    // Generic words ("a drink", "coffee") are not constraints.
    const generic = {
      'drink',
      'drinks',
      'coffee',
      'menu',
      'beverage',
      'مشروب',
      'مشروبات',
      'قهوه',
    };
    for (final token in tokens) {
      if (token.length < 3 || generic.contains(token)) continue;
      for (final product in AssistantSnapshot.current.products) {
        if (normalizeText(product.name).contains(token) ||
            normalizeText(AssistantSnapshot.canonicalName(product))
                .contains(token) ||
            normalizeText(product.category).contains(token)) {
          return true;
        }
      }
    }
    return false;
  }

  /// "Is this the one?" — confirms an ingredient match WITH its picture
  /// (the card below shows the product image).
  /// Answers from the knowledge base when the question is clearly about a
  /// fact the shop has written down.
  ///
  /// Only a strong match counts: the intents own the actions ("فين طلبي؟"),
  /// and the knowledge base only takes the question when it is unmistakably
  /// about a fact.
  /// True when the query asks the bot to DO something.
  ///
  /// The knowledge base holds facts and the intents handle actions. "عايز
  /// اطلب لاتيه كبير" is an order, not a question about lattes, so the
  /// knowledge base must stay out of it.
  static bool isActionRequest(String query) =>
      mentionsWord(query, AssistantPhrases.actionWords);

  /// The script the answer is written in — the same rule the engine uses
  /// internally, exposed so the understanding layer replies in the language
  /// the customer used too, instead of guessing again from a second copy.
  static bool arabicReplyFor(String query) {
    if (prefersArabic(query)) return true;
    if (RegExp(r'[A-Za-z]').hasMatch(query)) return false;
    return AppLocale.instance.isArabic;
  }

  /// The article the shop wrote down that answers this sentence, with the
  /// score it matched at, or null when nothing clears the floor.
  ///
  /// One rule, shared by the engine and by [AssistantUnderstanding]: a fact
  /// has to clear [factFloor], and an action verb has to clear the higher
  /// [factFloorForAction], because "عايز اطلب لاتيه كبير" shares words with the
  /// latte article but is an order, not a question about lattes.
  static ({KnowledgeArticle article, double score})? factMatch(
    String query,
    AssistantMemory memory, {
    bool arabic = false,
  }) {
    final ranked = rankArticles(query, memory, limit: 1, arabic: arabic);
    if (ranked.isEmpty) return null;
    final (article, score) = ranked.first;
    if (score < factFloor) return null;
    if (isActionRequest(query) && score < factFloorForAction) return null;
    return (article: article, score: score);
  }

  /// True when the shop wrote this sentence's answer down.
  static bool knowsFact(
    String query,
    AssistantMemory memory, {
    bool arabic = false,
  }) => factMatch(query, memory, arabic: arabic) != null;

  /// Safe response when no current shop document verifies a business fact.
  static AssistantAnswer unverifiedShopFactAnswer({required bool arabic}) =>
      AssistantAnswer(
        text: arabic
            ? 'ما عنديش معلومة موثقة وحديثة عن النقطة دي. راجع صفحة المساعدة أو اسأل الفرع مباشرة.'
            : 'I do not have verified current information about that. Please check the Help page or ask the branch directly.',
        topic: 'shop-fact-unverified',
        sourceId: 'shop-fact-unverified',
      );

  static const double factFloor = 3;
  static const double factFloorForAction = 5;

  static AssistantAnswer? _knowledgeAnswer(
    String query,
    AssistantMemory memory, {
    required bool arabic,
  }) {
    final match = factMatch(query, memory, arabic: arabic);
    if (match == null) return null;
    return AssistantAnswer(
      text: match.article.bodyFor(arabic: arabic),
      topic: match.article.topic,
      sourceId: match.article.id,
      isGroundedKnowledge: true,
    );
  }

  /// "شيل اللاتيه من السلة" — a removal, not an order.
  ///
  /// The cart has its own verbs and the intent matcher reads "شيل" as a
  /// request to order, so a customer asking to take something out was answered
  /// with "shall I confirm the order?". The cart is answered here instead.
  ///
  /// Returns null when the question is not about the cart.
  static AssistantAnswer? _cartRequest(
    String query,
    AssistantMemory memory, {
    required bool arabic,
    required Set<String> cartProductIds,
  }) {
    final mentionsCart = mentionsWord(query, AssistantPhrases.cartWords);
    if (!mentionsCart) return null;

    if (mentionsWord(query, AssistantPhrases.cartRemovalWords)) {
      return _removeFromCart(
        query,
        memory,
        arabic: arabic,
        cartProductIds: cartProductIds,
      );
    }

    final asksEmpty = mentionsWord(query, AssistantPhrases.cartEmptyWords);
    final asksCount = mentionsWord(query, AssistantPhrases.cartCountWords);
    if (!asksEmpty && !asksCount) return null;

    return _cartStatus(arabic: arabic, cartProductIds: cartProductIds);
  }

  /// What is in the cart right now.
  static AssistantAnswer _cartStatus({
    required bool arabic,
    required Set<String> cartProductIds,
  }) {
    if (cartProductIds.isEmpty) {
      return AssistantAnswer(
        text: arabic ? 'السلة فاضية الحين.' : 'Your cart is empty right now.',
        topic: 'cart',
        sourceId: 'cart-empty',
      );
    }
    final names = <String>[];
    for (final id in cartProductIds) {
      final product = _productById(id);
      if (product != null) names.add(AssistantSnapshot.canonicalName(product));
    }
    final items = names.isEmpty ? cartProductIds.length : names.length;
    return AssistantAnswer(
      text: arabic
          ? 'في السلة $items ${items == 1 ? 'حاجة' : 'حاجات'}${names.isEmpty ? '' : ': ${names.join('، ')}'}.'
          : 'Your cart has $items ${items == 1 ? 'item' : 'items'}${names.isEmpty ? '' : ': ${names.join(', ')}'}.',
      topic: 'cart',
      sourceId: 'cart-status',
    );
  }

  /// Takes a product out of the cart.
  static AssistantAnswer _removeFromCart(
    String query,
    AssistantMemory memory, {
    required bool arabic,
    required Set<String> cartProductIds,
  }) {
    final tokens = tokenize(query).toSet();
    final wanted = _expandAll(query, tokens).wanted;
    ProductModel? target;
    for (final name in wanted) {
      for (final product in AssistantSnapshot.current.products) {
        if (AssistantSnapshot.canonicalName(product) == name) {
          target = product;
          break;
        }
      }
      if (target != null) break;
    }
    if (target == null) {
      final inCart = _cartProducts(cartProductIds);
      if (inCart.isEmpty) {
        return AssistantAnswer(
          text: arabic
              ? 'السلة فاضية الحين، ما فيه شي أشيله.'
              : 'Your cart is empty right now, there is nothing to remove.',
          topic: 'cart',
          sourceId: 'cart-empty',
        );
      }
      return AssistantAnswer(
        text: arabic
            ? 'أشيل ايش بالضبط؟ في السلة: ${inCart.map(AssistantSnapshot.canonicalName).join('، ')}.'
            : 'Which one exactly? In the cart: ${inCart.map(AssistantSnapshot.canonicalName).join(', ')}.',
        topic: 'cart',
        sourceId: 'cart-clarify',
        products: inCart.take(3).toList(),
      );
    }
    if (!cartProductIds.contains(target.id)) {
      return AssistantAnswer(
        text: arabic
            ? '${AssistantSnapshot.canonicalName(target)} مو في السلة الحين.'
            : '${AssistantSnapshot.canonicalName(target)} is not in your cart right now.',
        topic: 'cart',
        sourceId: 'cart-missing',
      );
    }
    return AssistantAnswer(
      text: arabic
          ? 'شلت ${AssistantSnapshot.canonicalName(target)} من السلة.'
          : 'Removed ${AssistantSnapshot.canonicalName(target)} from your cart.',
      topic: 'cart',
      sourceId: 'cart-removed',
      actions: [
        // Naming the product to take out of the cart is itself the explicit
        // instruction, so the removal is authorised by that command.
        CartAction(
          productId: target.id,
          remove: true,
          approvedBy: 'explicit_command',
        ),
      ],
    );
  }

  /// The products currently in the cart.
  static List<ProductModel> _cartProducts(Set<String> cartProductIds) {
    final products = <ProductModel>[];
    for (final id in cartProductIds) {
      final product = _productById(id);
      if (product != null) products.add(product);
    }
    return products;
  }

  static AssistantAnswer _ingredientAnswer(
    ProductModel product,
    AssistantMemory memory, {
    required bool arabic,
  }) {
    memory.pendingQuestion = null;
    return AssistantAnswer(
      text: arabic
          ? 'تقصد ${AssistantSnapshot.canonicalName(product)}؟ هذا هو؟'
          : 'Do you mean ${AssistantSnapshot.canonicalName(product)}? Is this the one?',
      topic: 'suggest',
      sourceId: 'ingredient-match',
      products: [product],
    );
  }

  /// "Do you have anything with nuts?" — nothing does.
  ///
  /// Whether a recognized ingredient query has no matching product row. This
  /// means its details are unverified; it does not prove the shop does not
  /// carry that ingredient.
  static bool ingredientInformationIsUnverified(String query) {
    if (_hasNegatedIngredientModifier(query)) return false;
    final hits = AssistantCatalog.current.detectIngredients(query);
    if (hits.isEmpty) return false;
    return AssistantCatalog.current.matchByIngredients(hits).isEmpty;
  }

  static AssistantAnswer? _unverifiedIngredientAnswer(
    String query,
    AssistantMemory memory, {
    required bool arabic,
  }) {
    final hits = AssistantCatalog.current.detectIngredients(query);
    if (hits.isEmpty) return null;
    if (_hasNegatedIngredientModifier(query)) {
      // A modifier such as "Latte without sugar" belongs to order parsing,
      // not to an ingredient availability answer.
      return null;
    }
    final matches = AssistantCatalog.current.matchByIngredients(
      hits,
      excludeIds: memory.dismissedIds.toSet(),
    );
    if (matches.isNotEmpty) return null;
    return _ingredientInfoUnavailableAnswer(hits.first, memory, arabic: arabic);
  }

  static bool _hasNegatedIngredientModifier(String query) {
    final normalized = normalizeText(query);
    return normalized.contains('من غير') ||
        normalized.contains('بدون') ||
        normalized.contains('بلا') ||
        RegExp(r'\b(without|no)\b').hasMatch(normalized);
  }

  /// Does not assert absence when the database row has no verified detail.
  static AssistantAnswer _ingredientInfoUnavailableAnswer(
    String ingredient,
    AssistantMemory memory, {
    required bool arabic,
  }) {
    memory.pendingQuestion = null;
    final label = IngredientLexicon.label(ingredient, arabic: arabic);
    return AssistantAnswer(
      text: arabic
          ? 'معلومات المكونات والحساسية عن $label غير موثقة بالكامل في القائمة. فضلاً تأكد من الفرع قبل الطلب.'
          : 'Verified ingredient and allergen information for $label is incomplete. Please confirm with the branch before ordering.',
      topic: 'suggest',
      sourceId: 'ingredient-info-unavailable',
    );
  }

  /// True for "which one has X" style asks (اللي فيه / the one with).
  static bool _isDescriptiveAsk(String query) =>
      mentionsFragment(query, AssistantPhrases.descriptiveAskWords);

  /// "Completes" the cart: coffee in cart -> dessert pairing and vice versa.
  static ProductModel? _pairing(
    List<ProductModel> picks,
    Set<String> cartIds,
    List<MapEntry<ProductModel, double>> scored,
  ) {
    if (cartIds.isEmpty) return null;
    final menu = AssistantSnapshot.current.products;
    final cartCats = menu
        .where((product) => cartIds.contains(product.id))
        .map(AssistantSnapshot.categoryKey)
        .toSet();
    if (cartCats.isEmpty) return null;
    const drinks = {
      'hot-coffee',
      'cold-coffee',
      'tea',
      'milkshakes',
      'soft-drinks',
    };
    const foods = {'desserts', 'snacks', 'bakery', 'donuts'};
    final pickCats = picks.map(AssistantSnapshot.categoryKey).toSet();
    String? target;
    if (cartCats.intersection(drinks).isNotEmpty &&
        pickCats.intersection(foods).isEmpty) {
      target = 'desserts';
    } else if (cartCats.intersection(foods).isNotEmpty &&
        pickCats.intersection(drinks).isEmpty) {
      target = 'hot-coffee';
    }
    if (target == null) return null;
    for (final entry in scored) {
      if (AssistantSnapshot.categoryKey(entry.key) == target &&
          !picks.any((picked) => picked.id == entry.key.id)) {
        return entry.key;
      }
    }
    return null;
  }

  /// Empathy first, then a fresh pick (cheap-leaning for price complaints).
  static AssistantAnswer _complaint(
    String query, {
    required AssistantMemory memory,
    required DateTime now,
    required Set<String> favoriteIds,
    Set<String> cartProductIds = const {},
    bool arabic = false,
  }) {
    final normalized = normalizeText(query);
    final priceTalk =
        normalized.contains('غال') ||
        normalized.contains('cheap') ||
        normalized.contains('expensive') ||
        normalized.contains('price');
    return _suggest(
      priceTalk ? '$query cheap' : query,
      memory: memory,
      now: now,
      favoriteIds: favoriteIds,
      cartProductIds: cartProductIds,
      arabic: arabic,
      leadPrefix: arabic
          ? (priceTalk
                ? 'عادي — خلنا نلقى شي حلو على مزاجك وعلى الميزانية. '
                : 'متزعلش — خلنا نلقى لك شي أحسن. ')
          : (priceTalk
                ? "Sorry about that — let's find something easier on the wallet. "
                : "Sorry to hear that — let's find you something better. "),
    );
  }

  /// "The first one / التاني" — picks from the latest suggestion.
  static ProductModel? _pickOrdinal(String query, AssistantMemory memory) {
    final ids = memory.lastSuggestedIds;
    if (ids.isEmpty) return null;
    final tokens = tokenize(query);
    int index = -1;
    if (tokens.intersection({'first', 'الاول', 'اول'}).isNotEmpty) {
      index = 0;
    } else if (tokens.intersection({'second', 'التاني', 'تاني'}).isNotEmpty) {
      index = 1;
    } else if (tokens.intersection({'third', 'التالت', 'تالت'}).isNotEmpty) {
      index = 2;
    } else if (tokens.intersection({'الاخير', 'اخير', 'اخر'}).isNotEmpty ||
        normalizeText(query).contains('last one')) {
      index = ids.length - 1;
    }
    if (index < 0 || index >= ids.length) return null;
    return _productById(ids[index]);
  }

  static ProductModel? _productById(String id) {
    for (final product in AssistantSnapshot.current.products) {
      if (product.id == id) return product;
    }
    return null;
  }

  static AssistantAnswer _selectAnswer(
    ProductModel product,
    AssistantMemory memory, {
    bool arabic = false,
  }) {
    memory.pendingQuestion = null;
    memory.lastSuggestedIds = [product.id];
    return AssistantAnswer(
      text: arabic
          ? 'اختيار موفق — ${AssistantSnapshot.canonicalName(product)}! اضغط على الكارت لفتحه.'
          : 'Excellent choice — ${AssistantSnapshot.canonicalName(product)}! Tap the card to open it.',
      topic: 'suggest',
      sourceId: 'suggest-select',
      products: [product],
    );
  }

  /// "My usual" — the single drink this customer loves most, learned from
  /// taps, favorites and real order history.
  static AssistantAnswer _usual(
    String query, {
    required AssistantMemory memory,
    required DateTime now,
    required Set<String> favoriteIds,
    bool arabic = false,
  }) {
    memory.pendingQuestion = null;
    final usual = _usualProduct(memory, favoriteIds);
    if (usual == null) {
      final fallback = _suggest(
        query,
        memory: memory,
        now: now,
        favoriteIds: favoriteIds,
        arabic: arabic,
        leadPrefix: arabic
            ? AssistantComposer.usualUnknownLeadAr
            : AssistantComposer.usualUnknownLead,
      );
      return AssistantAnswer(
        text: fallback.text,
        topic: 'suggest',
        sourceId: 'suggest-usual',
        products: fallback.products,
      );
    }
    return AssistantAnswer(
      text: AssistantComposer.fill(
        AssistantComposer.pick(
          arabic
              ? AssistantComposer.usualFoundAr
              : AssistantComposer.usualFound,
          memory.totalChats,
        ),
        {'product': AssistantSnapshot.canonicalName(usual)},
      ),
      topic: 'suggest',
      sourceId: 'suggest-usual',
      products: [usual],
    );
  }

  static ProductModel? _usualProduct(
    AssistantMemory memory,
    Set<String> favoriteIds,
  ) {
    final menu = AssistantSnapshot.current.products;
    ProductModel? byId(String id) {
      for (final product in menu) {
        if (product.id == id) return product;
      }
      return null;
    }

    bool available(String id) => !memory.dismissedIds.contains(id);
    final topId = memory.topProductId();
    if (topId != null && available(topId)) {
      final found = byId(topId);
      if (found != null) return found;
    }
    final historyCounts = <String, int>{};
    for (final order in AssistantSnapshot.current.orders) {
      if (order.status.name == 'completed' && available(order.product.id)) {
        historyCounts[order.product.id] =
            (historyCounts[order.product.id] ?? 0) + order.quantity;
      }
    }
    if (historyCounts.isNotEmpty) {
      final top = historyCounts.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      final found = byId(top.first.key);
      if (found != null) return found;
    }
    for (final product in menu) {
      if (favoriteIds.contains(product.id) && available(product.id)) {
        return product;
      }
    }
    return null;
  }

  /// The menu items and menu categories a sentence actually names.
  ///
  /// This is the difference between a question the app can answer from live
  /// data and one it cannot: "عايز لاتيه من غير سكر" names a real product, so
  /// the order can be drafted; "ابغى قهوة تركية" names nothing on the menu, and
  /// answering it from the menu would be a guess.
  static ({Set<String> wanted, Set<String> categories}) mentionedProducts(
    String query,
  ) => _expandAll(query, tokenize(query).toSet());

  /// Maps dialect taste words + product names onto the canonical English
  /// tokens the scorer understands (حلو -> sweet, لاتيه -> Latte...).
  /// Returns exact menu names ([wanted]) plus boosted menu [categories]
  /// for generic words (حلا -> Desserts/Snacks/...).
  ///
  /// Overlapping synonyms resolve longest-first, so "ايس لاتيه" matches
  /// Iced Latte — not Latte hiding inside it.
  static ({Set<String> wanted, Set<String> categories}) _expandAll(
    String query,
    Set<String> tokens,
  ) {
    final normalized = normalizeText(query);
    for (final entry in AssistantPhrases.tasteSynonyms.entries) {
      if (_containsWord(normalized, normalizeText(entry.key))) {
        tokens.add(entry.value);
      }
    }
    final spans = <_MatchSpan>[];
    void collect(String phrase, int kind, String value) {
      final synonym = normalizeText(phrase);
      if (synonym.length < 3) return;
      var index = normalized.indexOf(synonym);
      while (index >= 0) {
        if (_isWholeWord(normalized, index, synonym.length)) {
          spans.add((
            start: index,
            end: index + synonym.length,
            kind: kind,
            value: value,
          ));
        }
        index = normalized.indexOf(synonym, index + 1);
      }
    }

    for (final entry in AssistantPhrases.productSynonyms.entries) {
      collect(entry.key, 0, entry.value);
    }
    // Raw menu names too ("i want latte" must find Latte even in Latin).
    for (final product in AssistantSnapshot.current.products) {
      collect(
        AssistantSnapshot.canonicalName(product),
        0,
        AssistantSnapshot.canonicalName(product),
      );
      if (product.name != AssistantSnapshot.canonicalName(product)) {
        collect(product.name, 0, AssistantSnapshot.canonicalName(product));
      }
    }
    for (final entry in AssistantPhrases.categoryBoosts.entries) {
      collect(entry.key, 1, entry.key);
    }
    spans.sort((a, b) => (b.end - b.start).compareTo(a.end - a.start));
    final accepted = <_MatchSpan>[];
    for (final span in spans) {
      var overlaps = false;
      for (final taken in accepted) {
        if (span.start < taken.end && taken.start < span.end) {
          overlaps = true;
          break;
        }
      }
      if (!overlaps) accepted.add(span);
    }
    final wanted = <String>{};
    final categories = <String>{};
    for (final span in accepted) {
      if (span.kind == 0) {
        if (span.value == 'coffee') {
          tokens.add('coffee');
        } else {
          wanted.add(span.value);
        }
      } else {
        categories.addAll(
          AssistantPhrases.categoryBoosts[span.value] ?? const {},
        );
      }
    }
    // Typo recovery: a misspelled product token ("لاتي" / "latteh") that did
    // not match any exact span still resolves to the closest menu name.
    for (final token in tokens) {
      if (token.length < 4) continue;
      final candidates = AssistantSnapshot.current.products.map(
        AssistantSnapshot.canonicalName,
      );
      final match = closestMatch(token, candidates);
      if (match != null) wanted.add(match);
    }
    return (wanted: wanted, categories: categories);
  }

  /// True when the answer to this question would go stale.
  ///
  /// The customer's own order, the cart and the prices change; an answer
  /// about them must never be remembered and served to the next customer.
  static bool isPerishableQuestion(String query) {
    if (asksPrice(query)) return true;
    final intent = detectIntent(query);
    return const {
      AssistantIntent.orderStatus,
      AssistantIntent.cancelOrder,
      AssistantIntent.payNow,
      AssistantIntent.payCash,
    }.contains(intent);
  }

  static bool _containsWord(String normalized, String phrase) {
    if (phrase.length < 3) return false;
    var index = normalized.indexOf(phrase);
    while (index >= 0) {
      if (_isWholeWord(normalized, index, phrase.length)) return true;
      index = normalized.indexOf(phrase, index + 1);
    }
    return false;
  }

  static AssistantAnswer _orderStatus({bool arabic = false}) {
    final orders = AssistantSnapshot.current.orders;
    final active = orders
        .where((order) => order.status.name == 'active')
        .toList();
    final delivered = orders
        .where((order) => order.status.name == 'completed')
        .toList();
    if (active.isEmpty && delivered.isEmpty) {
      return AssistantAnswer(
        text: arabic ? 'ما عندك طلبات بعد.' : 'You have no orders yet.',
        topic: 'orders',
        sourceId: 'orders-empty',
      );
    }
    final lines = [
      ...active.map(
        arabic
            ? AssistantGreetings.orderStatusLineAr
            : AssistantGreetings.orderStatusLine,
      ),
      ...delivered
          .take(2)
          .map(
            arabic
                ? AssistantGreetings.orderStatusLineAr
                : AssistantGreetings.orderStatusLine,
          ),
    ];
    return AssistantAnswer(
      text: arabic
          ? '${lines.join(' ')} افتح طلباتي للمتابعة لحظة بلحظة.'
          : '${lines.join(' ')} Open My Orders for live tracking.',
      topic: 'orders',
      sourceId: 'orders-status',
      destination: AssistantDestination.orders,
      navigateLabel: arabic ? 'طلباتي' : 'My Orders',
    );
  }

  // ==================== Conversational ordering ====================

  /// True when the sentence asks what something costs.
  ///
  /// Public because the answer is not only for pricing: whether a price is
  /// being asked about a named menu item is what lets the assistant answer
  /// from live data instead of handing the question to the language model.
  static bool asksPrice(String query) {
    final normalized = normalizeText(query);
    // Short markers need whole-word match ("كم" lives inside "كمان").
    if (normalized.split(' ').contains('كم')) return true;
    const markers = [
      'بكام',
      'بكم',
      'سعر',
      'اسعار',
      'how much',
      'total',
      'الحساب',
      'فاتوره',
      'التوتال',
      'يكلف',
      'هيكلف',
      'price',
      'cost',
    ];
    for (final marker in markers) {
      if (normalized.contains(normalizeText(marker))) return true;
    }
    return false;
  }

  /// True when the question is about coupons and discounts.
  ///
  /// "كم السعر؟" is a price question; "كم العروض؟" is a coupon question. The
  /// two were both answered with the coupon page, because the coupon intent
  /// claimed the "كم".
  static bool _mentionsCoupons(String query) {
    final normalized = normalizeText(query);
    const markers = [
      'عروض',
      'عرض',
      'كوبون',
      'كوبونات',
      'خصم',
      'تخفيض',
      'برومو',
      'discount',
      'offer',
      'promo',
      'coupon',
    ];
    for (final marker in markers) {
      if (normalized.contains(normalizeText(marker))) return true;
    }
    return false;
  }

  /// The products the conversation is currently about.
  ///
  /// The order in progress comes first: it is the most specific thing the
  /// customer and the bot are talking about. After that it is whatever is on
  /// screen — the last suggestion.
  static List<ProductModel> _contextProducts(AssistantMemory memory) {
    final products = <ProductModel>[];
    void add(String id) {
      final product = _productById(id);
      if (product == null) return;
      if (products.any((existing) => existing.id == product.id)) return;
      products.add(product);
    }

    for (final item in memory.draft.items) {
      add(item.productId);
    }
    for (final id in memory.lastSuggestedIds) {
      add(id);
    }
    return products;
  }

  /// True for a question about how a drink can be made ("فيه سكر اقل؟",
  /// "ينفع كبير؟", "من غير سكر").
  static bool _asksAboutOptions(String query) {
    final normalized = normalizeText(query);
    const markers = [
      'سكر',
      'حجم',
      'مقاس',
      'كبير',
      'صغير',
      'وسط',
      'اضافه',
      'اضافات',
      'حليب',
      'ثلج',
      'مركز',
      'sugar',
      'size',
      'large',
      'small',
      'medium',
      'extra',
      'shot',
      'cream',
      'ice',
    ];
    for (final marker in markers) {
      if (normalized.contains(normalizeText(marker))) return true;
    }
    return false;
  }

  /// The option group a question is about, or null when it names none.
  ///
  /// "فيه سكر اقل؟" is about the sugar, and listing the sizes and the extras
  /// as well only buried the answer.
  static String? _askedOptionGroup(String query) {
    final normalized = normalizeText(query);
    const byGroup = <String, List<String>>{
      'sugar': ['سكر', 'sugar', 'حلو', 'sweet'],
      'size': [
        'حجم',
        'مقاس',
        'كبير',
        'صغير',
        'وسط',
        'size',
        'large',
        'small',
        'medium',
      ],
      'extras': [
        'اضافه',
        'اضافات',
        'شيبس',
        'حليب',
        'ثلج',
        'كرميه',
        'عسل',
        'extra',
        'shot',
        'cream',
        'ice',
        'syrup',
      ],
    };
    for (final entry in byGroup.entries) {
      for (final marker in entry.value) {
        if (normalized.contains(normalizeText(marker))) return entry.key;
      }
    }
    return null;
  }

  /// Answers "what can I have it with?" about the product on screen.
  ///
  /// The options come from the database, so the answer lists what the shop
  /// actually offers instead of guessing.
  static AssistantAnswer? _contextOptionsAnswer(
    String query,
    List<ProductModel> context, {
    required bool arabic,
  }) {
    if (context.isEmpty) return null;
    if (!_asksAboutOptions(query)) return null;
    final product = context.first;
    final groups = AssistantSnapshot.current.optionsFor(product.id);
    if (groups.isEmpty) return null;
    final asked = _askedOptionGroup(query);
    final lines = <String>[];
    for (final group in groups) {
      // Only the group the question is about, unless it named none.
      if (asked != null && group.code != asked) continue;
      final values = group.values
          .map(
            (value) => arabic
                ? (value.nameAr.trim().isNotEmpty ? value.nameAr : value.code)
                : (value.nameEn.trim().isNotEmpty ? value.nameEn : value.code),
          )
          .toList();
      if (values.isEmpty) continue;
      final groupName = arabic
          ? (group.nameAr.trim().isNotEmpty ? group.nameAr : group.code)
          : (group.nameEn.trim().isNotEmpty ? group.nameEn : group.code);
      lines.add('$groupName: ${values.join('، ')}');
    }
    if (lines.isEmpty) return null;
    return AssistantAnswer(
      text: arabic
          ? '${AssistantSnapshot.canonicalName(product)} متاح بـ ${lines.join('، و')}.'
          : '${AssistantSnapshot.canonicalName(product)} comes with ${lines.join(', and ')}.',
      topic: 'options',
      sourceId: 'options-context',
      products: [product],
    );
  }

  /// Confirms what is on screen ("هو ده اللي رشحته؟").
  ///
  /// Without this the bot answered a new suggestion instead of confirming the
  /// one the customer was already looking at.
  static AssistantAnswer? _confirmSuggestionAnswer(
    String query,
    List<ProductModel> context, {
    required bool arabic,
  }) {
    if (context.isEmpty) return null;
    final normalized = normalizeText(query);
    const markers = [
      'هو ده اللي رشحته',
      'ده اللي رشحته',
      'هو اللي رشحته',
      'ده اللي قترحته',
      'هو اللي قترحته',
      'اللي رشحته',
      'اللي قترحته',
      'رشحته ده',
      'is that what you suggested',
      'did you suggest',
    ];
    var asks = false;
    for (final marker in markers) {
      if (normalized.contains(normalizeText(marker))) {
        asks = true;
        break;
      }
    }
    if (!asks) return null;
    final names = context.map(AssistantSnapshot.canonicalName).join('، ');
    return AssistantAnswer(
      text: arabic
          ? 'ايه، هذي اللي رشحتها لك: $names.'
          : 'Yes, those are the ones I suggested: $names.',
      topic: 'suggest',
      sourceId: 'suggest-confirm',
      products: context.take(3).toList(),
    );
  }

  /// "كم سعر اللاتيه؟" → answers with the REAL menu price (no guessing).
  ///
  /// Returns null when no product is named and nothing is on screen to refer
  /// to (other intents handle it).
  static AssistantAnswer? _productPriceAnswer(
    String query, {
    required bool arabic,
    List<ProductModel> context = const [],
  }) {
    if (!asksPrice(query)) return null;
    // A question about discounts is a coupon question, not a price one.
    if (_mentionsCoupons(query)) return null;
    final tokens = tokenize(query).toSet();
    final wanted = _expandAll(query, tokens).wanted;
    final lines = <String>[];
    final products = <ProductModel>[];
    for (final name in wanted) {
      for (final product in AssistantSnapshot.current.products) {
        if (AssistantSnapshot.canonicalName(product) == name &&
            !products.any((p) => p.id == product.id)) {
          products.add(product);
          lines.add(
            arabic
                ? '$name بـ ${Formatters.price(product.price)}'
                : '$name is ${Formatters.price(product.price)}',
          );
        }
      }
    }
    if (lines.isEmpty) {
      // No product named: the question is about the one on screen.
      if (context.isEmpty) return null;
      final product = context.first;
      products.add(product);
      lines.add(
        arabic
            ? '${AssistantSnapshot.canonicalName(product)} بـ ${Formatters.price(product.price)}'
            : '${AssistantSnapshot.canonicalName(product)} is ${Formatters.price(product.price)}',
      );
    }
    return AssistantAnswer(
      text: arabic
          ? 'الأسعار عندنا: ${lines.join('، ')}.'
          : 'Our prices: ${lines.join(', ')}.',
      topic: 'prices',
      sourceId: 'price-inquiry',
      products: products,
    );
  }

  static List<(KnowledgeArticle, double)> rankArticles(
    String query,
    AssistantMemory memory, {
    int limit = 3,
    bool arabic = false,
  }) {
    final tokens = tokenize(query);
    final normalizedQuery = normalizeText(query);
    final scored = <(KnowledgeArticle, double)>[];
    for (final article in [...appHelpKnowledge, ...coffeeKnowledge]) {
      var score = 0.0;
      // Both keyword sets are searched: the article is the same fact, and the
      // customer may write it in either language.
      for (final keyword in article.keywordsFor(arabic: arabic)) {
        final normalized = normalizeText(keyword);
        if (tokens.contains(normalized)) {
          score += 2;
          continue;
        }
        if (normalized.length < 3) continue;
        if (normalized.contains(' ')) {
          // A phrase is as specific as the whole question, and customers
          // inflect the verbs ("بتاخد" is "ياخد" with a prefix), so a phrase
          // is matched anywhere in the text.
          if (normalizedQuery.contains(normalized)) score += 3;
          continue;
        }
        // A single word only counts on a word boundary: "لاتي" is not inside
        // "لاتيه", otherwise every drink article scored an extra point for
        // every other drink.
        if (_containsWord(normalizedQuery, normalized)) score += 1;
      }
      final title = normalizeText(article.titleFor(arabic: arabic));
      if (title.length > 3 && normalizedQuery.contains(title)) {
        score += 3;
      }
      score *= memory.sourceBoost(article.id);
      if (score > 0) scored.add((article, score));
    }
    scored.sort((a, b) => b.$2.compareTo(a.$2));
    return scored.take(limit).toList();
  }

  /// Never gives up immediately: first checks for recognizable entities
  /// (a product or taste word), then closest-intent recovery for heavy
  /// typos, then the knowledge base, and only finally a varied fallback.
  /// The fallback keeps topic 'fallback' so LLM escalation still works.
  static AssistantAnswer _smartFallback(
    String query, {
    required AssistantMemory memory,
    required DateTime now,
    required Set<String> favoriteIds,
    Set<String> cartProductIds = const {},
    bool arabic = false,
  }) {
    final tokens = tokenize(query).toSet();
    final expanded = _expandAll(query, tokens);
    final wanted = expanded.wanted;
    if (wanted.isNotEmpty) {
      return _suggest(
        query,
        memory: memory,
        now: now,
        favoriteIds: favoriteIds,
        cartProductIds: cartProductIds,
        arabic: arabic,
        leadPrefix: arabic ? 'اختيار جميل. ' : 'Love that choice. ',
      );
    }
    if (expanded.categories.isNotEmpty) {
      return _suggest(
        query,
        memory: memory,
        now: now,
        favoriteIds: favoriteIds,
        cartProductIds: cartProductIds,
        arabic: arabic,
        leadPrefix: arabic ? 'تمام. ' : 'Got you. ',
      );
    }
    // "The one with chocolate and cream" → confirm with its picture.
    final ingredientHits = AssistantCatalog.current.detectIngredients(query);
    if (ingredientHits.isNotEmpty) {
      final matches = AssistantCatalog.current.matchByIngredients(
        ingredientHits,
        excludeIds: memory.dismissedIds.toSet(),
      );
      if (matches.isNotEmpty) {
        return _ingredientAnswer(matches.first, memory, arabic: arabic);
      }
      // A missing tag does not prove the ingredient is absent. Stay local and
      // explain that the database does not currently verify this detail.
      return _ingredientInfoUnavailableAnswer(
        ingredientHits.first,
        memory,
        arabic: arabic,
      );
    }
    const tasteTokens = {
      'sweet',
      'strong',
      'cheap',
      'light',
      'hot',
      'cold',
      'chocolate',
    };
    if (tokens.intersection(tasteTokens).isNotEmpty) {
      return _suggest(
        query,
        memory: memory,
        now: now,
        favoriteIds: favoriteIds,
        cartProductIds: cartProductIds,
        leadPrefix: 'Got you. ',
      );
    }
    final recovered = recoverIntent(query);
    if (recovered != null) {
      return respond(
        recovered.$1,
        query,
        memory: memory,
        now: now,
        favoriteIds: favoriteIds,
        cartProductIds: cartProductIds,
        arabic: arabic,
      );
    }
    final ranked = rankArticles(query, memory, limit: 1, arabic: arabic);
    final best = ranked.isEmpty ? null : ranked.first.$1;
    final bestScore = ranked.isEmpty ? 0.0 : ranked.first.$2;
    if (best != null && bestScore >= 2) {
      return AssistantAnswer(
        // The article is answered in the customer's own language.
        text: best.bodyFor(arabic: arabic),
        topic: best.topic,
        sourceId: best.id,
      );
    }

    return AssistantAnswer(
      text: AssistantComposer.pick(
        arabic ? AssistantComposer.fallbackAr : AssistantComposer.fallback,
        memory.totalChats,
      ),
      topic: 'fallback',
    );
  }
}
