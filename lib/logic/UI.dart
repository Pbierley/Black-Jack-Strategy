import 'dart:async';
import 'dart:math' as math;

import 'package:blackjack/logic/card.dart';
import 'package:blackjack/logic/shoe.dart';
import 'package:blackjack/logic/table_background.dart';
import 'package:flutter/material.dart';
import 'package:flutter_flip_card/flutter_flip_card.dart';
import 'package:playing_cards/playing_cards.dart' as pcw;

/// Formats a unit amount without a trailing ".0" on whole numbers.
String formatUnits(num units) => units == units.roundToDouble()
    ? units.round().toString()
    : units.toStringAsFixed(1);

class BankrollTransfer {
  const BankrollTransfer({
    required this.id,
    required this.lineIndex,
    required this.amount,
    required this.isGain,
  });

  final int id;
  final int lineIndex;
  final double amount;
  final bool isGain;
}

class UI extends StatefulWidget {
  const UI({
    super.key,
    required this.playerHands,
    required this.activeHandIndex,
    required this.dealerHand,
    required this.bankroll,
    required this.committedWagers,
    required this.isRoundActive,
    required this.bankrollTransfers,
    required this.currentBet,
    required this.message,
    required this.shoe,
    required this.isBetting,
    required this.isPlayerTurn,
    required this.isInsuranceOffer,
    required this.insuranceCost,
    required this.canInsure,
    required this.onTakeInsurance,
    required this.onDeclineInsurance,
    required this.canDeal,
    required this.canAct,
    required this.canDouble,
    required this.canSplit,
    this.canSurrender = false,
    required this.showSplit,
    required this.onIncreaseBet,
    required this.onDecreaseBet,
    required this.onIncreaseBetBy,
    required this.onAllIn,
    required this.onDeal,
    required this.onHit,
    required this.onStand,
    required this.onDouble,
    required this.onSplit,
    this.onSurrender,
    required this.hintText,
    required this.onHintUsed,
    required this.onRestart,
    this.showAids = true,
  });

  final List<PlayerHand> playerHands;
  final int activeHandIndex;
  final List<PlayingCard> dealerHand;
  final double bankroll;
  final double committedWagers;
  final bool isRoundActive;
  final List<BankrollTransfer> bankrollTransfers;
  final int currentBet;
  final String message;
  final Shoe shoe;
  final bool isBetting;
  final bool isPlayerTurn;
  final bool isInsuranceOffer;
  final double insuranceCost;
  final bool canInsure;
  final VoidCallback onTakeInsurance;
  final VoidCallback onDeclineInsurance;
  final bool canDeal;
  final bool canAct;
  final bool canDouble;
  final bool canSplit;
  final bool canSurrender;
  final bool showSplit;
  final VoidCallback onIncreaseBet;
  final VoidCallback onDecreaseBet;
  final ValueChanged<int> onIncreaseBetBy;
  final VoidCallback onAllIn;
  final VoidCallback onDeal;
  final VoidCallback onHit;
  final VoidCallback onStand;
  final VoidCallback onDouble;
  final VoidCallback onSplit;
  final VoidCallback? onSurrender;
  final String Function() hintText;
  final VoidCallback onHintUsed;
  final VoidCallback onRestart;

  /// When false (Arcade), hides Hint, Strategy Sheet, and the count readout.
  final bool showAids;

  @override
  State<UI> createState() => _UIState();
}

class _CardFlight {
  const _CardFlight({
    required this.card,
    required this.controller,
    required this.start,
    required this.end,
    required this.width,
    required this.height,
  });

  final PlayingCard card;
  final AnimationController controller;
  final Offset start;
  final Offset end;
  final double width;
  final double height;
}

class _MoneyFlight {
  const _MoneyFlight({
    required this.controller,
    required this.start,
    required this.end,
  });

  final AnimationController controller;
  final Offset start;
  final Offset end;
}

class _PendingMoneyChip {
  const _PendingMoneyChip({
    required this.start,
    required this.end,
    required this.amount,
    required this.isGain,
  });

  final Offset start;
  final Offset end;
  final double amount;
  final bool isGain;
}

class _UIState extends State<UI> with TickerProviderStateMixin {
  final _rootKey = GlobalKey();
  final _shoeKey = GlobalKey();
  final _bankrollTextKey = GlobalKey();
  final List<GlobalKey> _statusLineKeys = [];
  final Map<PlayingCard, GlobalKey> _cardKeys = Map.identity();
  final Set<PlayingCard> _knownCards = Set.identity();
  final Set<PlayingCard> _cardsInFlight = Set.identity();
  final Set<PlayingCard> _newlyLandedCards = Set.identity();
  final List<PlayingCard> _pendingCards = [];
  final List<_CardFlight> _cardFlights = [];
  final Set<int> _seenTransferIds = {};
  final List<_PendingMoneyChip> _pendingMoneyChips = [];
  final List<_MoneyFlight> _moneyFlights = [];
  Timer? _moneyChipLaunchTimer;
  late double _displayedBankroll;
  double _bankrollGainIndicator = 0;
  double _bankrollLossIndicator = 0;
  bool _isBankrollAnimating = false;
  bool _isAnimatingCard = false;

