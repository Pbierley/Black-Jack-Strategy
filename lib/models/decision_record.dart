class DecisionRecord {
  DecisionRecord({
    required this.handKey,
    required this.dealerUpcard,
    required this.playerAction,
    required this.correctAction,
    required this.isCorrect,
    required this.trueCountAtDecision,
    this.handIndex = 0,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();

  final String handKey;
  final String dealerUpcard;
  final String playerAction;
  final String correctAction;
  final bool isCorrect;
  final double trueCountAtDecision;
  /// Which player hand this decision belonged to (0-based). Insurance uses 0.
  final int handIndex;
  final DateTime timestamp;

  Map<String, dynamic> toMap() => {
    'handKey': handKey,
    'dealerUpcard': dealerUpcard,
    'playerAction': playerAction,
    'correctAction': correctAction,
    'isCorrect': isCorrect,
    'trueCountAtDecision': trueCountAtDecision,
    'handIndex': handIndex,
    'timestamp': timestamp.toIso8601String(),
  };

  factory DecisionRecord.fromMap(Map<String, dynamic> m) {
    return DecisionRecord(
      handKey: m['handKey'] as String? ?? '',
      dealerUpcard: m['dealerUpcard'] as String? ?? '',
      playerAction: m['playerAction'] as String? ?? '',
      correctAction: m['correctAction'] as String? ?? '',
      isCorrect: m['isCorrect'] as bool? ?? false,
      trueCountAtDecision:
          (m['trueCountAtDecision'] as num?)?.toDouble() ?? 0,
      handIndex: (m['handIndex'] as num?)?.toInt() ?? 0,
      timestamp: DateTime.tryParse(m['timestamp'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}

enum HandOutcome { win, loss, push }

extension HandOutcomeX on HandOutcome {
  String get name => switch (this) {
    HandOutcome.win => 'win',
    HandOutcome.loss => 'loss',
    HandOutcome.push => 'push',
  };

  static HandOutcome fromName(String? value) {
    switch (value) {
      case 'win':
        return HandOutcome.win;
      case 'push':
        return HandOutcome.push;
      default:
        return HandOutcome.loss;
    }
  }
}

class HandResult {
  HandResult({
    required this.mode,
    required this.outcome,
    required this.handKey,
    required this.dealerUpcard,
    required this.playerTotal,
    required this.dealerTotal,
    required this.wager,
    required this.decisions,
    required this.bankrollAfter,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();

  final String mode; // training | arcade
  final HandOutcome outcome;
  final String handKey;
  final String dealerUpcard;
  final int playerTotal;
  final int dealerTotal;
  final int wager;
  final List<DecisionRecord> decisions;
  final double bankrollAfter;
  final DateTime timestamp;

  int get bookCorrect => decisions.where((d) => d.isCorrect).length;
  int get bookTotal => decisions.length;
  bool get deviated => decisions.any((d) => !d.isCorrect);

  Map<String, dynamic> toMap() => {
    'mode': mode,
    'outcome': outcome.name,
    'handKey': handKey,
    'dealerUpcard': dealerUpcard,
    'playerTotal': playerTotal,
    'dealerTotal': dealerTotal,
    'wager': wager,
    'bookCorrect': bookCorrect,
    'bookTotal': bookTotal,
    'deviated': deviated,
    'decisions': decisions.map((d) => d.toMap()).toList(),
    'bankrollAfter': bankrollAfter,
    'timestamp': timestamp.toIso8601String(),
  };
}
