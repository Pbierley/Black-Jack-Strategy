import 'package:blackjack/models/decision_record.dart';
import 'package:blackjack/models/house_rules.dart';
import 'package:blackjack/models/user_profile.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

class UserRepository {
  UserRepository({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) =>
      _db.collection('users').doc(uid);

  Future<UserProfile> createProfile({
    required String uid,
    required String email,
    String displayName = '',
    bool isGuest = false,
  }) async {
    final profile = UserProfile(
      uid: uid,
      email: email,
      displayName: displayName,
      createdAt: DateTime.now(),
      isGuest: isGuest,
    );
    await _userDoc(uid).set(profile.toMap());
    return profile;
  }

  Future<UserProfile?> getProfile(String uid) async {
    final snap = await _userDoc(uid).get();
    if (!snap.exists || snap.data() == null) return null;
    return UserProfile.fromMap(uid, snap.data()!);
  }

  Future<UserProfile> ensureProfile({
    required String uid,
    required String email,
    String displayName = '',
    bool isGuest = false,
  }) async {
    final existing = await getProfile(uid);
    if (existing != null) return existing;
    return createProfile(
      uid: uid,
      email: email,
      displayName: displayName,
      isGuest: isGuest,
    );
  }

  Future<void> updateBankroll(String uid, double bankroll) {
    return _userDoc(uid).update({'bankroll': bankroll});
  }

  Future<HouseRules> getHouseRules(String uid) async {
    final profile = await getProfile(uid);
    return profile?.houseRules ?? HouseRules.defaults;
  }

  Future<void> saveHouseRules(String uid, HouseRules rules) {
    return _userDoc(uid).set(
      {'houseRules': rules.toMap()},
      SetOptions(merge: true),
    );
  }

  Future<void> bumpTrainingStats(
    String uid, {
    int handsPlayed = 0,
    int hintsUsed = 0,
    int insuranceDecisions = 0,
    int bookCorrectDecisions = 0,
    int bookTotalDecisions = 0,
    int handsWithDeviation = 0,
    int deviationWins = 0,
  }) {
    final updates = <String, dynamic>{};
    void incr(String key, int value) {
      if (value != 0) updates[key] = FieldValue.increment(value);
    }

    incr('trainingStats.handsPlayed', handsPlayed);
    incr('trainingStats.hintsUsed', hintsUsed);
    incr('trainingStats.insuranceDecisions', insuranceDecisions);
    incr('trainingStats.bookCorrectDecisions', bookCorrectDecisions);
    incr('trainingStats.bookTotalDecisions', bookTotalDecisions);
    incr('trainingStats.handsWithDeviation', handsWithDeviation);
    incr('trainingStats.deviationWins', deviationWins);
    if (updates.isEmpty) return Future.value();
    return _userDoc(uid).update(updates);
  }

  /// Writes one settled hand immediately and bumps aggregate counters.
  Future<void> saveHandResult({
    required String uid,
    required HandResult hand,
    int hintsUsed = 0,
    int insuranceDecisions = 0,
  }) async {
    try {
      final handRef = _userDoc(uid).collection('hands').doc();
      await handRef.set(hand.toMap());

      await bumpTrainingStats(
        uid,
        handsPlayed: 1,
        hintsUsed: hintsUsed,
        insuranceDecisions: insuranceDecisions,
        bookCorrectDecisions: hand.bookCorrect,
        bookTotalDecisions: hand.bookTotal,
        handsWithDeviation: hand.deviated ? 1 : 0,
        deviationWins:
            hand.deviated && hand.outcome == HandOutcome.win ? 1 : 0,
      );
      await updateBankroll(uid, hand.bankrollAfter);
    } catch (e, st) {
      debugPrint('saveHandResult failed: $e\n$st');
      rethrow;
    }
  }

  Future<List<HandResult>> listRecentHands(String uid, {int limit = 30}) async {
    final snap = await _userDoc(uid)
        .collection('hands')
        .orderBy('timestamp', descending: true)
        .limit(limit)
        .get();
    return snap.docs.map((d) {
      final m = d.data();
      final rawDecisions = (m['decisions'] as List<dynamic>? ?? [])
          .cast<Map<String, dynamic>>();
      return HandResult(
        mode: m['mode'] as String? ?? '',
        outcome: HandOutcomeX.fromName(m['outcome'] as String?),
        handKey: m['handKey'] as String? ?? '',
        dealerUpcard: m['dealerUpcard'] as String? ?? '',
        playerTotal: (m['playerTotal'] as num?)?.toInt() ?? 0,
        dealerTotal: (m['dealerTotal'] as num?)?.toInt() ?? 0,
        wager: (m['wager'] as num?)?.toInt() ?? 0,
        decisions: rawDecisions.map(DecisionRecord.fromMap).toList(),
        bankrollAfter: (m['bankrollAfter'] as num?)?.toDouble() ?? 0,
        timestamp: DateTime.tryParse(m['timestamp'] as String? ?? '') ??
            DateTime.now(),
      );
    }).toList();
  }

  Future<String> saveArcadeSession({
    required String uid,
    required DateTime startedAt,
    required DateTime endedAt,
    required int handsPlayed,
    required List<DecisionRecord> decisions,
    required double endingBankroll,
  }) async {
    final correct = decisions.where((d) => d.isCorrect).length;
    final total = decisions.length;
    final accuracy = total == 0 ? 0.0 : correct / total;

    final byAction = <String, Map<String, int>>{};
    for (final d in decisions) {
      final bucket = byAction.putIfAbsent(
        d.playerAction,
        () => {'correct': 0, 'total': 0},
      );
      bucket['total'] = bucket['total']! + 1;
      if (d.isCorrect) bucket['correct'] = bucket['correct']! + 1;
    }

    final sessionRef = _userDoc(uid).collection('arcadeSessions').doc();
    await sessionRef.set({
      'startedAt': startedAt.toIso8601String(),
      'endedAt': endedAt.toIso8601String(),
      'handsPlayed': handsPlayed,
      'correct': correct,
      'total': total,
      'accuracy': accuracy,
      'byAction': byAction,
      'endingBankroll': endingBankroll,
    });

    final batch = _db.batch();
    for (final d in decisions) {
      final doc = sessionRef.collection('decisions').doc();
      batch.set(doc, d.toMap());
    }
    await batch.commit();
    await updateBankroll(uid, endingBankroll);
    return sessionRef.id;
  }

  Future<List<ArcadeSessionSummary>> listArcadeSessions(String uid) async {
    final snap = await _userDoc(uid)
        .collection('arcadeSessions')
        .orderBy('endedAt', descending: true)
        .limit(50)
        .get();
    return snap.docs
        .map((d) => ArcadeSessionSummary.fromMap(d.id, d.data()))
        .toList();
  }
}