  List<PlayerHand> get playerHands => widget.playerHands;
  int get activeHandIndex => widget.activeHandIndex;
  List<PlayingCard> get dealerHand => widget.dealerHand;
  int get currentBet => widget.currentBet;
  String get message => widget.message;
  Shoe get shoe => widget.shoe;
  bool get isBetting => widget.isBetting;
  bool get isPlayerTurn => widget.isPlayerTurn;
  bool get isInsuranceOffer => widget.isInsuranceOffer;
  double get insuranceCost => widget.insuranceCost;
  bool get canInsure => widget.canInsure;
  VoidCallback get onTakeInsurance => widget.onTakeInsurance;
  VoidCallback get onDeclineInsurance => widget.onDeclineInsurance;
  bool get canDeal => widget.canDeal;
  bool get canAct => widget.canAct;
  bool get canDouble => widget.canDouble;
  bool get canSplit => widget.canSplit;
  bool get canSurrender => widget.canSurrender;
  bool get showSplit => widget.showSplit;
  VoidCallback get onIncreaseBet => widget.onIncreaseBet;
  VoidCallback get onDecreaseBet => widget.onDecreaseBet;
  ValueChanged<int> get onIncreaseBetBy => widget.onIncreaseBetBy;
  VoidCallback get onAllIn => widget.onAllIn;
  VoidCallback get onDeal => widget.onDeal;
  VoidCallback get onHit => widget.onHit;
  VoidCallback get onStand => widget.onStand;
  VoidCallback get onDouble => widget.onDouble;
  VoidCallback get onSplit => widget.onSplit;
  VoidCallback? get onSurrender => widget.onSurrender;
  String Function() get hintText => widget.hintText;
  VoidCallback get onHintUsed => widget.onHintUsed;
  VoidCallback get onRestart => widget.onRestart;
  bool get showAids => widget.showAids;

  bool get _holeCardHidden => isPlayerTurn || isInsuranceOffer;
  double get _bankrollTarget =>
      widget.bankroll + (widget.isRoundActive ? widget.committedWagers : 0);

  @override
  void initState() {
    super.initState();
    _knownCards.addAll(_currentCards());
    _displayedBankroll = _bankrollTarget;
  }

