class DecisionRecord {
  DecisionRecord({
    required this.handKey,
    required this.dealerUpcard,
    required this.playerAction,
    required this.correctAction,
    required this.isCorrect,
    required this.trueCountAtDecision,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();

  final String handKey;
  final String dealerUpcard;
  final String playerAction;
  final String correctAction;
  final bool isCorrect;
  final double trueCountAtDecision;
  final DateTime timestamp;

  Map<String, dynamic> toMap() => {
    'handKey': handKey,
    'dealerUpcard': dealerUpcard,
    'playerAction': playerAction,
    'correctAction': correctAction,
    'isCorrect': isCorrect,
    'trueCountAtDecision': trueCountAtDecision,
    'timestamp': timestamp.toIso8601String(),
  };
}
