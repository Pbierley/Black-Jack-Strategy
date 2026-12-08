import 'package:blackjack/logic/grader.dart';
import 'package:blackjack/logic/UI.dart';
import 'package:blackjack/logic/card.dart';
import 'package:blackjack/logic/shoe.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('bankroll changes as unit chips reach the bank', (tester) async {
    Widget gameUI({
      required double bankroll,
      required List<BankrollTransfer> transfers,
      required String message,
    }) {
      return MaterialApp(
        home: Scaffold(
          body: UI(
            key: const ValueKey('game'),
            playerHands: const [],
            activeHandIndex: 0,
            dealerHand: const [],
            bankroll: bankroll,
            committedWagers: 0,
            isRoundActive: false,
            bankrollTransfers: transfers,
            currentBet: 1,
            message: message,
            shoe: Shoe(),
            isBetting: false,
            isPlayerTurn: false,
            isInsuranceOffer: false,
            insuranceCost: 0,
            canInsure: false,
            onTakeInsurance: () {},
            onDeclineInsurance: () {},
            canDeal: false,
            canAct: false,
            canDouble: false,
            canSplit: false,
            onIncreaseBet: () {},
            onDecreaseBet: () {},
            onDeal: () {},
            onHit: () {},
            onStand: () {},
            onDouble: () {},
            onSplit: () {},
            hintText: () => '',
            onHintUsed: () {},
            onRestart: () {},
            showAids: false,
          ),
        ),
      );
    }

    await tester.pumpWidget(
      gameUI(bankroll: 10, transfers: const [], message: 'Ready'),
    );
    await tester.pumpAndSettle();

    await tester.pumpWidget(
      gameUI(
        bankroll: 11,
        transfers: const [
          BankrollTransfer(id: 1, lineIndex: 0, amount: 1, isGain: true),
        ],
        message: 'You win! +1',
      ),
    );
    expect(find.text('Bankroll: 10 units'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('Bankroll: 11 units'), findsOneWidget);

    await tester.pumpWidget(
      gameUI(
        bankroll: 10,
        transfers: const [
          BankrollTransfer(id: 2, lineIndex: 0, amount: 1, isGain: false),
        ],
        message: 'You lose. -1',
      ),
    );
    await tester.pump();
    expect(find.text('Bankroll: 10 units'), findsOneWidget);
  });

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
