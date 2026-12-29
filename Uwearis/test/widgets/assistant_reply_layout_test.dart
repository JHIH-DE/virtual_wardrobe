import 'package:flutter_test/flutter_test.dart';
import 'package:uwearis/data/assistant.dart';
import 'package:uwearis/features/widgets/agent/assistant_reply_layout.dart';

AssistantGarmentsCard _garments(List<int> ids) =>
    AssistantGarmentsCard([for (final id in ids) AssistantGarment(id: id)]);

void main() {
  final a = _garments([1, 2]);
  final b = _garments([1, 3]);

  List<AssistantReplySection> sections(
    String text,
    List<AssistantCard> cards, {
    AssistantMessageStatus status = AssistantMessageStatus.complete,
  }) => assistantReplySections(
    AssistantMessage(
      id: 1,
      role: AssistantRole.model,
      text: text,
      status: status,
      cards: cards,
    ),
  );

  /// Each section as its text and the positions of its cards in [cards].
  List<String> outline(
    List<AssistantReplySection> sections,
    List<AssistantCard> cards,
  ) => [
    for (final s in sections)
      '${s.text} ${[for (final c in s.cards) cards.indexOf(c)]}',
  ];

  test('pairs combinations with ordinals, bold titles or bold names', () {
    for (final (one, two) in [
      ('第一套是**休閒風**，俐落。', '第二套是**街頭風**，率性。'),
      ('1. Smart casual', '2. Street'),
      ('The first is smart.', 'The second is relaxed.'),
      ('**Smart**\nClean lines.', '**Street**\nRelaxed.'),
      ('**Smart**\n\nClean lines.', '**Street**\n\nRelaxed.'),
      ('Go **smart** with chinos.', 'Go **street** with jeans.'),
    ]) {
      expect(
        outline(sections('Intro:\n\n$one\n\n$two\n\nEnjoy!', [a, b]), [a, b]),
        ['Intro: []', '$one [0]', '$two [1]', 'Enjoy! []'],
      );
    }
  });

  test('bold in the intro doesn\'t count when ordinals match', () {
    final result = sections('Your **polo**:\n第一套俐落\n第二套率性', [a, b]);
    expect(outline(result, [a, b]), [
      'Your **polo**: []',
      '第一套俐落 [0]',
      '第二套率性 [1]',
    ]);
  });

  test('a Create Outfit button follows its combination, others go last', () {
    const createA = AssistantNavigateCard(
      screen: AssistantScreen.createOutfit,
      garmentIds: [1, 2],
    );
    const closet = AssistantNavigateCard(screen: AssistantScreen.closet);
    final cards = <AssistantCard>[a, b, createA, closet];
    expect(outline(sections('1. A\n\n2. B', cards), cards), [
      '1. A [0, 2]',
      '2. B [1]',
      ' [3]',
    ]);
  });

  test('keeps the cards under the text when they can\'t be paired', () {
    for (final (text, cards) in [
      ('Two looks for you.', [a, b]),
      ('1. A\n2. B\n3. C', [a, b]),
      ('1. A', [a, b]),
      ('1. A\n2. B', [a]),
      (
        '1. A\n2. B',
        [
          _garments([1]),
          _garments([2]),
        ],
      ),
      ('', [a, b]),
    ]) {
      final result = sections(text, cards);
      expect(result.single.text, text);
      expect(result.single.cards, cards);
    }
  });

  test('a closing line about saved outfits keeps them under it', () {
    const saved = AssistantOutfitsCard([
      AssistantOutfit(id: 7, groupId: 8, name: 'Workwear'),
    ]);
    const closet = AssistantNavigateCard(screen: AssistantScreen.closet);
    const line = '另外，你也有一套已儲存的穿搭可以作為參考。';
    final two = <AssistantCard>[saved, a, b, closet];
    expect(outline(sections('1. A\n\n2. B\n\n$line', two), two), [
      '1. A [1]',
      '2. B [2]',
      ' [3]',
      '$line [0]',
    ]);
    final one = <AssistantCard>[a, saved];
    expect(outline(sections('Try this.\n\n$line', one), one), [
      'Try this. [0]',
      '$line [1]',
    ]);
    final only = <AssistantCard>[saved];
    expect(outline(sections('Hi.\n\n$line', only), only), ['Hi.\n\n$line [0]']);
  });

  test('a reply still being written pairs what it has named so far', () {
    final result = sections('1. A', [
      a,
      b,
    ], status: AssistantMessageStatus.streaming);
    expect(outline(result, [a, b]), ['1. A [0]', ' [1]']);
  });

  test('garments make an outfit by category', () {
    AssistantGarmentsCard card(List<String> categories) =>
        AssistantGarmentsCard([
          for (final (i, c) in categories.indexed)
            AssistantGarment(id: i, category: c),
        ]);
    for (final categories in [
      ['Outer', 'Top', 'Bottom', 'Shoes', 'Accessory'],
      ['Top', 'Top', 'Bottom'],
      ['One-piece', 'Shoes'],
    ]) {
      expect(isAssistantWearable(card(categories)), isTrue);
    }
    for (final categories in [
      ['Outer', 'Outer'],
      ['Top', 'Top', 'Shoes'],
      ['Top', 'Bottom', 'Bottom'],
      ['Top', 'Bottom', 'Shoes', 'Shoes'],
      ['One-piece'],
      ['Top', 'Top', 'Top', 'Bottom'],
      ['Top', 'Bottom', 'Outer', 'Outer'],
      ['Top', 'Bottom', 'Socks', for (var i = 0; i < 4; i++) 'Accessory'],
    ]) {
      expect(isAssistantWearable(card(categories)), isFalse);
    }
  });

  test('bold marks aren\'t shown; an unclosed one stays as typed', () {
    expect(assistantReplySpan('a **b** c **d').toPlainText(), 'a b c **d');
  });
}
