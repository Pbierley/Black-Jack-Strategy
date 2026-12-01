import 'package:blackjack/logic/card.dart';
import 'package:blackjack/logic/shoe.dart';

String dealerKeyFor(PlayingCard upcard) =>
    upcard.rank == Rank.ace ? 'A' : upcard.rank.blackjackValue.toString();

String handKeyFor(PlayerHand hand) {
  if (hand.cards.length == 2 &&
      hand.cards[0].rank.blackjackValue == hand.cards[1].rank.blackjackValue) {
    return 'PAIR${hand.cards[0].rank.blackjackValue}';
  }
  if (isSoftHand(hand.cards)) return 'SOFT${hand.total}';
  return '${hand.total}';
}

/// Flat basic-strategy action for [hand] vs [dealerUpcard].
/// Returns 'H', 'S', 'D', 'Ds', 'SPLIT', or 'S' when already 21.
String correctActionFor(PlayerHand hand, PlayingCard dealerUpcard) {
  final dealerKey = dealerKeyFor(dealerUpcard);
  final total = hand.total;
  if (total > 21) return 'S';
  if (total == 21) return 'S';

  if (hand.cards.length == 2 &&
      hand.cards[0].rank.blackjackValue ==
          hand.cards[1].rank.blackjackValue) {
    final pairValue = hand.cards[0].rank.blackjackValue;
    if (basicStrategySplit(pairValue, dealerKey)) return 'SPLIT';
  }

  if (isSoftHand(hand.cards)) {
    return basicStrategySoft(total - 11, dealerKey);
  }
  final code = basicStrategyHard(total, dealerKey);
  // Surrender isn't offered — treat SURR notes as Hit for grading.
  return code;
}

/// Basic strategy always declines insurance.
String correctInsuranceAction() => 'NO_INS';

/// Maps chart codes to the playable action the player is expected to take
/// given whether doubling is currently available.
String resolvePlayableAction(
  String chartCode, {
  required bool canDouble,
}) {
  switch (chartCode) {
    case 'D':
      return canDouble ? 'D' : 'H';
    case 'Ds':
      return canDouble ? 'D' : 'S';
    case 'SURR':
      return 'H';
    default:
      return chartCode;
  }
}

bool isPlayerActionCorrect({
  required String playerAction,
  required String chartCode,
  required bool canDouble,
}) {
  final expected = resolvePlayableAction(chartCode, canDouble: canDouble);
  if (playerAction == expected) return true;
  // Doubling when the chart says D/Ds is always correct.
  if (playerAction == 'D' && (chartCode == 'D' || chartCode == 'Ds')) {
    return true;
  }
  return false;
}