  @override
  void didUpdateWidget(covariant UI oldWidget) {
    super.didUpdateWidget(oldWidget);
    final currentCards = _currentCards();
    final newlyDealt = currentCards
        .where((card) => !_knownCards.contains(card))
        .toList();
    _knownCards
      ..clear()
      ..addAll(currentCards);
    _cancelFlightsForRemovedCards(currentCards);
    _cardKeys.removeWhere(
      (card, _) =>
          !currentCards.contains(card) && !_cardsInFlight.contains(card),
    );
    _newlyLandedCards.removeWhere((card) => !currentCards.contains(card));
    _pendingCards.removeWhere((card) => !currentCards.contains(card));

    if (newlyDealt.isNotEmpty) {
      _cardsInFlight.addAll(newlyDealt);
      _pendingCards.addAll(newlyDealt);
      WidgetsBinding.instance.addPostFrameCallback((_) => _animateNextCard());
    }

    final newTransfers = widget.bankrollTransfers
        .where((transfer) => _seenTransferIds.add(transfer.id))
        .toList();
    if (newTransfers.isNotEmpty) {
      _bankrollGainIndicator = newTransfers
          .where((transfer) => transfer.isGain)
          .fold(0.0, (total, transfer) => total + transfer.amount);
      _bankrollLossIndicator = newTransfers
          .where((transfer) => !transfer.isGain)
          .fold(0.0, (total, transfer) => total + transfer.amount);
      _isBankrollAnimating = true;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _startBankrollTransfers(newTransfers),
      );
    } else if (_moneyFlights.isEmpty && _pendingMoneyChips.isEmpty) {
      _displayedBankroll = _bankrollTarget;
    }
  }

  List<PlayingCard> _currentCards() => [
    for (final hand in playerHands) ...hand.cards,
    ...dealerHand,
  ];

  GlobalKey _keyForCard(PlayingCard card) =>
      _cardKeys.putIfAbsent(card, GlobalKey.new);

  void _cancelFlightsForRemovedCards(List<PlayingCard> currentCards) {
    final removed = _cardFlights
        .where((flight) => !currentCards.contains(flight.card))
        .toList();
    for (final flight in removed) {
      flight.controller
        ..stop()
        ..dispose();
      _cardFlights.remove(flight);
      _cardsInFlight.remove(flight.card);
    }
    if (removed.isNotEmpty) {
      _isAnimatingCard = false;
      WidgetsBinding.instance.addPostFrameCallback((_) => _animateNextCard());
    }
  }

  void _animateNextCard() {
    if (!mounted || _isAnimatingCard || _pendingCards.isEmpty) return;
    final card = _pendingCards.removeAt(0);
    if (!_currentCards().contains(card)) {
      _cardsInFlight.remove(card);
      _animateNextCard();
      return;
    }

    final rootObject = _rootKey.currentContext?.findRenderObject();
    final shoeObject = _shoeKey.currentContext?.findRenderObject();
    final targetObject = _keyForCard(card).currentContext?.findRenderObject();
    if (rootObject is! RenderBox ||
        shoeObject is! RenderBox ||
        targetObject is! RenderBox) {
      setState(() => _cardsInFlight.remove(card));
      _animateNextCard();
      return;
    }

    final start = rootObject.globalToLocal(
      shoeObject.localToGlobal(shoeObject.size.center(Offset.zero)),
    );
    final end = rootObject.globalToLocal(
      targetObject.localToGlobal(targetObject.size.center(Offset.zero)),
    );
    final flight = _CardFlight(
      card: card,
      controller: AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 320),
      ),
      start: start,
      end: end,
      width: targetObject.size.width,
      height: targetObject.size.height,
    );

    _isAnimatingCard = true;
    setState(() => _cardFlights.add(flight));
    flight.controller
      ..addStatusListener((status) {
        if (status != AnimationStatus.completed) return;
        if (mounted) {
          setState(() {
            _cardFlights.remove(flight);
            _cardsInFlight.remove(card);
            _newlyLandedCards.add(card);
            _isAnimatingCard = false;
          });
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => _animateNextCard(),
          );
        }
        flight.controller.dispose();
      })
      ..forward();
  }

  void _onCardRevealed(PlayingCard card) {
    if (!mounted || !_newlyLandedCards.contains(card)) return;
    setState(() => _newlyLandedCards.remove(card));
  }

  GlobalKey _statusLineKey(int index) {
    while (_statusLineKeys.length <= index) {
      _statusLineKeys.add(GlobalKey());
    }
    return _statusLineKeys[index];
  }

  List<double> _chipAmounts(double amount) {
    final amounts = <double>[];
    var remaining = amount;
    while (remaining >= 1) {
      amounts.add(1);
      remaining -= 1;
    }
    if (remaining > 0.001) amounts.add(remaining);
    return amounts;
  }

  void _startBankrollTransfers(List<BankrollTransfer> transfers) {
    if (!mounted) return;
    final rootObject = _rootKey.currentContext?.findRenderObject();
    final bankrollObject = _bankrollTextKey.currentContext?.findRenderObject();
    if (rootObject is! RenderBox || bankrollObject is! RenderBox) {
      _finishBankrollAnimation();
      return;
    }

    final bankrollCenter = rootObject.globalToLocal(
      bankrollObject.localToGlobal(bankrollObject.size.center(Offset.zero)),
    );
    for (final transfer in transfers) {
      if (transfer.lineIndex >= _statusLineKeys.length) continue;
      final lineObject = _statusLineKey(
        transfer.lineIndex,
      ).currentContext?.findRenderObject();
      if (lineObject is! RenderBox) continue;
      final lineCenter = rootObject.globalToLocal(
        lineObject.localToGlobal(lineObject.size.center(Offset.zero)),
      );
      final amounts = _chipAmounts(transfer.amount);
      for (var i = 0; i < amounts.length; i++) {
        final offset = Offset((i % 5 - 2) * 7.0, (i ~/ 5) * 6.0);
        _pendingMoneyChips.add(
          _PendingMoneyChip(
            start: (transfer.isGain ? lineCenter : bankrollCenter) + offset,
            end: (transfer.isGain ? bankrollCenter : lineCenter) - offset,
            amount: amounts[i],
            isGain: transfer.isGain,
          ),
        );
      }
    }

    if (_pendingMoneyChips.isEmpty) {
      _finishBankrollAnimation();
    } else {
      _launchNextMoneyChip();
    }
  }

  void _launchNextMoneyChip() {
    if (!mounted || _pendingMoneyChips.isEmpty) return;
    final chip = _pendingMoneyChips.removeAt(0);
    final flight = _MoneyFlight(
      controller: AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 420),
      ),
      start: chip.start,
      end: chip.end,
    );

    setState(() {
      if (!chip.isGain) _displayedBankroll -= chip.amount;
      _moneyFlights.add(flight);
    });
    flight.controller
      ..addStatusListener((status) {
        if (status != AnimationStatus.completed) return;
        if (mounted) {
          setState(() {
            _moneyFlights.remove(flight);
            if (chip.isGain) _displayedBankroll += chip.amount;
          });
          _finishBankrollAnimationIfIdle();
        }
        flight.controller.dispose();
      })
      ..forward();

    if (_pendingMoneyChips.isNotEmpty) {
      _moneyChipLaunchTimer = Timer(const Duration(milliseconds: 70), () {
        _moneyChipLaunchTimer = null;
        _launchNextMoneyChip();
      });
    }
  }

  void _finishBankrollAnimationIfIdle() {
    if (_pendingMoneyChips.isNotEmpty || _moneyFlights.isNotEmpty) return;
    _finishBankrollAnimation();
  }

  void _finishBankrollAnimation() {
    if (!mounted) return;
    setState(() {
      _displayedBankroll = _bankrollTarget;
      _bankrollGainIndicator = 0;
      _bankrollLossIndicator = 0;
      _isBankrollAnimating = false;
    });
  }

  @override
  void dispose() {
    _moneyChipLaunchTimer?.cancel();
    for (final flight in _cardFlights) {
      flight.controller.dispose();
    }
    for (final flight in _moneyFlights) {
      flight.controller.dispose();
    }
    super.dispose();
  }

  void _showHint(BuildContext context) {
    final advice = hintText();
    if (advice.isEmpty) return;
    onHintUsed();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Basic Strategy Hint',
          style: TextStyle(color: Colors.black),
        ),
        content: SingleChildScrollView(
          child: Text(advice, style: TextStyle(color: Colors.black)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  void _showStrategySheet(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: Stack(
          alignment: Alignment.topRight,
          children: [
            InteractiveViewer(
              panEnabled: true,
              minScale: 0.8,
              maxScale: 4.0,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(
                  'https://encrypted-tbn0.gstatic.com/images?q=tbn:ANd9GcQpYdAyOg0fyY2PH_xrR6jvdtscpG-UUWbGcJXTxP-3yQ&s=10',
                  fit: BoxFit.contain,
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close, color: Colors.white, size: 30),
              onPressed: () => Navigator.of(ctx).pop(),
            ),
          ],
        ),
      ),
    );
  }

  /// Renders a single card face-up using the playing_cards package.
  /// [faceDown] shows the card back instead — used for the dealer's
  /// hidden hole card while the player is still acting.
  Widget _cardImage(
    PlayingCard card, {
    required double width,
    bool faceDown = false,
    bool newlyLanded = false,
  }) {
    return SizedBox(
      key: _keyForCard(card),
      width: width,
      child: Opacity(
        opacity: _cardsInFlight.contains(card) ? 0 : 1,
        child: newlyLanded
            ? _DealtCard(
                card: card,
                showBack: faceDown,
                onRevealed: () => _onCardRevealed(card),
              )
            : pcw.PlayingCardView(card: card.pkgCard, showBack: faceDown),
      ),
    );
  }

  /// Renders a whole hand as a wrapped row of card widgets. Pass
  /// [hiddenFromIndex] to face-down every card from that index onward
  /// (used for the dealer's hole card); -1 shows everything face-up.
  Widget _cardRow(
    List<PlayingCard> cards, {
    int hiddenFromIndex = -1,
    required double cardWidth,
  }) {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 6,
      runSpacing: 6,
      children: [
        for (var i = 0; i < cards.length; i++)
          _cardImage(
            cards[i],
            width: cardWidth,
            faceDown: hiddenFromIndex >= 0 && i >= hiddenFromIndex,
            newlyLanded: _newlyLandedCards.contains(cards[i]),
          ),
      ],
    );
  }

  List<Widget> _buildPlayerHandWidgets({
    required double cardWidth,
    required double handWidth,
  }) {
    if (playerHands.isEmpty) {
      return const [Text('—', style: TextStyle(fontSize: 22))];
    }
    return List.generate(playerHands.length, (i) {
      final hand = playerHands[i];
      final isActive = isPlayerTurn && i == activeHandIndex;
      final label = playerHands.length > 1 ? 'Hand ${i + 1}' : 'Your Hand';
      return Container(
        width: handWidth,
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          border: Border.all(
            color: isActive ? Colors.blue : Colors.transparent,
            width: 2,
          ),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              '$label${isActive ? '  (active)' : ''} — Bet: ${hand.wager}',
              style: const TextStyle(fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: _cardRow(hand.cards, cardWidth: cardWidth),
            ),
            Text('Total: ${hand.total}', textAlign: TextAlign.center),
          ],
        ),
      );
    });
  }

  Widget _buildDealerSection(
    TextTheme textTheme,
    String totalText,
    double cardWidth,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        dealerHand.isEmpty
            ? const Text('—', style: TextStyle(fontSize: 22))
            : Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: _cardRow(
                  dealerHand,
                  hiddenFromIndex: _holeCardHidden ? 1 : -1,
                  cardWidth: cardWidth,
                ),
              ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('Dealer', style: textTheme.titleLarge),
            const SizedBox(width: 20),

            Text('Total: $totalText', textAlign: TextAlign.center),
          ],
        ),
      ],
    );
  }

  Widget _buildPlayerHandsSection(
    TextTheme textTheme, {
    required double cardWidth,
    required double handWidth,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Text(
        //   'Your Hand${playerHands.length > 1 ? 's' : ''}',
        //   style: textTheme.titleLarge,
        //   textAlign: TextAlign.center,
        // ),
        // const SizedBox(height: 4),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: _buildPlayerHandWidgets(
            cardWidth: cardWidth,
            handWidth: handWidth,
          ),
        ),
      ],
    );
  }

  Widget _buildShoeInfo({double? fontSize}) {
    if (!showAids) {
      return const SizedBox.shrink();
    }
    final style = TextStyle(color: Colors.white70, fontSize: fontSize);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Cards: ${shoe.cardsRemaining} / ${shoe.totalCards}',
          textAlign: TextAlign.right,
          style: style,
        ),
        Text(
          'Running: ${shoe.runningCount}',
          textAlign: TextAlign.right,
          style: style,
        ),
        Text(
          'True: ${shoe.trueCount.toStringAsFixed(2)}',
          textAlign: TextAlign.right,
          style: style,
        ),
      ],
    );
  }

  Widget _buildStatus() {
    final lines = message.split('\n');
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < lines.length; i++)
            Text(
              key: _statusLineKey(i),
              lines[i],
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
        ],
      ),
    );
  }

  Widget _buildActionButtons(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          children: [
            ElevatedButton(
              onPressed: canAct && !_isBankrollAnimating ? onHit : null,
              child: const Text('Hit'),
            ),
            ElevatedButton(
              onPressed: canAct && !_isBankrollAnimating ? onStand : null,
              child: const Text('Stand'),
            ),
            ElevatedButton(
              onPressed: canDouble && !_isBankrollAnimating ? onDouble : null,
              child: const Text('Double'),
            ),
          ],
        ),
        if (canSurrender)
          ElevatedButton(
            onPressed: onSurrender,
            child: const Text('Surrender'),
          ),
        if (showAids) ...[
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  backgroundColor: Colors.transparent,
                  disabledForegroundColor: Colors.white54,
                  disabledBackgroundColor: Colors.transparent,
                  side: const BorderSide(color: Colors.white70),
                ),
                onPressed: canAct || isInsuranceOffer
                    ? () => _showHint(context)
                    : null,
                icon: const Icon(Icons.lightbulb_outline),
                label: const Text('Hint'),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  backgroundColor: Colors.transparent,
                  disabledForegroundColor: Colors.white54,
                  disabledBackgroundColor: Colors.transparent,
                  side: const BorderSide(color: Colors.white70),
                ),
                onPressed: () => _showStrategySheet(context),
                icon: const Icon(Icons.grid_on),
                label: const Text('Strategy Sheet'),
              ),
            ],
          ),
        ],
        const SizedBox(height: 4),
        Center(
          child: TextButton(
            onPressed: onRestart,
            child: const Text('Restart Game'),
          ),
        ),
      ],
    );
  }

  Widget _buildTableSideActions() {
    final dealEnabled = canDeal && !_isBankrollAnimating;
    return Wrap(
      alignment: WrapAlignment.start,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        if (isBetting)
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _DealButton(
                onPressed: dealEnabled ? onDeal : null,
              ),
              if (dealEnabled)
                const Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: Text(
                    'Place a bet then deal',
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ),
            ],
          ),
        if (isInsuranceOffer) ...[
          _PulsingActionButton(
            label: 'Insurance (${formatUnits(insuranceCost)})',
            onPressed: canInsure && !_isBankrollAnimating
                ? onTakeInsurance
                : null,
          ),
          _PulsingActionButton(
            label: 'No Insurance',
            onPressed: _isBankrollAnimating ? null : onDeclineInsurance,
          ),
        ],
        if (showSplit)
          _PulsingActionButton(
            label: 'Split',
            onPressed: canSplit && !_isBankrollAnimating ? onSplit : null,
          ),
      ],
    );
  }

  Widget _buildPlayerAreaWithControls(
    TextTheme textTheme, {
    required double cardWidth,
    required double handWidth,
  }) {
    return _buildPlayerHandsSection(
      textTheme,
      cardWidth: cardWidth,
      handWidth: handWidth,
    );
  }

  @override
  Widget build(BuildContext context) {
    final dealerTotalText = _holeCardHidden
        ? '${dealerHand.isNotEmpty ? dealerHand[0].rank.blackjackValue : 0} + ?'
        : '${handValue(dealerHand)}';
    final theme = Theme.of(context);
    final textTheme = theme.textTheme.apply(
      bodyColor: Colors.white,
      displayColor: Colors.white,
    );

    return Stack(
      key: _rootKey,
      fit: StackFit.expand,
      children: [
        const TableBackground(),
        Theme(
          data: theme.copyWith(
            textTheme: textTheme,
            iconTheme: const IconThemeData(color: Colors.white),
            dividerColor: Colors.white54,
            textButtonTheme: TextButtonThemeData(
              style: TextButton.styleFrom(foregroundColor: Colors.white),
            ),
            outlinedButtonTheme: OutlinedButtonThemeData(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                backgroundColor: Colors.transparent,
                disabledForegroundColor: Colors.white54,
                disabledBackgroundColor: Colors.transparent,
                side: const BorderSide(color: Colors.white70),
              ).copyWith(
                side: WidgetStateProperty.resolveWith((states) {
                  if (states.contains(WidgetState.disabled)) {
                    return const BorderSide(color: Colors.white38);
                  }
                  return const BorderSide(color: Colors.white70);
                }),
              ),
            ),
          ),
          child: DefaultTextStyle.merge(
            style: const TextStyle(color: Colors.white),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final availableWidth = math.max(0.0, constraints.maxWidth - 32);
                final isWide = constraints.maxWidth >= 700;
                final hasSidePanels = constraints.maxWidth >= 900;
                final handCount = playerHands.isEmpty ? 1 : playerHands.length;
                final handsPerRow = isWide ? handCount : 1;
                final playerAreaWidth = hasSidePanels
                    ? availableWidth - 316
                    : availableWidth;
                final handWidth = playerAreaWidth / handsPerRow;
                final maxCardsInHand = playerHands.fold<int>(
                  2,
                  (maxCards, hand) => hand.cards.length > maxCards
                      ? hand.cards.length
                      : maxCards,
                );
                final maxDealerCards = dealerHand.length.clamp(1, 5);
                final maxPlayerCardsPerRow = maxCardsInHand.clamp(1, 4);
                final estimatedRows = 1 + (isWide ? 1 : handCount);
                final markingsHeight = TableMarkings.heightFor(availableWidth);
                final heightBasedCardWidth =
                    ((constraints.maxHeight - markingsHeight) /
                            (4.4 + estimatedRows * 1.45))
                        .clamp(36.0, 112.0)
                        .toDouble();
                final dealerRowWidth = math.max(
                  0.0,
                  availableWidth - (maxDealerCards - 1) * 6,
                );
                final dealerCardWidth = math.min(
                  heightBasedCardWidth,
                  dealerRowWidth / maxDealerCards,
                );
                final widthBasedPlayerCard = math.max(
                  0.0,
                  (handWidth - 32 - (maxPlayerCardsPerRow - 1) * 6) /
                      maxPlayerCardsPerRow,
                );
                final playerCardWidth = math.min(
                  heightBasedCardWidth,
                  widthBasedPlayerCard,
                );

                return FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.topCenter,
                  child: SizedBox(
                    width: constraints.maxWidth,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(
                            width: availableWidth,
                            child: constraints.maxWidth < 600
                                ? Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      // Keep count fully on-screen on phones
                                      // (old +64px nudge was clipping True count).
                                      Align(
                                        alignment: Alignment.centerRight,
                                        child: _buildShoeInfo(fontSize: 11),
                                      ),
                                      SizedBox(
                                        key: _shoeKey,
                                        width: 1,
                                        height: 1,
                                      ),
                                      _buildDealerSection(
                                        textTheme,
                                        dealerTotalText,
                                        dealerCardWidth,
                                      ),
                                    ],
                                  )
                                : Stack(
                                    children: [
                                      Center(
                                        child: _buildDealerSection(
                                          textTheme,
                                          dealerTotalText,
                                          dealerCardWidth,
                                        ),
                                      ),
                                      Align(
                                        alignment: Alignment.topRight,
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.end,
                                          children: [
                                            SizedBox(
                                              key: _shoeKey,
                                              width: 1,
                                              height: 1,
                                            ),
                                            _buildShoeInfo(),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                          const SizedBox(height: 12),

                          _buildStatus(),
                          TableMarkings(width: availableWidth),
                          SizedBox(
                            height: 92,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                const Expanded(child: SizedBox.shrink()),
                                SizedBox(
                                  width: 110,
                                  height: 92,
                                  child: _TableBetChips(
                                    betAmount: widget.isRoundActive
                                        ? widget.committedWagers
                                              .round()
                                              .clamp(0, 1 << 30)
                                        : currentBet,
                                    isBetting:
                                        isBetting && !_isBankrollAnimating,
                                    bankrollKey: _bankrollTextKey,
                                  ),
                                ),
                                Expanded(
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: Padding(
                                      padding: const EdgeInsets.only(left: 18),
                                      child: _buildTableSideActions(),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          if (hasSidePanels)
                            Stack(
                              alignment: Alignment.topCenter,
                              children: [
                                SizedBox(
                                  width: availableWidth,
                                  child: Center(
                                    child: SizedBox(
                                      width: playerAreaWidth,
                                      child: _buildPlayerAreaWithControls(
                                        textTheme,
                                        cardWidth: playerCardWidth,
                                        handWidth: handWidth,
                                      ),
                                    ),
                                  ),
                                ),
                                Align(
                                  alignment: Alignment.topLeft,
                                  child: SizedBox(
                                    width: 150,
                                    child: _BettingPanel(
                                      bankroll: _displayedBankroll,
                                      bankrollKey: _bankrollTextKey,
                                      bankrollGain: _bankrollGainIndicator,
                                      bankrollLoss: _bankrollLossIndicator,
                                      currentBet: currentBet,
                                      isBetting:
                                          isBetting && !_isBankrollAnimating,
                                      onIncreaseBet: onIncreaseBet,
                                      onDecreaseBet: onDecreaseBet,
                                      onIncreaseBetBy: onIncreaseBetBy,
                                      onAllIn: onAllIn,
                                    ),
                                  ),
                                ),
                              ],
                            )
                          else ...[
                            _buildPlayerAreaWithControls(
                              textTheme,
                              cardWidth: playerCardWidth,
                              handWidth: handWidth,
                            ),
                            const SizedBox(height: 8),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: _BettingPanel(
                                    bankroll: _displayedBankroll,
                                    bankrollKey: _bankrollTextKey,
                                    bankrollGain: _bankrollGainIndicator,
                                    bankrollLoss: _bankrollLossIndicator,
                                    currentBet: currentBet,
                                    isBetting:
                                        isBetting && !_isBankrollAnimating,
                                    onIncreaseBet: onIncreaseBet,
                                    onDecreaseBet: onDecreaseBet,
                                    onIncreaseBetBy: onIncreaseBetBy,
                                    onAllIn: onAllIn,
                                  ),
                                ),
                              ],
                            ),
                          ],

                          const SizedBox(height: 8),
                          _buildActionButtons(context),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        for (final flight in _cardFlights)
          AnimatedBuilder(
            animation: flight.controller,
            builder: (context, child) {
              final progress = Curves.easeOutCubic.transform(
                flight.controller.value,
              );
              final position = Offset.lerp(flight.start, flight.end, progress)!;
              return Positioned(
                left: position.dx - flight.width / 2,
                top: position.dy - flight.height / 2,
                width: flight.width,
                height: flight.height,
                child: child!,
              );
            },
            child: pcw.PlayingCardView(
              card: flight.card.pkgCard,
              showBack: true,
            ),
          ),
        for (final flight in _moneyFlights)
          AnimatedBuilder(
            animation: flight.controller,
            builder: (context, child) {
              final progress = Curves.easeInOut.transform(
                flight.controller.value,
              );
              final position = Offset.lerp(flight.start, flight.end, progress)!;
              return Positioned(
                left: position.dx - 14,
                top: position.dy - 14,
                child: child!,
              );
            },
            child: Image.asset('lib/assets/Chip.png', width: 28, height: 28),
          ),
      ],
    );
  }
}

class _DealButton extends StatefulWidget {
  const _DealButton({required this.onPressed});

  final VoidCallback? onPressed;

  @override
  State<_DealButton> createState() => _DealButtonState();
}

class _DealButtonState extends State<_DealButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    if (widget.onPressed != null) _pulse.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant _DealButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.onPressed == null && widget.onPressed != null) {
      _pulse.repeat(reverse: true);
    } else if (oldWidget.onPressed != null && widget.onPressed == null) {
      _pulse
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, child) {
        final glow = widget.onPressed == null
            ? 0.0
            : 0.25 + _pulse.value * 0.35;
        return SizedBox(
          width: 108,
          height: 48,
          child: ElevatedButton(
            onPressed: widget.onPressed,
            style: ElevatedButton.styleFrom(
              elevation: widget.onPressed == null ? 0 : 4 + _pulse.value * 4,
              backgroundColor: widget.onPressed == null
                  ? Colors.white24
                  : Color.lerp(
                      const Color(0xFFC9A227),
                      const Color(0xFFE8C872),
                      _pulse.value,
                    ),
              foregroundColor: Colors.black,
              disabledForegroundColor: Colors.white54,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: Color.fromRGBO(255, 236, 170, glow),
                  width: 2,
                ),
              ),
            ),
            child: child,
          ),
        );
      },
      child: const Text(
        'Deal',
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.6,
        ),
      ),
    );
  }
}

