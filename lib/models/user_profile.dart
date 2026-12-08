import 'package:blackjack/models/house_rules.dart';

class TrainingStats {
  const TrainingStats({
    this.handsPlayed = 0,
    this.hintsUsed = 0,
    this.insuranceDecisions = 0,
    this.bookCorrectDecisions = 0,
    this.bookTotalDecisions = 0,
    this.handsWithDeviation = 0,
    this.deviationWins = 0,
  });

  final int handsPlayed;
  final int hintsUsed;
  final int insuranceDecisions;
  final int bookCorrectDecisions;
  final int bookTotalDecisions;
  /// Hands where the player made at least one off-book decision.
  final int handsWithDeviation;
  /// Those deviation hands that still won.
  final int deviationWins;

  double get bookAccuracy =>
      bookTotalDecisions == 0 ? 0 : bookCorrectDecisions / bookTotalDecisions;

  double get deviationSuccessRate =>
      handsWithDeviation == 0 ? 0 : deviationWins / handsWithDeviation;

  String get bookAccuracyFraction =>
      '$bookCorrectDecisions/$bookTotalDecisions';

  String get deviationSuccessFraction =>
      '$deviationWins/$handsWithDeviation';

  factory TrainingStats.fromMap(Map<String, dynamic>? map) {
    if (map == null) return const TrainingStats();
    return TrainingStats(
      handsPlayed: (map['handsPlayed'] as num?)?.toInt() ?? 0,
      hintsUsed: (map['hintsUsed'] as num?)?.toInt() ?? 0,
      insuranceDecisions: (map['insuranceDecisions'] as num?)?.toInt() ?? 0,
      bookCorrectDecisions: (map['bookCorrectDecisions'] as num?)?.toInt() ?? 0,
      bookTotalDecisions: (map['bookTotalDecisions'] as num?)?.toInt() ?? 0,
      handsWithDeviation: (map['handsWithDeviation'] as num?)?.toInt() ?? 0,
      deviationWins: (map['deviationWins'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toMap() => {
    'handsPlayed': handsPlayed,
    'hintsUsed': hintsUsed,
    'insuranceDecisions': insuranceDecisions,
    'bookCorrectDecisions': bookCorrectDecisions,
    'bookTotalDecisions': bookTotalDecisions,
    'handsWithDeviation': handsWithDeviation,
    'deviationWins': deviationWins,
  };
}

class UserProfile {
  const UserProfile({
    required this.uid,
    required this.email,
    this.displayName = '',
    required this.createdAt,
    this.bankroll = 100,
    this.trainingStats = const TrainingStats(),
    this.isGuest = false,
    this.houseRules = HouseRules.defaults,
  });

  final String uid;
  final String email;
  final String displayName;
  final DateTime createdAt;
  final double bankroll;
  final TrainingStats trainingStats;
  final bool isGuest;
  final HouseRules houseRules;

  factory UserProfile.fromMap(String uid, Map<String, dynamic> map) {
    return UserProfile(
      uid: uid,
      email: map['email'] as String? ?? '',
      displayName: map['displayName'] as String? ?? '',
      createdAt: DateTime.tryParse(map['createdAt'] as String? ?? '') ??
          DateTime.now(),
      bankroll: (map['bankroll'] as num?)?.toDouble() ?? 100,
      trainingStats: TrainingStats.fromMap(
        map['trainingStats'] as Map<String, dynamic>?,
      ),
      isGuest: map['isGuest'] as bool? ?? false,
      houseRules: HouseRules.fromMap(
        map['houseRules'] as Map<String, dynamic>?,
      ),
    );
  }

  Map<String, dynamic> toMap() => {
    'email': email,
    'displayName': displayName,
    'createdAt': createdAt.toIso8601String(),
    'bankroll': bankroll,
    'trainingStats': trainingStats.toMap(),
    'isGuest': isGuest,
    'houseRules': houseRules.toMap(),
  };
}

class ArcadeSessionSummary {
  const ArcadeSessionSummary({
    required this.id,
    required this.startedAt,
    required this.endedAt,
    required this.handsPlayed,
    required this.correct,
    required this.total,
    required this.accuracy,
    required this.byAction,
    required this.endingBankroll,
  });

  final String id;
  final DateTime startedAt;
  final DateTime endedAt;
  final int handsPlayed;
  final int correct;
  final int total;
  final double accuracy;
  final Map<String, Map<String, int>> byAction;
  final double endingBankroll;

  factory ArcadeSessionSummary.fromMap(String id, Map<String, dynamic> map) {
    final rawByAction = map['byAction'] as Map<String, dynamic>? ?? {};
    final byAction = <String, Map<String, int>>{};
    for (final entry in rawByAction.entries) {
      final nested = entry.value as Map<String, dynamic>? ?? {};
      byAction[entry.key] = {
        'correct': (nested['correct'] as num?)?.toInt() ?? 0,
        'total': (nested['total'] as num?)?.toInt() ?? 0,
      };
    }
    return ArcadeSessionSummary(
      id: id,
      startedAt: DateTime.tryParse(map['startedAt'] as String? ?? '') ??
          DateTime.now(),
      endedAt:
          DateTime.tryParse(map['endedAt'] as String? ?? '') ?? DateTime.now(),
      handsPlayed: (map['handsPlayed'] as num?)?.toInt() ?? 0,
      correct: (map['correct'] as num?)?.toInt() ?? 0,
      total: (map['total'] as num?)?.toInt() ?? 0,
      accuracy: (map['accuracy'] as num?)?.toDouble() ?? 0,
      byAction: byAction,
      endingBankroll: (map['endingBankroll'] as num?)?.toDouble() ?? 0,
    );
  }
}
