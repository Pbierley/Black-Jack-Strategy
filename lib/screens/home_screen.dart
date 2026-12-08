import 'package:blackjack/logic/table.dart';
import 'package:blackjack/models/house_rules.dart';
import 'package:blackjack/models/play_mode.dart';
import 'package:blackjack/screens/house_rules_screen.dart';
import 'package:blackjack/screens/stats_screen.dart';
import 'package:blackjack/services/auth_service.dart';
import 'package:blackjack/services/user_repository.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.user});

  final User user;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _users = UserRepository();
  double? _bankroll;
  HouseRules _rules = HouseRules.defaults;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final profile = await _users.ensureProfile(
        uid: widget.user.uid,
        email: widget.user.email ?? '',
        displayName: widget.user.displayName ?? '',
        isGuest: widget.user.isAnonymous,
      );
      if (!mounted) return;
      setState(() {
        _bankroll = profile.bankroll;
        _rules = profile.houseRules;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    }
  }

  Future<void> _openMode(PlayMode mode) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(mode == PlayMode.training ? 'Training' : 'Arcade'),
                Text(
                  _rules.summaryLine,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
            backgroundColor: const Color(0xFF0F5530),
            foregroundColor: Colors.white,
          ),
          body: BlackjackTable(mode: mode, rules: _rules),
        ),
      ),
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF06311A),
      appBar: AppBar(
        title: const Text('Blackjack Trainer'),
        backgroundColor: const Color(0xFF0F5530),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Sign out',
            onPressed: () => AuthService().signOut(),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            widget.user.isAnonymous
                ? 'Welcome, Guest'
                : 'Welcome${widget.user.email != null ? ', ${widget.user.email}' : ''}',
            style: const TextStyle(color: Colors.white, fontSize: 18),
          ),
          if (_bankroll != null) ...[
            const SizedBox(height: 4),
            Text(
              'Bankroll: ${_bankroll!.toStringAsFixed(_bankroll! == _bankroll!.roundToDouble() ? 0 : 1)} units',
              style: const TextStyle(color: Colors.white70),
            ),
          ],
          const SizedBox(height: 4),
          Text(
            _rules.summaryLine,
            style: const TextStyle(color: Color(0xFFE8C872), fontSize: 13),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: const TextStyle(color: Colors.redAccent)),
          ],
          const SizedBox(height: 24),
          _ModeCard(
            title: 'Training',
            subtitle:
                'Hints, strategy sheet, and live Hi-Lo count while you learn.',
            icon: Icons.school_outlined,
            onTap: () => _openMode(PlayMode.training),
          ),
          const SizedBox(height: 12),
          _ModeCard(
            title: 'Arcade',
            subtitle:
                'Play a full shoe with no aids. Your Hit/Stand/Double/Split '
                'accuracy is scored at the end.',
            icon: Icons.sports_esports_outlined,
            onTap: () => _openMode(PlayMode.arcade),
          ),
          const SizedBox(height: 12),
          _ModeCard(
            title: 'House Rules',
            subtitle:
                'Decks, soft 17, payout, DAS, surrender, and more. Hints and '
                'grading follow your selection.',
            icon: Icons.tune,
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => HouseRulesScreen(uid: widget.user.uid),
                ),
              );
              await _load();
            },
          ),
          const SizedBox(height: 12),
          _ModeCard(
            title: 'Stats / History',
            subtitle: 'Training totals and past arcade shoe results.',
            icon: Icons.bar_chart_outlined,
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => StatsScreen(uid: widget.user.uid),
                ),
              );
              await _load();
            },
          ),
        ],
      ),
    );
  }
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: const Color(0xFF0F5530),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        leading: Icon(icon, color: const Color(0xFFE8C872), size: 36),
        title: Text(
          title,
          style: const TextStyle(
            color: Color(0xFFE8C872),
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(subtitle, style: const TextStyle(color: Colors.white70)),
        ),
        trailing: const Icon(Icons.chevron_right, color: Colors.white54),
        onTap: onTap,
      ),
    );
  }
}