class _PulsingActionButton extends StatefulWidget {
  const _PulsingActionButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  State<_PulsingActionButton> createState() => _PulsingActionButtonState();
}

class _PulsingActionButtonState extends State<_PulsingActionButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    if (widget.onPressed != null) _pulse.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant _PulsingActionButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.onPressed == null && widget.onPressed != null) {
      _pulse.repeat(reverse: true);
    } else if (oldWidget.onPressed != null && widget.onPressed == null) {
      _pulse
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, child) {
        final alpha = 0.12 + _pulse.value * 0.24;
        return ElevatedButton(
          onPressed: widget.onPressed,
          style: widget.onPressed == null
              ? null
              : ElevatedButton.styleFrom(
                  backgroundColor: Color.fromRGBO(232, 200, 114, alpha),
                  foregroundColor: Colors.white,
                ),
          child: child,
        );
      },
      child: Text(widget.label),
    );
  }
}

class _DealtCard extends StatefulWidget {
  const _DealtCard({
    required this.card,
    required this.showBack,
    required this.onRevealed,
  });

  final PlayingCard card;
  final bool showBack;
  final VoidCallback onRevealed;

  @override
  State<_DealtCard> createState() => _DealtCardState();
}

class _DealtCardState extends State<_DealtCard> {
  final _controller = FlipCardController();
  bool _revealRequested = false;

