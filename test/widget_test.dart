import 'package:blackjack/logic/grader.dart';
import 'package:blackjack/logic/card.dart';
import 'package:blackjack/logic/shoe.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('correctActionFor splits aces', () {
    final hand = PlayerHand([
      PlayingCard(Rank.ace, Suit.spades),
      PlayingCard(Rank.ace, Suit.hearts),
    ], 1);
    final dealer = PlayingCard(Rank.six, Suit.clubs);
    expect(correctActionFor(hand, dealer), 'SPLIT');
  });

  test('correctInsuranceAction declines', () {
    expect(correctInsuranceAction(), 'NO_INS');
  });

  test('resolvePlayableAction falls back when cannot double', () {
    expect(resolvePlayableAction('D', canDouble: false), 'H');
    expect(resolvePlayableAction('Ds', canDouble: false), 'S');
    expect(resolvePlayableAction('D', canDouble: true), 'D');
  });
}
