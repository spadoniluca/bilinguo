import 'package:hive_flutter/hive_flutter.dart';

import 'content_repository.dart';
import 'phrase.dart';
import 'reward_bank.dart';
import 'speech_service.dart';

class ScoreStore {
  ScoreStore(this._box);
  final Box<int> _box;

  int best(String gameId, Level level) =>
      _box.get('${gameId}_${level.name}') ?? 0;

  /// Restituisce true se e' un nuovo record.
  bool submit(String gameId, Level level, int score) {
    if (score <= best(gameId, level)) return false;
    _box.put('${gameId}_${level.name}', score);
    return true;
  }
}

/// Tutto quello che un gioco puo' usare.
class Services {
  const Services({
    required this.content,
    required this.speech,
    required this.scores,
    required this.rewards,
  });

  final ContentRepository content;
  final SpeechService speech;
  final ScoreStore scores;
  final RewardBank rewards;

  /// Da chiamare a fine partita: mette da parte i punti e dice se e' un record.
  bool finish(String gameId, Level level, int score) {
    rewards.add(score);
    return scores.submit(gameId, level, score);
  }
}
