enum Soft17Rule { stand, hit }

enum BlackjackPayout { threeToTwo, sixToFive }

enum DoubleRestriction { anyTwo, nineToEleven, tenEleven }

enum InsuranceBetSize { half, full }

class HouseRules {
  const HouseRules({
    required this.numDecks,
    required this.soft17,
    required this.blackjackPayout,
    required this.doubleAfterSplit,
    required this.doubleOn,
    required this.maxHandsFromSplits,
    required this.resplitAces,
    required this.hitSplitAces,
    required this.lateSurrender,
    required this.insuranceBetSize,
  });

  final int numDecks;
  final Soft17Rule soft17;
  final BlackjackPayout blackjackPayout;
  final bool doubleAfterSplit;
  final DoubleRestriction doubleOn;
  final int maxHandsFromSplits;
  final bool resplitAces;
  final bool hitSplitAces;
  final bool lateSurrender;
  final InsuranceBetSize insuranceBetSize;

  static const defaults = HouseRules(
    numDecks: 6,
    soft17: Soft17Rule.stand,
    blackjackPayout: BlackjackPayout.threeToTwo,
    doubleAfterSplit: true,
    doubleOn: DoubleRestriction.anyTwo,
    maxHandsFromSplits: 4,
    resplitAces: false,
    hitSplitAces: true,
    lateSurrender: false,
    insuranceBetSize: InsuranceBetSize.half,
  );

  static const allowedDeckCounts = [1, 2, 4, 6, 8];
  static const allowedSplitCounts = [2, 3, 4];

  double get blackjackPayoutMultiplier =>
      blackjackPayout == BlackjackPayout.threeToTwo ? 1.5 : 1.2;

  bool allowsDoubleOnTotal(int total) {
    switch (doubleOn) {
      case DoubleRestriction.anyTwo:
        return true;
      case DoubleRestriction.nineToEleven:
        return total >= 9 && total <= 11;
      case DoubleRestriction.tenEleven:
        return total == 10 || total == 11;
    }
  }

  double insuranceCostFor(int wager) {
    if (insuranceBetSize == InsuranceBetSize.full) {
      return wager.toDouble();
    }
    return wager / 2.0;
  }

  String get summaryLine {
    final soft = soft17 == Soft17Rule.stand ? 'S17' : 'H17';
    final pay =
        blackjackPayout == BlackjackPayout.threeToTwo ? '3:2' : '6:5';
    final das = doubleAfterSplit ? 'DAS' : 'no DAS';
    final surr = lateSurrender ? 'LS' : 'no LS';
    return '${numDecks}D · $soft · $pay · $das · $surr';
  }

  HouseRules copyWith({
    int? numDecks,
    Soft17Rule? soft17,
    BlackjackPayout? blackjackPayout,
    bool? doubleAfterSplit,
    DoubleRestriction? doubleOn,
    int? maxHandsFromSplits,
    bool? resplitAces,
    bool? hitSplitAces,
    bool? lateSurrender,
    InsuranceBetSize? insuranceBetSize,
  }) {
    return HouseRules(
      numDecks: numDecks ?? this.numDecks,
      soft17: soft17 ?? this.soft17,
      blackjackPayout: blackjackPayout ?? this.blackjackPayout,
      doubleAfterSplit: doubleAfterSplit ?? this.doubleAfterSplit,
      doubleOn: doubleOn ?? this.doubleOn,
      maxHandsFromSplits: maxHandsFromSplits ?? this.maxHandsFromSplits,
      resplitAces: resplitAces ?? this.resplitAces,
      hitSplitAces: hitSplitAces ?? this.hitSplitAces,
      lateSurrender: lateSurrender ?? this.lateSurrender,
      insuranceBetSize: insuranceBetSize ?? this.insuranceBetSize,
    );
  }

  Map<String, dynamic> toMap() => {
    'numDecks': numDecks,
    'soft17': soft17.name,
    'blackjackPayout': blackjackPayout.name,
    'doubleAfterSplit': doubleAfterSplit,
    'doubleOn': doubleOn.name,
    'maxHandsFromSplits': maxHandsFromSplits,
    'resplitAces': resplitAces,
    'hitSplitAces': hitSplitAces,
    'lateSurrender': lateSurrender,
    'insuranceBetSize': insuranceBetSize.name,
  };

  factory HouseRules.fromMap(Map<String, dynamic>? map) {
    if (map == null) return HouseRules.defaults;
    final decks = (map['numDecks'] as num?)?.toInt() ?? 6;
    final splits = (map['maxHandsFromSplits'] as num?)?.toInt() ?? 4;
    return HouseRules(
      numDecks: allowedDeckCounts.contains(decks) ? decks : 6,
      soft17: Soft17Rule.values.firstWhere(
        (e) => e.name == map['soft17'],
        orElse: () => Soft17Rule.stand,
      ),
      blackjackPayout: BlackjackPayout.values.firstWhere(
        (e) => e.name == map['blackjackPayout'],
        orElse: () => BlackjackPayout.threeToTwo,
      ),
      doubleAfterSplit: map['doubleAfterSplit'] as bool? ?? true,
      doubleOn: DoubleRestriction.values.firstWhere(
        (e) => e.name == map['doubleOn'],
        orElse: () => DoubleRestriction.anyTwo,
      ),
      maxHandsFromSplits: allowedSplitCounts.contains(splits) ? splits : 4,
      resplitAces: map['resplitAces'] as bool? ?? false,
      hitSplitAces: map['hitSplitAces'] as bool? ?? true,
      lateSurrender: map['lateSurrender'] as bool? ?? false,
      insuranceBetSize: InsuranceBetSize.values.firstWhere(
        (e) => e.name == map['insuranceBetSize'],
        orElse: () => InsuranceBetSize.half,
      ),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HouseRules &&
        other.numDecks == numDecks &&
        other.soft17 == soft17 &&
        other.blackjackPayout == blackjackPayout &&
        other.doubleAfterSplit == doubleAfterSplit &&
        other.doubleOn == doubleOn &&
        other.maxHandsFromSplits == maxHandsFromSplits &&
        other.resplitAces == resplitAces &&
        other.hitSplitAces == hitSplitAces &&
        other.lateSurrender == lateSurrender &&
        other.insuranceBetSize == insuranceBetSize;
  }

  @override
  int get hashCode => Object.hash(
    numDecks,
    soft17,
    blackjackPayout,
    doubleAfterSplit,
    doubleOn,
    maxHandsFromSplits,
    resplitAces,
    hitSplitAces,
    lateSurrender,
    insuranceBetSize,
  );
}
