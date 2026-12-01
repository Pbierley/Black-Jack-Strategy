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
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _sessions = sessions;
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
                    Text(_error!, style: const TextStyle(color: Colors.redAccent)),
                  const Text(
                    'Training',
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
                      'No arcade shoes yet. Play Arcade mode to record one.',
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
