import 'package:blackjack/logic/UI.dart';
import 'package:blackjack/logic/card.dart';
import 'package:blackjack/logic/grader.dart';
import 'package:blackjack/logic/shoe.dart';
import 'package:blackjack/models/decision_record.dart';
import 'package:blackjack/models/house_rules.dart';
import 'package:blackjack/models/play_mode.dart';
import 'package:blackjack/screens/arcade_results_screen.dart';
import 'package:blackjack/services/auth_service.dart';
import 'package:blackjack/services/user_repository.dart';
import 'package:flutter/material.dart';

/// betting     -> choosing a bet, waiting to press Deal
/// insurance   -> dealer shows an Ace; player decides on insurance before
///                the dealer peeks at the hole card
/// playerTurn  -> one of the player's hands is awaiting an action
/// dealerTurn  -> dealer is resolving (transient)
/// gameOver    -> bankroll fell below the minimum bet; must Restart
enum GamePhase { betting, insurance, playerTurn, dealerTurn, gameOver }

class BlackjackTable extends StatefulWidget {
  const BlackjackTable({
    super.key,
    required this.mode,
    this.rules = HouseRules.defaults,
  });

  final PlayMode mode;
  final HouseRules rules;

  @override
  State<BlackjackTable> createState() => _BlackjackTableState();
}

class _BlackjackTableState extends State<BlackjackTable> {
  static const double startingBankroll = 100;
  static const int minBet = 1;

  final _auth = AuthService();
  final _users = UserRepository();

  late Shoe shoe = Shoe(numDecks: widget.rules.numDecks);
  HouseRules get rules => widget.rules;

  List<PlayerHand> playerHands = [];
  int activeHandIndex = 0;
  List<PlayingCard> dealerHand = [];
  List<BankrollTransfer> _bankrollTransfers = [];
  int _nextBankrollTransferId = 0;

  double bankroll = startingBankroll;
  int currentBet = minBet;
  double _insuranceWager = 0;

  GamePhase phase = GamePhase.betting;
  String message = 'Place your bet and press Deal.';

  /// All decisions this shoe/session (arcade results + grading).
  final List<DecisionRecord> _sessionDecisions = [];

  /// Decisions for the current round only, flushed when the hand settles.
  final List<DecisionRecord> _roundDecisions = [];
  DateTime _arcadeStartedAt = DateTime.now();
  int _arcadeHandsPlayed = 0;
  bool _endingArcade = false;
  bool _profileLoaded = false;
  int _hintsUsedThisRound = 0;
  int _insuranceDecisionsThisRound = 0;

  bool get _isArcade => widget.mode == PlayMode.arcade;
  bool get _isTraining => widget.mode == PlayMode.training;
  double get _committedWagers =>
      playerHands.fold<double>(0, (total, hand) => total + hand.wager) +
      _insuranceWager;

  BankrollTransfer _newBankrollTransfer({
    required int lineIndex,
    required double amount,
    required bool isGain,
  }) => BankrollTransfer(
    id: _nextBankrollTransferId++,
    lineIndex: lineIndex,
    amount: amount,
    isGain: isGain,
  );

  PlayerHand? get _activeHand {
    if (phase != GamePhase.playerTurn) return null;
    if (activeHandIndex < 0 || activeHandIndex >= playerHands.length) {
      return null;
    }
    return playerHands[activeHandIndex];
  }

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final user = _auth.currentUser;
    if (user == null) {
      setState(() => _profileLoaded = true);
      return;
    }
    try {
      final profile = await _users.ensureProfile(
        uid: user.uid,
        email: user.email ?? '',
      );
      if (!mounted) return;
      setState(() {
        bankroll = profile.bankroll < minBet
            ? startingBankroll
            : profile.bankroll;
        if (currentBet > bankroll) {
          currentBet = bankroll.floor().clamp(minBet, bankroll.floor());
        }
        _profileLoaded = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _profileLoaded = true);
    }
  }

