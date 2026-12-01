import 'package:blackjack/models/decision_record.dart';
import 'package:blackjack/models/user_profile.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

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
  }) async {
    final profile = UserProfile(
      uid: uid,
      email: email,
      displayName: displayName,
      createdAt: DateTime.now(),
    );
    await _userDoc(uid).set(profile.toMap());
    return profile;
  }

  Future<UserProfile?> getProfile(String uid) async {
    final snap = await _userDoc(uid).get();
    if (!snap.exists || snap.data() == null) return null;
    return UserProfile.fromMap(uid, snap.data()!);
  }

  /// Loads the profile, creating a default one if the Auth user exists but
  /// Firestore is missing the document (e.g. interrupted first signup).
  Future<UserProfile> ensureProfile({
    required String uid,
    required String email,
    String displayName = '',
  }) async {
    final existing = await getProfile(uid);
    if (existing != null) return existing;
    return createProfile(uid: uid, email: email, displayName: displayName);
  }

  Future<void> updateBankroll(String uid, double bankroll) {
    return _userDoc(uid).update({'bankroll': bankroll});
  }

  Future<void> bumpTrainingStats(
    String uid, {
    int handsPlayed = 0,
    int hintsUsed = 0,
    int insuranceDecisions = 0,
  }) {
    final updates = <String, dynamic>{};
    if (handsPlayed != 0) {
      updates['trainingStats.handsPlayed'] = FieldValue.increment(handsPlayed);
    }
    if (hintsUsed != 0) {
      updates['trainingStats.hintsUsed'] = FieldValue.increment(hintsUsed);
    }
    if (insuranceDecisions != 0) {
      updates['trainingStats.insuranceDecisions'] = FieldValue.increment(
        insuranceDecisions,
      );
    }
    if (updates.isEmpty) return Future.value();
    return _userDoc(uid).update(updates);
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

  Future<List<DecisionRecord>> listSessionDecisions(
    String uid,
    String sessionId,
  ) async {
    final snap = await _userDoc(uid)
        .collection('arcadeSessions')
        .doc(sessionId)
        .collection('decisions')
        .orderBy('timestamp')
        .get();
    return snap.docs.map((d) {
      final m = d.data();
      return DecisionRecord(
        handKey: m['handKey'] as String? ?? '',
        dealerUpcard: m['dealerUpcard'] as String? ?? '',
        playerAction: m['playerAction'] as String? ?? '',
        correctAction: m['correctAction'] as String? ?? '',
        isCorrect: m['isCorrect'] as bool? ?? false,
        trueCountAtDecision:
            (m['trueCountAtDecision'] as num?)?.toDouble() ?? 0,
        timestamp: DateTime.tryParse(m['timestamp'] as String? ?? '') ??
            DateTime.now(),
      );
    }).toList();
  }
}
