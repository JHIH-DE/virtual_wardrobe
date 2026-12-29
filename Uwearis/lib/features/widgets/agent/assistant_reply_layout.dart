import 'package:flutter/painting.dart';

import '../../../app/theme/app_text_styles.dart';
import '../../../data/assistant.dart';
import '../../pages/wardrobe/create_outfit_selection.dart';

/// Part of a reply: some of its text, and the cards shown right under it.
typedef AssistantReplySection = ({String text, List<AssistantCard> cards});

/// Splits a reply suggesting several combinations so each one's garments
/// follow the text about it. The backend doesn't say which text a card
/// belongs to, only sends them in the same order: they are paired when the
/// text names as many combinations as there are cards. Otherwise all cards
/// stay under the text. A closing line about saved outfits keeps those
/// outfits under it, after everything else.
List<AssistantReplySection> assistantReplySections(AssistantMessage message) {
  final text = message.text.trim();
  final cards = message.cards;
  final partial = message.status != AssistantMessageStatus.complete;
  final outfits = cards.whereType<AssistantOutfitsCard>().toList();
  final lastLine = text.lastIndexOf('\n') + 1;
  if (outfits.isNotEmpty &&
      cards.any(isAssistantCombination) &&
      lastLine > 0 &&
      _savedOutfits.hasMatch(text.substring(lastLine))) {
    return [
      ..._combinationSections(text.substring(0, lastLine).trim(), [
        for (final card in cards)
          if (card is! AssistantOutfitsCard) card,
      ], partial: partial),
      (text: text.substring(lastLine), cards: outfits),
    ];
  }
  return _combinationSections(text, cards, partial: partial);
}

/// [partial]: a reply still being written, or cut off, may not name all its
/// combinations yet.
List<AssistantReplySection> _combinationSections(
  String text,
  List<AssistantCard> cards, {
  required bool partial,
}) {
  final whole = [(text: text, cards: cards)];
  final combinations = cards.where(isAssistantCombination).length;
  if (combinations < 2 || text.isEmpty) return whole;

  final lines = text.split('\n');
  List<int>? starts;
  for (final pattern in [_ordinalLine, _boldLine, _bold]) {
    final found = [
      for (final (i, line) in lines.indexed)
        if (pattern.hasMatch(line)) i,
    ];
    if (found.length == combinations ||
        (partial && found.isNotEmpty && found.length < combinations)) {
      starts = found;
      break;
    }
  }
  if (starts == null) return whole;

  final groups = <List<AssistantCard>>[];
  final rest = <AssistantCard>[];
  for (final card in cards) {
    if (isAssistantCombination(card)) {
      groups.add([card]);
    } else {
      final group = groups.reversed
          .where(
            (g) => opensAssistantCombination(
              card,
              g.first as AssistantGarmentsCard,
            ),
          )
          .firstOrNull;
      (group ?? rest).add(card);
    }
  }

  String join(int from, int to) => lines.sublist(from, to).join('\n').trim();
  final lastEnd = _paragraphEnd(lines, starts.last);
  final intro = join(0, starts.first);
  final outro = join(lastEnd, lines.length);
  final unplaced = [...groups.skip(starts.length).expand((g) => g), ...rest];
  return [
    if (intro.isNotEmpty) (text: intro, cards: const []),
    for (final (i, start) in starts.indexed)
      (
        text: join(start, i + 1 < starts.length ? starts[i + 1] : lastEnd),
        cards: groups[i],
      ),
    if (outro.isNotEmpty || unplaced.isNotEmpty) (text: outro, cards: unplaced),
  ];
}

/// Garments sent together are one combination; a garment on its own isn't.
bool isAssistantCombination(AssistantCard card) =>
    card is AssistantGarmentsCard && card.garments.length > 1;

/// Whether [card]'s garments can be worn together as one outfit, unlike a
/// list of, say, jackets, and all fit in Create Outfit.
bool isAssistantWearable(AssistantGarmentsCard card) {
  int count(String category) =>
      card.garments.where((g) => g.category == category).length;
  final onePieces = count('One-piece');
  final bottoms = count('Bottom');
  return isAssistantCombination(card) &&
      count('Top') <= OutfitSelection.maxTops &&
      count('Outer') <= 1 &&
      count('Shoes') <= 1 &&
      count('Accessory') + count('Socks') <= OutfitSelection.maxAccessories &&
      (onePieces == 1
          ? bottoms == 0
          : onePieces == 0 && bottoms == 1 && count('Top') > 0);
}

/// Whether [card] opens Create Outfit with garments of [garments].
bool opensAssistantCombination(
  AssistantCard card,
  AssistantGarmentsCard garments,
) =>
    card is AssistantNavigateCard &&
    card.screen == AssistantScreen.createOutfit &&
    card.garmentIds.isNotEmpty &&
    {for (final g in garments.garments) g.id}.containsAll(card.garmentIds);

/// [text] with its `**bold**` parts in bold.
TextSpan assistantReplySpan(String text) {
  final spans = <TextSpan>[];
  var end = 0;
  for (final match in _bold.allMatches(text)) {
    spans
      ..add(TextSpan(text: text.substring(end, match.start)))
      ..add(TextSpan(text: match[1], style: AppTextStyle.bold16));
    end = match.end;
  }
  spans.add(TextSpan(text: text.substring(end)));
  return TextSpan(style: AppTextStyle.regular16, children: spans);
}

final _bold = RegExp(r'\*\*(\S(?:.*?\S)?)\*\*');
final _savedOutfits = RegExp(r'儲存|已存|\bsaved\b', caseSensitive: false);
final _boldLine = RegExp(r'^\s*(?:[-*•]\s+)?\*\*\S');
final _ordinalLine = RegExp(
  r'^[\s#*•-]*(?:第\s*[一二三1-3]\s*[套組種個款]'
  r'|(?:穿搭|搭配|風格|造型|方案)\s*[一二三1-3]'
  r'|[1-3][.、)]'
  r'|(?:look|outfit|option|combination)\s*[1-3]\b'
  r'|(?:the\s+)?(?:first|second|third)\b)',
  caseSensitive: false,
);

/// The line after the paragraph at [start]; a title standing on its own
/// takes the paragraph below it too.
int _paragraphEnd(List<String> lines, int start) {
  bool blank(int i) => lines[i].trim().isEmpty;
  var i = start + 1;
  final line = lines[start].trim();
  if (line.endsWith('**') || line.startsWith('#')) {
    while (i < lines.length && blank(i)) {
      i++;
    }
  }
  while (i < lines.length && !blank(i)) {
    i++;
  }
  return i;
}