  Future<void> _persistBankroll() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;
    try {
      await _users.updateBankroll(uid, bankroll);
    } catch (e) {
      debugPrint('persistBankroll failed: $e');
    }
  }

  void _setBet(int requestedBet) {
    if (phase != GamePhase.betting) return;
    final maxBet = bankroll.floor();
    if (maxBet < minBet) return;
    final nextBet = requestedBet.clamp(minBet, maxBet).toInt();
    if (nextBet == currentBet) return;
    setState(() => currentBet = nextBet);
  }

  void _increaseBet() => _setBet(currentBet + 1);

  void _decreaseBet() => _setBet(currentBet - 1);

  void _increaseBetBy(int amount) {
    if (amount <= 0) return;
    _setBet(currentBet + amount);
  }

  void _allIn() => _setBet(bankroll.floor());

  void _deal() {
    if (phase != GamePhase.betting) return;
    if (bankroll < currentBet || bankroll < minBet) return;

    if (shoe.needsReshuffle()) {
      if (_isArcade && _arcadeHandsPlayed > 0) {
        _endArcadeShoe();
        return;
      }
      shoe.reshuffle();
      if (_isArcade) {
        _sessionDecisions.clear();
        _roundDecisions.clear();
        _arcadeHandsPlayed = 0;
        _arcadeStartedAt = DateTime.now();
      }
    }

    setState(() {
      final wager = currentBet;
      _bankrollTransfers = [];
      _insuranceWager = 0;
      bankroll -= wager;
      playerHands = [
        PlayerHand([shoe.drawCard(), shoe.drawCard()], wager),
      ];
      activeHandIndex = 0;
      dealerHand = [shoe.drawCard(), shoe.drawCard()];

      if (dealerHand[0].rank == Rank.ace) {
        phase = GamePhase.insurance;
        message =
            'Dealer shows an Ace — take insurance for '
            '${formatUnits(_insuranceCost)}?';
        return;
      }

      phase = GamePhase.playerTurn;
      message = 'Your move — Hit, Stand, Double, or Split.';

      if (playerHands[0].total == 21 || handValue(dealerHand) == 21) {
        playerHands[0].finished = true;
        _finishRound();
      }
    });
  }

  double get _insuranceCost =>
      playerHands.isEmpty ? 0 : rules.insuranceCostFor(playerHands[0].wager);

  bool get _canInsure =>
      phase == GamePhase.insurance && bankroll >= _insuranceCost;

  bool _canDoubleHand(PlayerHand hand) {
    if (hand.cards.length != 2 || bankroll < hand.wager) return false;
    if (hand.fromSplit && !rules.doubleAfterSplit) return false;
    if (!rules.allowsDoubleOnTotal(hand.total)) return false;
    return true;
  }

  bool _canSplitHand(PlayerHand hand) {
    if (hand.cards.length != 2) return false;
    if (hand.cards[0].rank.blackjackValue !=
        hand.cards[1].rank.blackjackValue) {
      return false;
    }
    if (bankroll < hand.wager) return false;
    if (playerHands.length >= rules.maxHandsFromSplits) return false;
    final isAces = hand.cards[0].rank == Rank.ace;
    if (isAces && hand.fromSplit && !rules.resplitAces) return false;
    return true;
  }

  bool _canSurrenderHand(PlayerHand hand) {
    return rules.lateSurrender &&
        hand.cards.length == 2 &&
        !hand.fromSplit &&
        phase == GamePhase.playerTurn;
  }

  void _recordDecision(String playerAction, {PlayerHand? hand}) {
    if (dealerHand.isEmpty) return;
    late final DecisionRecord record;
    if (playerAction == 'INS' || playerAction == 'NO_INS') {
      final correct = correctInsuranceAction();
      record = DecisionRecord(
        handKey: 'INS',
        dealerUpcard: 'A',
        playerAction: playerAction,
        correctAction: correct,
        isCorrect: playerAction == correct,
        trueCountAtDecision: shoe.trueCount,
        handIndex: 0,
      );
    } else {
      final active = hand ?? _activeHand;
      if (active == null) return;
      final canDoubleNow = _canDoubleHand(active);
      final canSplitNow = _canSplitHand(active);
      final canSurrenderNow = _canSurrenderHand(active);
      final chart = correctActionFor(
        active,
        dealerHand[0],
        rules: rules,
        canDouble: canDoubleNow,
        canSplit: canSplitNow,
        canSurrender: canSurrenderNow,
      );
      final expected = resolvePlayableAction(
        chart,
        canDouble: canDoubleNow,
        canSurrender: canSurrenderNow,
      );
      record = DecisionRecord(
        handKey: handKeyFor(active),
        dealerUpcard: dealerKeyFor(dealerHand[0]),
        playerAction: playerAction,
        correctAction: expected,
        isCorrect: isPlayerActionCorrect(
          playerAction: playerAction,
          chartCode: chart,
          canDouble: canDoubleNow,
          canSurrender: canSurrenderNow,
        ),
        trueCountAtDecision: shoe.trueCount,
        handIndex: activeHandIndex,
      );
    }
    _roundDecisions.add(record);
    _sessionDecisions.add(record);
  }

  void _resolveInsurance({required bool take}) {
    if (phase != GamePhase.insurance) return;
    if (take && !_canInsure) return;

    _recordDecision(take ? 'INS' : 'NO_INS');
    _insuranceDecisionsThisRound++;

    setState(() {
      final cost = _insuranceCost;
      final dealerBlackjack = handValue(dealerHand) == 21;
      String? insuranceLine;
      BankrollTransfer? insuranceTransfer;
      if (take) {
        bankroll -= cost;
        _insuranceWager = cost;
        if (dealerBlackjack) {
          bankroll += cost * 3;
          insuranceLine = 'Insurance pays 2 to 1! +${formatUnits(cost * 2)}';
          insuranceTransfer = _newBankrollTransfer(
            lineIndex: 0,
            amount: cost * 2,
            isGain: true,
          );
        } else {
          insuranceLine = 'Insurance lost. -${formatUnits(cost)}';
          insuranceTransfer = _newBankrollTransfer(
            lineIndex: 0,
            amount: cost,
            isGain: false,
          );
        }
      } else {
        _insuranceWager = 0;
      }

      if (dealerBlackjack || playerHands[0].total == 21) {
        playerHands[0].finished = true;
        _finishRound();
      } else {
        phase = GamePhase.playerTurn;
        message =
            'Dealer has no blackjack. Your move — Hit, Stand, Double, or Split.';
      }
      if (insuranceLine != null) {
        message = '$insuranceLine\n$message';
        _insuranceWager = 0;
        _bankrollTransfers = [
          insuranceTransfer!,
          for (final transfer in _bankrollTransfers)
            BankrollTransfer(
              id: transfer.id,
              lineIndex: transfer.lineIndex + 1,
              amount: transfer.amount,
              isGain: transfer.isGain,
            ),
        ];
      }
    });
  }

  void _hit() {
    final hand = _activeHand;
    if (hand == null) return;
    _recordDecision('H', hand: hand);
    setState(() {
      hand.cards.add(shoe.drawCard());
      if (hand.total >= 21) {
        hand.finished = true;
        _advanceOrGoToDealer();
      }
    });
    if (phase == GamePhase.dealerTurn) _playDealer();
  }

  void _stand() {
    final hand = _activeHand;
    if (hand == null) return;
    _recordDecision('S', hand: hand);
    setState(() {
      hand.finished = true;
      _advanceOrGoToDealer();
    });
    if (phase == GamePhase.dealerTurn) _playDealer();
  }

  void _double() {
    final hand = _activeHand;
    if (hand == null || !_canDoubleHand(hand)) return;

    _recordDecision('D', hand: hand);
    setState(() {
      bankroll -= hand.wager;
      hand.wager *= 2;
      hand.cards.add(shoe.drawCard());
      hand.finished = true;
      _advanceOrGoToDealer();
    });
    if (phase == GamePhase.dealerTurn) _playDealer();
  }

  void _surrender() {
    final hand = _activeHand;
    if (hand == null || !_canSurrenderHand(hand)) return;

    _recordDecision('SURR', hand: hand);
    setState(() {
      // Late surrender: forfeit half the wager; the other half returns.
      bankroll += hand.wager / 2;
      hand.surrendered = true;
      hand.finished = true;
      _advanceOrGoToDealer();
    });
    if (phase == GamePhase.dealerTurn) _playDealer();
  }

  void _split() {
    final hand = _activeHand;
    if (hand == null || !_canSplitHand(hand)) return;

    _recordDecision('SPLIT', hand: hand);
    setState(() {
      final wager = hand.wager;
      bankroll -= wager;

      final firstCard = hand.cards[0];
      final secondCard = hand.cards[1];
      final splittingAces = firstCard.rank == Rank.ace;

      hand.cards = [firstCard, shoe.drawCard()];
      hand.fromSplit = true;
      hand.isAcesSplit = splittingAces;
      final newHand = PlayerHand(
        [secondCard, shoe.drawCard()],
        wager,
        fromSplit: true,
        isAcesSplit: splittingAces,
      );

      if (splittingAces && !rules.hitSplitAces) {
        hand.finished = true;
        newHand.finished = true;
      } else {
        hand.finished = hand.total >= 21;
        newHand.finished = newHand.total >= 21;
      }

      playerHands.insert(activeHandIndex + 1, newHand);

      if (hand.finished) {
        _advanceOrGoToDealer();
      } else {
        message =
            'Hand ${activeHandIndex + 1}: your move — Hit, Stand, Double, or Split.';
      }
    });
    if (phase == GamePhase.dealerTurn) _playDealer();
  }

  String _actionText(String code, PlayerHand hand) {
    final canDoubleNow = _canDoubleHand(hand);
    switch (code) {
      case 'S':
        return 'Stand';
      case 'D':
        return canDoubleNow
            ? 'Double Down'
            : 'Double Down if you can — otherwise Hit';
      case 'Ds':
        return canDoubleNow
            ? 'Double Down'
            : 'Double Down if you can — otherwise Stand';
      case 'SPLIT':
        return 'Split';
      case 'SURR':
        return rules.lateSurrender
            ? 'Surrender'
            : "Surrender if your table offers it — these house rules don't "
                  "include surrender, so Hit is the next-best play";
      case 'INS':
        return 'Take insurance';
      case 'H':
      default:
        return 'Hit';
    }
  }

  String _basicStrategyHint(PlayerHand hand, PlayingCard dealerUpcard) {
    final dealerKey = dealerKeyFor(dealerUpcard);
    final tc = shoe.trueCount;
    final lines = <String>['True count: ${tc.toStringAsFixed(1)}'];
    var handled = false;

    if (hand.cards.length == 2 &&
        hand.cards[0].rank.blackjackValue ==
            hand.cards[1].rank.blackjackValue) {
      final pairValue = hand.cards[0].rank.blackjackValue;

      if (pairValue == 10) {
        final dev = findDeviation('PAIR10', dealerKey);
        if (dev != null && tc >= dev.threshold) {
          final canSplitNow = _canSplitHand(hand);
          if (canSplitNow) {
            lines.add('Split this pair.');
            lines.add(
              '⚡ Deviation: basic strategy never splits tens, but at '
              'a true count of ${tc.toStringAsFixed(1)} (≥ ${dev.threshold}), '
              'splitting is the stronger play.',
            );
          } else {
            lines.add(
              "The count favors splitting this pair, but you can't "
              "right now (bankroll or split limit) — Stand instead.",
            );
          }
          handled = true;
        }
      }

      if (!handled && basicStrategySplit(pairValue, dealerKey)) {
        final canSplitNow = _canSplitHand(hand);
        if (canSplitNow) {
          lines.add('Split this pair.');
          handled = true;
        } else {
          lines.add(
            "Basic strategy says split this pair, but you can't right "
            "now (not enough bankroll, or you've hit the split limit) — "
            "playing it as a regular hand instead:",
          );
        }
      }
    }

    if (!handled) {
      final total = hand.total;
      if (total > 21) {
        lines.add('This hand already busted — nothing to decide.');
      } else if (total == 21) {
        lines.add('Stand — you have 21.');
      } else {
        final bookCode = correctActionFor(
          hand,
          dealerUpcard,
          rules: rules,
          canDouble: _canDoubleHand(hand),
          canSplit: _canSplitHand(hand),
          canSurrender: _canSurrenderHand(hand),
        );
        final baseCode = isSoftHand(hand.cards)
            ? basicStrategySoft(total - 11, dealerKey)
            : basicStrategyHard(total, dealerKey);
        final dev = findDeviation(total.toString(), dealerKey);
        final deviationTriggered =
            !isSoftHand(hand.cards) &&
            dev != null &&
            (dev.atOrAbove ? tc >= dev.threshold : tc <= dev.threshold);

        if (deviationTriggered) {
          lines.add(_actionText(dev.action, hand));
          lines.add(
            '⚡ Deviation: house-rules book would say '
            '${_actionText(bookCode, hand)} here, but at a true count of '
            '${tc.toStringAsFixed(1)} the correct play changes to '
            '${_actionText(dev.action, hand)}.',
          );
        } else {
          lines.add(_actionText(bookCode, hand));
          if (bookCode == 'SURR') {
            lines.add('These house rules allow late surrender.');
          } else if (basicStrategySurrenderNote(total, dealerKey) &&
              !rules.lateSurrender) {
            lines.add(
              "(Basic strategy calls for Surrender here, but these "
              "house rules don't offer it — Hit is the next-best play.)",
            );
          }
          if (dev != null && !isSoftHand(hand.cards)) {
            final needed = dev.atOrAbove
                ? 'rises to ${dev.threshold} or higher'
                : 'drops to ${dev.threshold} or lower';
            lines.add(
              '(Watch the count: this becomes ${_actionText(dev.action, hand)} '
              'if the true count $needed — you\'re at ${tc.toStringAsFixed(1)} now. '
              'Flat book without count: ${_actionText(baseCode, hand)}.)',
            );
          }
        }
      }
    }

    return lines.join('\n\n');
  }

  String _insuranceHint() {
    final tc = shoe.trueCount;
    final insDev = findDeviation('INS', 'A');
    final insTriggered = insDev != null && tc >= insDev.threshold;
    final advice = insTriggered
        ? '⚡ Deviation: dealer shows an Ace and the true count is '
              '${tc.toStringAsFixed(1)} (≥ ${insDev.threshold}) — basic strategy '
              'says skip insurance, but at this count taking it is profitable.'
        : "Dealer shows an Ace — basic strategy says don't take "
              "insurance or even money.";
    return 'True count: ${tc.toStringAsFixed(1)}\n\n$advice';
  }

  String _hintText() {
    if (phase == GamePhase.insurance) return _insuranceHint();
    final hand = _activeHand;
    if (hand == null || dealerHand.isEmpty) return '';
    return _basicStrategyHint(hand, dealerHand[0]);
  }

  void _onHintUsed() {
    _hintsUsedThisRound++;
  }

  void _advanceOrGoToDealer() {
    var i = activeHandIndex + 1;
    while (i < playerHands.length && playerHands[i].finished) {
      i++;
    }
    if (i < playerHands.length) {
      activeHandIndex = i;
      message = 'Hand ${i + 1}: your move — Hit, Stand, Double, or Split.';
    } else {
      phase = GamePhase.dealerTurn;
    }
  }

  bool get _dealerShouldHit {
    final total = handValue(dealerHand);
    if (total < 17) return true;
    if (total > 17) return false;
    // Soft 17: hit only under H17.
    return rules.soft17 == Soft17Rule.hit && isSoftHand(dealerHand);
  }

  void _playDealer() {
    final anyLive = playerHands.any((h) => !h.surrendered && h.total <= 21);
    if (anyLive) {
      while (_dealerShouldHit) {
        dealerHand.add(shoe.drawCard());
      }
    }
    setState(() {
      _finishRound();
    });
  }

  void _finishRound() {
    final dealerTotal = handValue(dealerHand);
    final dealerBlackjack = dealerHand.length == 2 && dealerTotal == 21;
    final onlyOneHand = playerHands.length == 1;
    final lines = <String>[];
    final settled = <HandResult>[];
    _bankrollTransfers = [];
    final dealerUp = dealerHand.isEmpty ? '?' : dealerKeyFor(dealerHand[0]);

    for (var i = 0; i < playerHands.length; i++) {
      final hand = playerHands[i];
      final playerTotal = hand.total;
      final isNatural =
          onlyOneHand && hand.cards.length == 2 && playerTotal == 21;
      final label = playerHands.length > 1 ? 'Hand ${i + 1}: ' : '';
      final lineIndex = lines.length;
      var transferAmount = 0.0;
      var transferIsGain = false;
      late final HandOutcome outcome;

      if (hand.surrendered) {
        outcome = HandOutcome.loss;
        lines.add('${label}Surrender. -${formatUnits(hand.wager / 2)}');
      } else if (isNatural && dealerBlackjack) {
        bankroll += hand.wager;
        outcome = HandOutcome.push;
        lines.add('${label}Push — both blackjack.');
      } else if (isNatural) {
        final winnings = hand.wager * rules.blackjackPayoutMultiplier;
        bankroll += hand.wager + winnings;
        outcome = HandOutcome.win;
        final payLabel = rules.blackjackPayout == BlackjackPayout.threeToTwo
            ? '3:2'
            : '6:5';
        lines.add('${label}Blackjack ($payLabel)! +${formatUnits(winnings)}');
      } else if (dealerBlackjack) {
        outcome = HandOutcome.loss;
        transferAmount = hand.wager.toDouble();
        lines.add('${label}Dealer blackjack. -${hand.wager}');
      } else if (playerTotal > 21) {
        outcome = HandOutcome.loss;
        transferAmount = hand.wager.toDouble();
        lines.add('${label}Bust. -${hand.wager}');
      } else if (dealerTotal > 21) {
        bankroll += hand.wager * 2;
        outcome = HandOutcome.win;
        transferAmount = hand.wager.toDouble();
        transferIsGain = true;
        lines.add('${label}Dealer busts! +${hand.wager}');
      } else if (dealerTotal > playerTotal) {
        outcome = HandOutcome.loss;
        transferAmount = hand.wager.toDouble();
        lines.add(
          '${label}Dealer wins $dealerTotal-$playerTotal. -${hand.wager}',
        );
      } else if (playerTotal > dealerTotal) {
        bankroll += hand.wager * 2;
        outcome = HandOutcome.win;
        transferAmount = hand.wager.toDouble();
        transferIsGain = true;
        lines.add('${label}You win $playerTotal-$dealerTotal! +${hand.wager}');
      } else {
        bankroll += hand.wager;
        outcome = HandOutcome.push;
        lines.add('${label}Push at $playerTotal.');
      }

      if (transferAmount > 0) {
        _bankrollTransfers.add(
          _newBankrollTransfer(
            lineIndex: lineIndex,
            amount: transferAmount,
            isGain: transferIsGain,
          ),
        );
      }

      final handDecisions = _roundDecisions
          .where((d) => d.handIndex == i || (i == 0 && d.handKey == 'INS'))
          .toList();
      settled.add(
        HandResult(
          mode: _isArcade ? 'arcade' : 'training',
          outcome: outcome,
          handKey: handKeyFor(hand),
          dealerUpcard: dealerUp,
          playerTotal: playerTotal,
          dealerTotal: dealerTotal,
          wager: hand.wager,
          decisions: handDecisions,
          bankrollAfter: bankroll,
        ),
      );
    }

    message = lines.join('\n');
    _arcadeHandsPlayed++;

    final hints = _hintsUsedThisRound;
    final insurance = _insuranceDecisionsThisRound;
    _hintsUsedThisRound = 0;
    _insuranceDecisionsThisRound = 0;
    _roundDecisions.clear();

    // Persist every settled hand as soon as the outcome is known.
    final uid = _auth.currentUser?.uid;
    if (uid != null) {
      for (var i = 0; i < settled.length; i++) {
        final hand = settled[i];
        _users
            .saveHandResult(
              uid: uid,
              hand: hand,
              hintsUsed: i == 0 ? hints : 0,
              insuranceDecisions: i == 0 ? insurance : 0,
            )
            .then(
              (_) {},
              onError: (Object e) => debugPrint('hand save failed: $e'),
            );
      }
    } else {
      _persistBankroll();
    }

    // Keep the last bet as the default for the next hand; only shrink it
    // if bankroll can no longer cover it.
    final maxAffordable = bankroll.floor();
    if (maxAffordable >= minBet) {
      currentBet = currentBet.clamp(minBet, maxAffordable).toInt();
    } else {
      currentBet = minBet;
    }
    _insuranceWager = 0;
    if (bankroll < minBet) {
      phase = GamePhase.gameOver;
      message += _isArcade
          ? '\nOut of bankroll — shoe ends.'
          : '\nOut of bankroll! Press Restart to play again.';
      if (_isArcade) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _endArcadeShoe());
      }
    } else {
      phase = GamePhase.betting;
    }
  }

  Future<void> _endArcadeShoe() async {
    if (_endingArcade || !mounted) return;
    _endingArcade = true;
    final decisions = List<DecisionRecord>.from(_sessionDecisions);
    final hands = _arcadeHandsPlayed;
    final endBankroll = bankroll;
    final started = _arcadeStartedAt;
    final uid = _auth.currentUser?.uid;

    if (uid != null) {
      try {
        await _users.saveArcadeSession(
          uid: uid,
          startedAt: started,
          endedAt: DateTime.now(),
          handsPlayed: hands,
          decisions: decisions,
          endingBankroll: endBankroll,
        );
      } catch (e) {
        debugPrint('saveArcadeSession failed: $e');
      }
    }

    if (!mounted) return;
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => ArcadeResultsScreen(
          decisions: decisions,
          handsPlayed: hands,
          endingBankroll: endBankroll,
        ),
      ),
    );
  }

  void _restart() {
    if (_isArcade && _arcadeHandsPlayed > 0) {
      _endArcadeShoe();
      return;
    }
    setState(() {
      shoe.reshuffle();
      playerHands = [];
      activeHandIndex = 0;
      dealerHand = [];
      bankroll = startingBankroll;
      currentBet = minBet;
      _insuranceWager = 0;
      _bankrollTransfers = [];
      phase = GamePhase.betting;
      message = 'Place your bet and press Deal.';
      _sessionDecisions.clear();
      _roundDecisions.clear();
      _arcadeHandsPlayed = 0;
      _arcadeStartedAt = DateTime.now();
      _hintsUsedThisRound = 0;
      _insuranceDecisionsThisRound = 0;
    });
    _persistBankroll();
  }

  @override
  Widget build(BuildContext context) {
    if (!_profileLoaded) {
      return const Center(child: CircularProgressIndicator());
    }

    final hand = _activeHand;
    final canDeal = phase == GamePhase.betting && bankroll >= currentBet;
    final canDouble = hand != null && _canDoubleHand(hand);
    final canSplit = hand != null && _canSplitHand(hand);
    final showSplit =
        hand != null &&
        hand.cards.length == 2 &&
        hand.cards[0].rank.blackjackValue == hand.cards[1].rank.blackjackValue;
    final canSurrender = hand != null && _canSurrenderHand(hand);

    return UI(
      playerHands: playerHands,
      activeHandIndex: activeHandIndex,
      dealerHand: dealerHand,
      bankroll: bankroll,
      committedWagers: _committedWagers,
      isRoundActive:
          phase == GamePhase.insurance ||
          phase == GamePhase.playerTurn ||
          phase == GamePhase.dealerTurn,
      bankrollTransfers: _bankrollTransfers,
      currentBet: currentBet,
      message: message,
      shoe: shoe,
      isBetting: phase == GamePhase.betting,
      isPlayerTurn: phase == GamePhase.playerTurn,
      isInsuranceOffer: phase == GamePhase.insurance,
      insuranceCost: _insuranceCost,
      canInsure: _canInsure,
      onTakeInsurance: () => _resolveInsurance(take: true),
      onDeclineInsurance: () => _resolveInsurance(take: false),
      canDeal: canDeal,
      canAct: hand != null,
      canDouble: canDouble,
      canSplit: canSplit,
      showSplit: showSplit,
      canSurrender: canSurrender,
      onIncreaseBet: _increaseBet,
      onDecreaseBet: _decreaseBet,
      onIncreaseBetBy: _increaseBetBy,
      onAllIn: _allIn,
      onDeal: _deal,
      onHit: _hit,
      onStand: _stand,
      onDouble: _double,
      onSplit: _split,
      onSurrender: _surrender,
      hintText: _hintText,
      onHintUsed: _onHintUsed,
      onRestart: _restart,
      showAids: _isTraining,
    );
  }
}
