import 'package:flutter/material.dart';

import '../../core/reward_bank.dart';
import '../../core/speech_service.dart';

const gameGreen = Color(0xFF1B8A4B);
const gameRed = Color(0xFFC62828);
const gameInk = Color(0xFF1D1B3A);

/// Vite, moltiplicatore e punti in cima allo schermo.
class GameHud extends StatelessWidget {
  const GameHud({
    super.key,
    required this.lives,
    required this.maxLives,
    required this.multiplier,
    required this.score,
  });

  final int lives;
  final int maxLives;
  final int multiplier;
  final int score;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Semantics(
          label: 'Lives: $lives',
          excludeSemantics: true,
          child: Text('❤️' * lives + '🖤' * (maxLives - lives),
              style: const TextStyle(fontSize: 22)),
        ),
        const Spacer(),
        if (multiplier > 1)
          Text('🔥 x$multiplier   ', style: const TextStyle(fontSize: 20)),
        Text('$score',
            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
      ],
    );
  }
}

/// Una cosa sbagliata in partita, da riascoltare alla fine.
class ReviewItem {
  const ReviewItem(this.english, this.italian);
  final String english;
  final String italian;
}

/// Punti messi da parte con la partita e minuti raggiunti.
class RewardSummary extends StatelessWidget {
  const RewardSummary({super.key, required this.rewards});
  final RewardBank rewards;

  @override
  Widget build(BuildContext context) {
    return Text(
      '+${rewards.lastEarned} points  →  ⏱️ ${rewards.minutes} min'
      '${rewards.limitReached ? '\nThat is all for today!' : ''}',
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
    );
  }
}

/// Schermata di fine partita, uguale per tutti i giochi.
class GameResults extends StatelessWidget {
  const GameResults({
    super.key,
    required this.score,
    required this.best,
    this.bestStreak,
    this.title = 'Game over',
    required this.newRecord,
    required this.rewards,
    required this.review,
    required this.speech,
    required this.onReplay,
  });

  final int score;
  final int best;

  /// Null nei giochi senza serie.
  final int? bestStreak;
  final String title;
  final bool newRecord;
  final RewardBank rewards;
  final List<ReviewItem> review;
  final SpeechService speech;
  final VoidCallback onReplay;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(newRecord ? '$title\nNew record! 🏆' : title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
        Text('$score',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 72, fontWeight: FontWeight.w900)),
        Text(
            bestStreak == null
                ? 'Best: $best'
                : 'Best streak: $bestStreak   ·   Best: $best',
            textAlign: TextAlign.center),
        const SizedBox(height: 16),
        RewardSummary(rewards: rewards),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: onReplay,
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(60)),
          child: const Text('Play again', style: TextStyle(fontSize: 20)),
        ),
        const SizedBox(height: 24),
        if (review.isNotEmpty)
          const Text('Words to review',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        for (final item in review)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(item.english),
            subtitle: Text(item.italian),
            trailing: speech.isAvailable
                ? IconButton(
                    tooltip: 'Listen',
                    icon: const Icon(Icons.volume_up),
                    onPressed: () => speech.say(item.english),
                  )
                : null,
          ),
      ],
    );
  }
}
