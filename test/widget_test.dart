import 'package:blackjack/logic/grader.dart';
import 'package:blackjack/logic/UI.dart';
import 'package:blackjack/logic/card.dart';
import 'package:blackjack/logic/shoe.dart';
import 'package:blackjack/models/house_rules.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playing_cards/playing_cards.dart' as pcw;

void main() {
  testWidgets('middle action controls do not resize cards', (tester) async {
    tester.view.physicalSize = const Size(800, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final hands = [
      PlayerHand([
        PlayingCard(Rank.eight, Suit.spades),
        PlayingCard(Rank.eight, Suit.hearts),
      ], 5),
    ];
    final dealerHand = [PlayingCard(Rank.six, Suit.clubs)];
    final shoe = Shoe();
    var dealClicks = 0;
    final betIncrements = <int>[];
    var allInClicks = 0;

    Widget gameUI({required bool isBetting, required bool showSplit}) {
      return MaterialApp(
        home: Scaffold(
          body: UI(
            key: const ValueKey('game'),
            playerHands: hands,
            activeHandIndex: 0,
            dealerHand: dealerHand,
            bankroll: 100,
            committedWagers: 5,
            isRoundActive: !isBetting,
            bankrollTransfers: const [],
            currentBet: 5,
            message: 'Your move',
            shoe: shoe,
            isBetting: isBetting,
            isPlayerTurn: true,
            isInsuranceOffer: false,
            insuranceCost: 0,
            canInsure: false,
            onTakeInsurance: () {},
            onDeclineInsurance: () {},
            canDeal: isBetting,
            canAct: true,
            canDouble: true,
            canSplit: showSplit,
            showSplit: showSplit,
            onIncreaseBet: () {},
            onDecreaseBet: () {},
            onIncreaseBetBy: betIncrements.add,
            onAllIn: () => allInClicks++,
            onDeal: () => dealClicks++,
            onHit: () {},
            onStand: () {},
            onDouble: () {},
            onSplit: () {},
            hintText: () => '',
            onHintUsed: () {},
            onRestart: () {},
            showAids: true,
          ),
        ),
      );
    }

    await tester.pumpWidget(gameUI(isBetting: false, showSplit: true));
    await tester.pump();
    final cardFinder = find.byType(pcw.PlayingCardView);
    final originalSizes = [
      for (var i = 0; i < cardFinder.evaluate().length; i++)
        tester.getSize(cardFinder.at(i)),
    ];

    await tester.pumpWidget(gameUI(isBetting: true, showSplit: false));
    await tester.pump();
    final updatedSizes = [
      for (var i = 0; i < cardFinder.evaluate().length; i++)
        tester.getSize(cardFinder.at(i)),
    ];
    expect(updatedSizes, originalSizes);
    final cardCenters = [
      for (var i = 0; i < cardFinder.evaluate().length; i++)
        tester.getCenter(cardFinder.at(i)).dx,
    ];
    expect(cardCenters[0], closeTo(400, 1));
    expect((cardCenters[1] + cardCenters[2]) / 2, closeTo(400, 1));
    final dealLabel = find.text('Deal').last;
    await tester.tap(find.text('Deal').last);
    expect(dealClicks, 1);
    await tester.tap(find.text('+20'));
    await tester.tap(find.text('+50'));
    await tester.tap(find.text('All In'));
    expect(betIncrements, [20, 50]);
    expect(allInClicks, 1);
    // Deal sits to the right of the centered chip stack.
    expect(tester.getCenter(dealLabel).dx, greaterThan(400));
    expect(
      tester.getCenter(find.text('Place a bet then deal')).dx,
      greaterThan(400),
    );

    final actionRowY = [
      for (final label in ['Hit', 'Stand', 'Double'])
        tester.getCenter(find.text(label)).dy,
    ];
    expect(actionRowY[0], closeTo(actionRowY[1], 1));
    expect(actionRowY[1], closeTo(actionRowY[2], 1));
    final utilityRowY = [
      tester.getCenter(find.text('Hint')).dy,
      tester.getCenter(find.text('Strategy Sheet')).dy,
    ];
    expect(utilityRowY[0], closeTo(utilityRowY[1], 1));
    expect(utilityRowY[0], greaterThan(actionRowY[2]));
    expect(
      tester.getCenter(find.text('Restart Game')).dy,
      greaterThan(utilityRowY[0]),
    );

    // Count readout stays on the right; shoe image is gone.
    expect(tester.getCenter(find.textContaining('Cards:')).dx, greaterThan(500));
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Image &&
            widget.image is AssetImage &&
            (widget.image as AssetImage).assetName == 'lib/assets/Shoe.png',
      ),
      findsNothing,
    );

    tester.view.physicalSize = const Size(360, 700);
    await tester.pumpWidget(gameUI(isBetting: false, showSplit: true));
    await tester.pump();
    final mobileDealerCard = tester.getRect(
      find.byType(pcw.PlayingCardView).first,
    );
    final shoeInfoLabels = [
      find.textContaining('Cards:'),
      find.textContaining('Running:'),
      find.textContaining('True:'),
    ];
    // On phones the count sits above the dealer, fully inside the viewport.
    for (final label in shoeInfoLabels) {
      final rect = tester.getRect(label);
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.right, lessThanOrEqualTo(360));
      expect(
        rect.bottom,
        lessThanOrEqualTo(mobileDealerCard.top + 1),
        reason:
            'Shoe label $rect should sit above dealer card $mobileDealerCard',
      );
    }
    expect(
      tester.getTopLeft(shoeInfoLabels[2]).dy,
      greaterThan(tester.getTopLeft(shoeInfoLabels[1]).dy),
    );

    tester.view.physicalSize = const Size(1.3, 700);
    await tester.pumpWidget(gameUI(isBetting: false, showSplit: true));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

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
            showSplit: false,
            onIncreaseBet: () {},
            onDecreaseBet: () {},
            onIncreaseBetBy: (_) {},
            onAllIn: () {},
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
    final gainText = tester.widget<Text>(find.text('+1'));
    expect(gainText.style?.color, Colors.greenAccent);
    await tester.pumpAndSettle();
    expect(find.text('Bankroll: 11 units'), findsOneWidget);
    expect(find.text('+1'), findsNothing);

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
    final lossText = tester.widget<Text>(find.text('-1'));
    expect(lossText.style?.color, Colors.redAccent);
  });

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