  @override
  void initState() {
    super.initState();
    _flipIfRevealed();
  }

  @override
  void didUpdateWidget(covariant _DealtCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.showBack && !widget.showBack) _flipIfRevealed();
  }

  void _flipIfRevealed() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.showBack || _revealRequested) return;
      _revealRequested = true;
      _controller.flipToFront();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FlipCard(
      controller: _controller,
      initialSide: CardSide.back,
      animationDuration: const Duration(milliseconds: 360),
      onFlipDone: (side) {
        if (side == CardSide.front) widget.onRevealed();
      },
      frontWidget: pcw.PlayingCardView(card: widget.card.pkgCard),
      backWidget: pcw.PlayingCardView(
        card: widget.card.pkgCard,
        showBack: true,
      ),
    );
  }
}

class _BettingPanel extends StatelessWidget {
  const _BettingPanel({
    required this.bankroll,
    required this.bankrollKey,
    required this.bankrollGain,
    required this.bankrollLoss,
    required this.currentBet,
    required this.isBetting,
    required this.onIncreaseBet,
    required this.onDecreaseBet,
    required this.onIncreaseBetBy,
    required this.onAllIn,
  });

  final double bankroll;
  final GlobalKey bankrollKey;
  final double bankrollGain;
  final double bankrollLoss;
  final int currentBet;
  final bool isBetting;
  final VoidCallback onIncreaseBet;
  final VoidCallback onDecreaseBet;
  final ValueChanged<int> onIncreaseBetBy;
  final VoidCallback onAllIn;

