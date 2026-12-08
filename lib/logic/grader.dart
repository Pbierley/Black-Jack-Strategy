import 'package:blackjack/logic/card.dart';
import 'package:blackjack/logic/shoe.dart';
import 'package:blackjack/models/house_rules.dart';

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

/// Rule-aware basic-strategy action for [hand] vs [dealerUpcard].
///
/// Returns 'H', 'S', 'D', 'Ds', 'SPLIT', 'SURR', or 'S' when already 21.
String correctActionFor(
  PlayerHand hand,
  PlayingCard dealerUpcard, {
  required HouseRules rules,
  bool canDouble = true,
  bool canSplit = true,
  bool canSurrender = false,
}) {
  final dealerKey = dealerKeyFor(dealerUpcard);
  final total = hand.total;
  if (total > 21) return 'S';
  if (total == 21) return 'S';

  // Late surrender before other actions when allowed on this two-card hand.
  if (canSurrender &&
      rules.lateSurrender &&
      hand.cards.length == 2 &&
      !hand.fromSplit &&
      !isSoftHand(hand.cards) &&
      _shouldSurrender(total, dealerKey, rules)) {
    return 'SURR';
  }

  if (canSplit &&
      hand.cards.length == 2 &&
      hand.cards[0].rank.blackjackValue ==
          hand.cards[1].rank.blackjackValue) {
    final pairValue = hand.cards[0].rank.blackjackValue;
    if (basicStrategySplit(pairValue, dealerKey)) return 'SPLIT';
  }

  String code;
  if (isSoftHand(hand.cards)) {
    code = _softAction(total - 11, dealerKey, rules);
  } else {
    code = basicStrategyHard(total, dealerKey);
  }

  return _applyDoubleRestrictions(code, hand: hand, rules: rules, canDouble: canDouble);
}

bool _shouldSurrender(int total, String dealerKey, HouseRules rules) {
  // Classic late-surrender chart (more aggressive under H17 vs Ace).
  if (total == 16 && ['9', '10', 'A'].contains(dealerKey)) return true;
  if (total == 15 && dealerKey == '10') return true;
  if (rules.soft17 == Soft17Rule.hit && total == 15 && dealerKey == 'A') {
    return true;
  }
  return false;
}

/// Soft totals with a small H17 overlay for known S17→H17 differences.
String _softAction(int other, String dealerKey, HouseRules rules) {
  if (rules.soft17 == Soft17Rule.hit) {
    // Soft 18 (A,7): against Ace, H17 charts prefer hit rather than stand.
    if (other == 7 && dealerKey == 'A') return 'H';
    // Soft 19 (A,8): double vs 6 under many H17 charts when allowed.
    if (other == 8 && dealerKey == '6') return 'Ds';
  }
  return basicStrategySoft(other, dealerKey);
}

String _applyDoubleRestrictions(
  String code, {
  required PlayerHand hand,
  required HouseRules rules,
  required bool canDouble,
}) {
  if (code != 'D' && code != 'Ds') return code;
  if (!canDouble) return resolvePlayableAction(code, canDouble: false);
  if (hand.fromSplit && !rules.doubleAfterSplit) {
    return resolvePlayableAction(code, canDouble: false);
  }
  if (!rules.allowsDoubleOnTotal(hand.total)) {
    return resolvePlayableAction(code, canDouble: false);
  }
  return code;
}

/// Basic strategy always declines insurance (count deviations aside).
String correctInsuranceAction() => 'NO_INS';

/// Maps chart codes to the playable action the player is expected to take
/// given whether doubling / surrender is currently available.
String resolvePlayableAction(
  String chartCode, {
  required bool canDouble,
  bool canSurrender = false,
}) {
  switch (chartCode) {
    case 'D':
      return canDouble ? 'D' : 'H';
    case 'Ds':
      return canDouble ? 'D' : 'S';
    case 'SURR':
      return canSurrender ? 'SURR' : 'H';
    default:
      return chartCode;
  }
}

bool isPlayerActionCorrect({
  required String playerAction,
  required String chartCode,
  required bool canDouble,
  bool canSurrender = false,
}) {
  final expected = resolvePlayableAction(
    chartCode,
    canDouble: canDouble,
    canSurrender: canSurrender,
  );
  if (playerAction == expected) return true;
  if (playerAction == 'D' && (chartCode == 'D' || chartCode == 'Ds')) {
    return true;
  }
  if (playerAction == 'SURR' && chartCode == 'SURR') return true;
  return false;
}
