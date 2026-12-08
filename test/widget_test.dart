import 'package:blackjack/logic/grader.dart';
import 'package:blackjack/logic/card.dart';
import 'package:blackjack/logic/shoe.dart';
import 'package:blackjack/models/house_rules.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('correctActionFor splits aces', () {
    final hand = PlayerHand([
      PlayingCard(Rank.ace, Suit.spades),
      PlayingCard(Rank.ace, Suit.hearts),
    ], 1);
    final dealer = PlayingCard(Rank.six, Suit.clubs);
    expect(
      correctActionFor(hand, dealer, rules: HouseRules.defaults),
      'SPLIT',
    );
  });

  test('correctInsuranceAction declines', () {
    expect(correctInsuranceAction(), 'NO_INS');
  });

  test('resolvePlayableAction falls back when cannot double', () {
    expect(resolvePlayableAction('D', canDouble: false), 'H');
    expect(resolvePlayableAction('Ds', canDouble: false), 'S');
    expect(resolvePlayableAction('D', canDouble: true), 'D');
  });

  test('late surrender returns SURR when allowed', () {
    final hand = PlayerHand([
      PlayingCard(Rank.ten, Suit.spades),
      PlayingCard(Rank.six, Suit.hearts),
    ], 1);
    final dealer = PlayingCard(Rank.ten, Suit.clubs);
    final rules = HouseRules.defaults.copyWith(lateSurrender: true);
    expect(
      correctActionFor(
        hand,
        dealer,
        rules: rules,
        canSurrender: true,
      ),
      'SURR',
    );
  });

  test('blackjack payout multipliers', () {
    expect(HouseRules.defaults.blackjackPayoutMultiplier, 1.5);
    expect(
      HouseRules.defaults
          .copyWith(blackjackPayout: BlackjackPayout.sixToFive)
          .blackjackPayoutMultiplier,
      1.2,
    );
  });

  test('insurance cost half vs full', () {
    expect(HouseRules.defaults.insuranceCostFor(10), 5);
    expect(
      HouseRules.defaults
          .copyWith(insuranceBetSize: InsuranceBetSize.full)
          .insuranceCostFor(10),
      10,
    );
  });

  test('double restriction blocks soft doubles outside range', () {
    final hand = PlayerHand([
      PlayingCard(Rank.ace, Suit.spades),
      PlayingCard(Rank.two, Suit.hearts),
    ], 1); // soft 13
    final dealer = PlayingCard(Rank.five, Suit.clubs);
    final rules = HouseRules.defaults.copyWith(
      doubleOn: DoubleRestriction.tenEleven,
    );
    // Chart wants D vs 5, but restriction forces Hit.
    expect(
      correctActionFor(hand, dealer, rules: rules, canDouble: true),
      'H',
    );
  });
}