  Widget _betShortcut(String label, VoidCallback? onPressed) {
    return TextButton(
      style: TextButton.styleFrom(
        padding: EdgeInsets.zero,
        minimumSize: const Size(0, 40),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.compact,
      ),
      onPressed: onPressed,
      child: Text(label, maxLines: 1, style: const TextStyle(fontSize: 12)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                key: bankrollKey,
                'Bankroll: ${formatUnits(bankroll)} units',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
              if (bankrollGain > 0)
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: Text(
                    '+${formatUnits(bankrollGain)}',
                    style: const TextStyle(
                      color: Colors.greenAccent,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),
              if (bankrollLoss > 0)
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: Text(
                    '-${formatUnits(bankrollLoss)}',
                    style: const TextStyle(
                      color: Colors.redAccent,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Bet: $currentBet',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.remove_circle_outline),
              onPressed: isBetting ? onDecreaseBet : null,
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.add_circle_outline),
              onPressed: isBetting ? onIncreaseBet : null,
            ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: _betShortcut(
                '+20',
                isBetting ? () => onIncreaseBetBy(20) : null,
              ),
            ),
            const SizedBox(width: 2),
            Expanded(
              child: _betShortcut(
                '+50',
                isBetting ? () => onIncreaseBetBy(50) : null,
              ),
            ),
            const SizedBox(width: 2),
            Expanded(
              child: _betShortcut('All In', isBetting ? onAllIn : null),
            ),
          ],
        ),
      ],
    );
  }
}

