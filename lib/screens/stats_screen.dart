import 'package:blackjack/models/decision_record.dart';
import 'package:blackjack/models/user_profile.dart';
import 'package:blackjack/services/user_repository.dart';
import 'package:flutter/material.dart';

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key, required this.uid});

  final String uid;

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  final _users = UserRepository();
  UserProfile? _profile;
  List<ArcadeSessionSummary> _sessions = [];
  List<HandResult> _recentHands = [];
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final profile = await _users.getProfile(widget.uid);
      final sessions = await _users.listArcadeSessions(widget.uid);
      final hands = await _users.listRecentHands(widget.uid);
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _sessions = sessions;
        _recentHands = hands;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  String _pct(double rate) => '${(rate * 100).toStringAsFixed(1)}%';

  @override
  Widget build(BuildContext context) {
    final stats = _profile?.trainingStats;
    return Scaffold(
      backgroundColor: const Color(0xFF06311A),
      appBar: AppBar(
        title: const Text('Stats / History'),
        backgroundColor: const Color(0xFF0F5530),
        foregroundColor: Colors.white,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  if (_error != null)
                    Text(
                      _error!,
                      style: const TextStyle(color: Colors.redAccent),
                    ),
                  const Text(
                    'Overall',
                    style: TextStyle(
                      color: Color(0xFFE8C872),
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _StatRow('Hands played', '${stats?.handsPlayed ?? 0}'),
                  _StatRow('Hints used', '${stats?.hintsUsed ?? 0}'),
                  _StatRow(
                    'Insurance decisions',
                    '${stats?.insuranceDecisions ?? 0}',
                  ),
                  _StatRow(
                    'Book accuracy',
                    stats == null || stats.bookTotalDecisions == 0
                        ? '—'
                        : '${stats.bookAccuracyFraction}  (${_pct(stats.bookAccuracy)})',
                  ),
                  _StatRow(
                    'Deviation success',
                    stats == null || stats.handsWithDeviation == 0
                        ? '—'
                        : '${stats.deviationSuccessFraction}  (${_pct(stats.deviationSuccessRate)})',
                  ),
                  const Padding(
                    padding: EdgeInsets.only(top: 4, bottom: 8),
                    child: Text(
                      'Deviation success = wins on hands where you left basic strategy, as a fraction and percent.',
                      style: TextStyle(color: Colors.white54, fontSize: 12),
                    ),
                  ),
                  _StatRow(
                    'Bankroll',
                    _profile == null
                        ? '—'
                        : _profile!.bankroll ==
                                  _profile!.bankroll.roundToDouble()
                              ? '${_profile!.bankroll.round()}'
                              : _profile!.bankroll.toStringAsFixed(1),
                  ),
                  const SizedBox(height: 28),
                  const Text(
                    'Recent hands',
                    style: TextStyle(
                      color: Color(0xFFE8C872),
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (_recentHands.isEmpty)
                    const Text(
                      'No hands saved yet. Play a round and it will show up here.',
                      style: TextStyle(color: Colors.white70),
                    )
                  else
                    ..._recentHands.map((h) {
                      final book = h.bookTotal == 0
                          ? 'no decisions'
                          : '${h.bookCorrect}/${h.bookTotal} book';
                      final dev = h.deviated
                          ? (h.outcome == HandOutcome.win
                                ? 'deviated · won'
                                : 'deviated · ${h.outcome.name}')
                          : 'followed book';
                      return Card(
                        color: const Color(0xFF0F5530),
                        child: ListTile(
                          dense: true,
                          title: Text(
                            '${h.mode} · ${h.handKey} vs ${h.dealerUpcard} · ${h.outcome.name}',
                            style: const TextStyle(
                              color: Color(0xFFE8C872),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          subtitle: Text(
                            '$book · $dev',
                            style: const TextStyle(color: Colors.white70),
                          ),
                        ),
                      );
                    }),
                  const SizedBox(height: 28),
                  const Text(
                    'Arcade sessions',
                    style: TextStyle(
                      color: Color(0xFFE8C872),
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (_sessions.isEmpty)
                    const Text(
                      'No completed arcade shoes yet.',
                      style: TextStyle(color: Colors.white70),
                    )
                  else
                    ..._sessions.map((s) {
                      final date =
                          '${s.endedAt.year}-${s.endedAt.month.toString().padLeft(2, '0')}-${s.endedAt.day.toString().padLeft(2, '0')}';
                      return Card(
                        color: const Color(0xFF0F5530),
                        child: ListTile(
                          title: Text(
                            '${(s.accuracy * 100).toStringAsFixed(1)}% accuracy',
                            style: const TextStyle(
                              color: Color(0xFFE8C872),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          subtitle: Text(
                            '$date · ${s.correct}/${s.total} correct · '
                            '${s.handsPlayed} hands',
                            style: const TextStyle(color: Colors.white70),
                          ),
                        ),
                      );
                    }),
                ],
              ),
            ),
    );
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: const TextStyle(color: Colors.white70)),
          ),
          Text(value, style: const TextStyle(color: Colors.white)),
        ],
      ),
    );
  }
}
