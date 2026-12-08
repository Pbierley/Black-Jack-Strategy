import 'package:blackjack/models/decision_record.dart';
import 'package:flutter/material.dart';

class ArcadeResultsScreen extends StatelessWidget {
  const ArcadeResultsScreen({
    super.key,
    required this.decisions,
    required this.handsPlayed,
    required this.endingBankroll,
  });

  final List<DecisionRecord> decisions;
  final int handsPlayed;
  final double endingBankroll;

  @override
  Widget build(BuildContext context) {
    final correct = decisions.where((d) => d.isCorrect).length;
    final total = decisions.length;
    final accuracy = total == 0 ? 0.0 : correct / total;

    final byAction = <String, List<int>>{};
    for (final d in decisions) {
      final bucket = byAction.putIfAbsent(d.playerAction, () => [0, 0]);
      bucket[1]++;
      if (d.isCorrect) bucket[0]++;
    }

    return Scaffold(
      backgroundColor: const Color(0xFF06311A),
      appBar: AppBar(
        title: const Text('Shoe complete'),
        backgroundColor: const Color(0xFF0F5530),
        foregroundColor: Colors.white,
        automaticallyImplyLeading: false,
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            '${(accuracy * 100).toStringAsFixed(1)}%',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFFE8C872),
              fontSize: 48,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            '$correct / $total decisions correct '
            '(${total == 0 ? '0.0' : ((correct / total) * 100).toStringAsFixed(1)}%)',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, fontSize: 18),
          ),
          const SizedBox(height: 8),
          Text(
            'Hands played: $handsPlayed · Ending bankroll: '
            '${endingBankroll == endingBankroll.roundToDouble() ? endingBankroll.round() : endingBankroll.toStringAsFixed(1)}',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70),
          ),
          const SizedBox(height: 4),
          Text(
            'Off-book decisions: ${decisions.where((d) => !d.isCorrect).length} / $total',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70),
          ),
          const SizedBox(height: 24),
          const Text(
            'By action',
            style: TextStyle(
              color: Color(0xFFE8C872),
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          if (byAction.isEmpty)
            const Text('No decisions recorded.',
                style: TextStyle(color: Colors.white70))
          else
            ...byAction.entries.map((e) {
              final label = switch (e.key) {
                'H' => 'Hit',
                'S' => 'Stand',
                'D' => 'Double',
                'SPLIT' => 'Split',
                'INS' => 'Take insurance',
                'NO_INS' => 'Decline insurance',
                _ => e.key,
              };
              return ListTile(
                dense: true,
                title: Text(label, style: const TextStyle(color: Colors.white)),
                trailing: Text(
                  '${e.value[0]} / ${e.value[1]}',
                  style: const TextStyle(color: Colors.white70),
                ),
              );
            }),
          const SizedBox(height: 16),
          const Text(
            'Decision log',
            style: TextStyle(
              color: Color(0xFFE8C872),
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          ...decisions.asMap().entries.map((e) {
            final i = e.key + 1;
            final d = e.value;
            return ListTile(
              dense: true,
              leading: Icon(
                d.isCorrect ? Icons.check_circle : Icons.cancel,
                color: d.isCorrect ? Colors.lightGreenAccent : Colors.redAccent,
              ),
              title: Text(
                '#$i  ${d.handKey} vs ${d.dealerUpcard}',
                style: const TextStyle(color: Colors.white),
              ),
              subtitle: Text(
                'You: ${d.playerAction} · Correct: ${d.correctAction}',
                style: const TextStyle(color: Colors.white70),
              ),
            );
          }),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
            child: const Text('Back to home'),
          ),
        ],
      ),
    );
  }
}