class _ChipFlight {
  const _ChipFlight({
    required this.controller,
    required this.start,
    required this.end,
    required this.landingPosition,
  });

  final AnimationController controller;
  final Offset start;
  final Offset end;
  final Offset landingPosition;
}

/// Animated chip stack that sits on the felt and grows/shrinks with the bet.
class _TableBetChips extends StatefulWidget {
  const _TableBetChips({
    required this.betAmount,
    required this.isBetting,
    required this.bankrollKey,
  });

  final int betAmount;
  final bool isBetting;
  final GlobalKey bankrollKey;

  @override
  State<_TableBetChips> createState() => _TableBetChipsState();
}

class _TableBetChipsState extends State<_TableBetChips>
    with TickerProviderStateMixin {
  static const _chipSize = 34.0;
  static const _stackStep = 5.0;
  static const _maxVisibleChips = 16;
  static const _maxQueuedPerUpdate = 12;

  final _random = math.Random();
  final _stackKey = GlobalKey();
  final List<Offset> _placedChips = [];
  final List<_ChipFlight> _flights = [];
  int _queuedChipAnimations = 0;
  Timer? _queueTimer;
  late final AnimationController _pulseController;

  /// Maps bet size to how many chips we show (capped for large all-ins).
  static int chipsForBet(int bet) {
    if (bet <= 0) return 0;
    if (bet <= _maxVisibleChips) return bet;
    return _maxVisibleChips;
  }

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _syncPulse();
    final initial = chipsForBet(widget.betAmount);
    for (var i = 0; i < initial; i++) {
      _placedChips.add(_stackOffset(i));
    }
  }

  @override
  void didUpdateWidget(covariant _TableBetChips oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isBetting != oldWidget.isBetting) _syncPulse();
    if (widget.betAmount == oldWidget.betAmount) return;

    final target = chipsForBet(widget.betAmount);
    final current = _placedChips.length + _flights.length + _queuedChipAnimations;
    if (target > current) {
      final toAdd = math.min(target - current, _maxQueuedPerUpdate);
      _queuedChipAnimations += toAdd;
      _queueTimer?.cancel();
      _drainQueue();
      // Snap any remainder so large jumps still reach the target height.
      final remainder = target - (_placedChips.length + _flights.length + _queuedChipAnimations);
      if (remainder > 0) {
        setState(() {
          for (var i = 0; i < remainder; i++) {
            _placedChips.add(_stackOffset(_placedChips.length));
          }
        });
      }
    } else if (target < current) {
      var toRemove = current - target;
      while (toRemove > 0 && _queuedChipAnimations > 0) {
        _queuedChipAnimations--;
        toRemove--;
      }
      while (toRemove > 0) {
        _removeChip();
        toRemove--;
      }
    }
  }

  void _syncPulse() {
    if (widget.isBetting) {
      if (!_pulseController.isAnimating) {
        _pulseController.repeat(reverse: true);
      }
    } else {
      _pulseController
        ..stop()
        ..value = 0;
    }
  }

  Offset _stackOffset(int index) {
    final wobble = (index.isEven ? -1.2 : 1.2) + _random.nextDouble() * 1.4;
    return Offset(wobble, -index * _stackStep);
  }

  void _drainQueue() {
    if (!mounted || _queuedChipAnimations <= 0) return;
    _queuedChipAnimations--;
    _animateChip();
    if (_queuedChipAnimations > 0) {
      _queueTimer = Timer(const Duration(milliseconds: 55), _drainQueue);
    }
  }

  void _removeChip() {
    if (_flights.isNotEmpty) {
      final flight = _flights.removeLast();
      flight.controller.dispose();
      setState(() {});
      return;
    }
    if (_placedChips.isNotEmpty) {
      setState(_placedChips.removeLast);
    }
  }

  void _animateChip() {
    if (!mounted) return;
    final stackBox = _stackKey.currentContext?.findRenderObject();
    final bankrollBox = widget.bankrollKey.currentContext?.findRenderObject();
    if (stackBox is! RenderBox || bankrollBox is! RenderBox) {
      setState(() => _placedChips.add(_stackOffset(_placedChips.length)));
      return;
    }

    final stackOrigin = stackBox.localToGlobal(Offset.zero);
    final bankrollCenter = bankrollBox.localToGlobal(
      bankrollBox.size.center(Offset.zero),
    );
    final landing = _stackOffset(_placedChips.length + _flights.length);
    final end = _landingInStack(landing, stackBox.size);
    final flight = _ChipFlight(
      controller: AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 420),
      ),
      start:
          bankrollCenter -
          stackOrigin -
          const Offset(_chipSize / 2, _chipSize / 2),
      end: end,
      landingPosition: landing,
    );

    setState(() => _flights.add(flight));
    flight.controller
      ..addStatusListener((status) {
        if (status != AnimationStatus.completed) return;
        if (mounted) {
          setState(() {
            _flights.remove(flight);
            _placedChips.add(flight.landingPosition);
          });
        }
        flight.controller.dispose();
      })
      ..forward();
  }

  @override
  void dispose() {
    _queueTimer?.cancel();
    _pulseController.dispose();
    for (final flight in _flights) {
      flight.controller.dispose();
    }
    super.dispose();
  }

  Offset _landingInStack(Offset landing, Size stackSize) {
    return Offset(
      stackSize.width / 2 - _chipSize / 2 + landing.dx,
      stackSize.height - _chipSize - 14 + landing.dy,
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final stackSize = Size(constraints.maxWidth, constraints.maxHeight);
        return AnimatedBuilder(
          animation: _pulseController,
          builder: (context, child) {
            final lift = widget.isBetting ? _pulseController.value * 3.0 : 0.0;
            final scale = widget.isBetting
                ? 1.0 + _pulseController.value * 0.04
                : 1.0;
            return Transform.translate(
              offset: Offset(0, -lift),
              child: Transform.scale(scale: scale, child: child),
            );
          },
          child: Stack(
            key: _stackKey,
            clipBehavior: Clip.none,
            children: [
              for (final chip in _placedChips)
                Positioned(
                  left: _landingInStack(chip, stackSize).dx,
                  top: _landingInStack(chip, stackSize).dy,
                  child: Image.asset(
                    'lib/assets/Chip.png',
                    width: _chipSize,
                    height: _chipSize,
                  ),
                ),
              if (widget.betAmount > 0)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Text(
                    '${widget.betAmount}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      shadows: [Shadow(color: Colors.black87, blurRadius: 4)],
                    ),
                  ),
                ),
              for (final flight in _flights)
                AnimatedBuilder(
                  animation: flight.controller,
                  builder: (context, child) {
                    final t = Curves.easeOutCubic.transform(
                      flight.controller.value,
                    );
                    final opacity = (flight.controller.value / 0.15)
                        .clamp(0.0, 1.0)
                        .toDouble();
                    final pos = Offset.lerp(flight.start, flight.end, t)!;
                    return Positioned(
                      left: pos.dx,
                      top: pos.dy,
                      child: Opacity(opacity: opacity, child: child),
                    );
                  },
                  child: Image.asset(
                    'lib/assets/Chip.png',
                    width: _chipSize,
                    height: _chipSize,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
