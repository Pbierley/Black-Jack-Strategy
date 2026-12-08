import 'package:blackjack/models/house_rules.dart';
import 'package:blackjack/services/user_repository.dart';
import 'package:flutter/material.dart';

class HouseRulesScreen extends StatefulWidget {
  const HouseRulesScreen({super.key, required this.uid});

  final String uid;

  @override
  State<HouseRulesScreen> createState() => _HouseRulesScreenState();
}

class _HouseRulesScreenState extends State<HouseRulesScreen> {
  final _users = UserRepository();
  HouseRules _rules = HouseRules.defaults;
  HouseRules _saved = HouseRules.defaults;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  bool get _dirty => _rules != _saved;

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
      final rules = await _users.getHouseRules(widget.uid);
      if (!mounted) return;
      setState(() {
        _rules = rules;
        _saved = rules;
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

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await _users.saveHouseRules(widget.uid, _rules);
      if (!mounted) return;
      setState(() {
        _saved = _rules;
        _saving = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('House rules saved')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _saving = false;
      });
    }
  }

  void _reset() {
    setState(() => _rules = HouseRules.defaults);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF06311A),
      appBar: AppBar(
        title: const Text('House Rules'),
        backgroundColor: const Color(0xFF0F5530),
        foregroundColor: Colors.white,
        actions: [
          TextButton(
            onPressed: _loading || _saving ? null : _reset,
            child: const Text('Reset', style: TextStyle(color: Colors.white70)),
          ),
          TextButton(
            onPressed: !_dirty || _loading || _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(
                    'Save',
                    style: TextStyle(
                      color: _dirty ? const Color(0xFFE8C872) : Colors.white38,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      _error!,
                      style: const TextStyle(color: Colors.redAccent),
                    ),
                  ),
                Text(
                  _rules.summaryLine,
                  style: const TextStyle(
                    color: Color(0xFFE8C872),
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Hints and Arcade grading follow these rules. '
                  'Changing decks reshuffles on the next deal.',
                  style: TextStyle(color: Colors.white54, fontSize: 13),
                ),
                const SizedBox(height: 20),
                _dropdown<int>(
                  label: 'Number of decks',
                  help: 'Fewer decks slightly favor the player.',
                  value: _rules.numDecks,
                  items: HouseRules.allowedDeckCounts,
                  itemLabel: (d) => '$d',
                  onChanged: (v) =>
                      setState(() => _rules = _rules.copyWith(numDecks: v)),
                ),
                _dropdown<Soft17Rule>(
                  label: 'Dealer soft 17',
                  help: 'H17 raises house edge ~0.22%.',
                  value: _rules.soft17,
                  items: Soft17Rule.values,
                  itemLabel: (v) =>
                      v == Soft17Rule.stand ? 'Stand (S17)' : 'Hit (H17)',
                  onChanged: (v) =>
                      setState(() => _rules = _rules.copyWith(soft17: v)),
                ),
                _dropdown<BlackjackPayout>(
                  label: 'Blackjack pays',
                  help: '6:5 costs the player ~1.36% versus 3:2.',
                  value: _rules.blackjackPayout,
                  items: BlackjackPayout.values,
                  itemLabel: (v) => v == BlackjackPayout.threeToTwo
                      ? '3 to 2'
                      : '6 to 5',
                  onChanged: (v) => setState(
                    () => _rules = _rules.copyWith(blackjackPayout: v),
                  ),
                ),
                _switch(
                  label: 'Double after split (DAS)',
                  help: 'Turning DAS off costs ~0.14%.',
                  value: _rules.doubleAfterSplit,
                  onChanged: (v) => setState(
                    () => _rules = _rules.copyWith(doubleAfterSplit: v),
                  ),
                ),
                _dropdown<DoubleRestriction>(
                  label: 'Double allowed on',
                  help: 'Restricting doubles hurts the player.',
                  value: _rules.doubleOn,
                  items: DoubleRestriction.values,
                  itemLabel: (v) => switch (v) {
                    DoubleRestriction.anyTwo => 'Any first two cards',
                    DoubleRestriction.nineToEleven => '9–11 only',
                    DoubleRestriction.tenEleven => '10–11 only',
                  },
                  onChanged: (v) =>
                      setState(() => _rules = _rules.copyWith(doubleOn: v)),
                ),
                _dropdown<int>(
                  label: 'Resplit to',
                  help: 'Maximum hands after splitting pairs.',
                  value: _rules.maxHandsFromSplits,
                  items: HouseRules.allowedSplitCounts,
                  itemLabel: (v) => '$v hands',
                  onChanged: (v) => setState(
                    () => _rules = _rules.copyWith(maxHandsFromSplits: v),
                  ),
                ),
                _switch(
                  label: 'Resplit aces (RSA)',
                  help: 'RSA is worth about +0.08% to the player.',
                  value: _rules.resplitAces,
                  onChanged: (v) => setState(
                    () => _rules = _rules.copyWith(resplitAces: v),
                  ),
                ),
                _switch(
                  label: 'Hit split aces',
                  help: 'Most casinos deal one card only to split aces.',
                  value: _rules.hitSplitAces,
                  onChanged: (v) => setState(
                    () => _rules = _rules.copyWith(hitSplitAces: v),
                  ),
                ),
                _switch(
                  label: 'Late surrender',
                  help: 'Worth about +0.07%. Forfeit half the bet after the dealer peeks.',
                  value: _rules.lateSurrender,
                  onChanged: (v) => setState(
                    () => _rules = _rules.copyWith(lateSurrender: v),
                  ),
                ),
                _dropdown<InsuranceBetSize>(
                  label: 'Insurance bet size',
                  help: 'Casinos use half the original wager; full is a teaching option.',
                  value: _rules.insuranceBetSize,
                  items: InsuranceBetSize.values,
                  itemLabel: (v) =>
                      v == InsuranceBetSize.half ? 'Half bet' : 'Full bet',
                  onChanged: (v) => setState(
                    () => _rules = _rules.copyWith(insuranceBetSize: v),
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
    );
  }

  Widget _dropdown<T>({
    required String label,
    required String help,
    required T value,
    required List<T> items,
    required String Function(T) itemLabel,
    required ValueChanged<T> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Colors.white, fontSize: 16)),
          const SizedBox(height: 4),
          Text(help, style: const TextStyle(color: Colors.white54, fontSize: 12)),
          const SizedBox(height: 8),
          DropdownButtonFormField<T>(
            key: ValueKey(value),
            initialValue: value,
            dropdownColor: const Color(0xFF0F5530),
            decoration: const InputDecoration(
              filled: true,
              fillColor: Color(0xFF0F5530),
              border: OutlineInputBorder(),
              contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
            style: const TextStyle(color: Colors.white),
            items: [
              for (final item in items)
                DropdownMenuItem(value: item, child: Text(itemLabel(item))),
            ],
            onChanged: (v) {
              if (v != null) onChanged(v);
            },
          ),
        ],
      ),
    );
  }

  Widget _switch({
    required String label,
    required String help,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label, style: const TextStyle(color: Colors.white)),
      subtitle: Text(help, style: const TextStyle(color: Colors.white54, fontSize: 12)),
      value: value,
      activeThumbColor: const Color(0xFFE8C872),
      onChanged: onChanged,
    );
  }
}
