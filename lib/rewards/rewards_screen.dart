import 'dart:async';

import 'package:flutter/material.dart';

import '../core/reward_bank.dart';
import '../games/shared/game_widgets.dart';

/// Quanti minuti ci sono, come usarli e quando sono stati usati.
class RewardsScreen extends StatefulWidget {
  const RewardsScreen({super.key, required this.bank});
  final RewardBank bank;

  @override
  State<RewardsScreen> createState() => _RewardsScreenState();
}

class _RewardsScreenState extends State<RewardsScreen> {
  static const _choices = [5, 10, 15, 30, 60];
  late final Timer _refresh;

  @override
  void initState() {
    super.initState();
    _refresh =
        Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _refresh.cancel();
    super.dispose();
  }

  Future<void> _use(int minutes) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Use $minutes minutes?'),
        content: const Text('The time starts now. Ask a parent first!'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Not now')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Start')),
        ],
      ),
    );
    if (ok == true && mounted) setState(() => widget.bank.use(minutes));
  }

  static String _two(int n) => n.toString().padLeft(2, '0');

  static String _date(DateTime t) =>
      '${_two(t.day)}/${_two(t.month)}/${t.year}  ${_two(t.hour)}:${_two(t.minute)}';

  @override
  Widget build(BuildContext context) {
    final bank = widget.bank;
    final left = bank.timeLeft;
    final history = bank.history;
    return Scaffold(
      appBar: AppBar(title: const Text('My minutes')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text('⏱️ ${bank.minutes} min',
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 56, fontWeight: FontWeight.w900)),
            Text(
              '${bank.points} points  ·  '
              '${bank.pointsToNextMinute} more for the next minute',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              '${bank.rules.pointsPerMinute} points = 1 minute  ·  '
              'up to ${bank.rules.maxMinutesPerDay} minutes a day',
              textAlign: TextAlign.center,
            ),
            if (left > Duration.zero) ...[
              const SizedBox(height: 20),
              Card(
                color: const Color(0xFF8BE0AE),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Time left: ${left.inMinutes}:${_two(left.inSeconds % 60)}\n'
                    'until ${_two(history.first.end.hour)}:'
                    '${_two(history.first.end.minute)}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: gameInk),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 24),
            const Text('Use your minutes',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final n in _choices)
                  FilledButton(
                    onPressed: n <= bank.minutes ? () => _use(n) : null,
                    child: Text('$n min', style: const TextStyle(fontSize: 18)),
                  ),
              ],
            ),
            if (history.isNotEmpty) ...[
              const SizedBox(height: 24),
              const Text('History',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              for (final use in history.take(30))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(_date(use.start)),
                  trailing: Text('${use.minutes} min',
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w800)),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
