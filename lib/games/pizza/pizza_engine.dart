import 'dart:math';

import '../../core/phrase.dart';

class PizzaRound {
  const PizzaRound(this.phrase, this.options);
  final Phrase phrase;
  final List<String> options;
}

/// Regole del gioco, senza grafica.
class PizzaEngine {
  PizzaEngine(
      {required List<Phrase> phrases, required this.level, Random? random})
      : assert(phrases.isNotEmpty),
        _phrases = phrases,
        _random = random ?? Random();

  static const startingLives = 3;

  final Level level;
  final List<Phrase> _phrases;
  final Random _random;
  final List<Phrase> _deck = [];

  int score = 0;
  int streak = 0;
  int bestStreak = 0;
  int lives = startingLives;
  final List<Phrase> mistakes = [];
  late PizzaRound round;

  bool get isOver => lives == 0;

  /// x1, poi un punto in piu' ogni 3 risposte giuste di fila, fino a x4.
  int get multiplier => min(4, 1 + streak ~/ 3);

  /// 3 secondi; nel livello tosto scende fino a 2 con la serie.
  Duration get timeLimit => Duration(
        milliseconds: level == Level.easy ? 3000 : 3000 - 100 * min(10, streak),
      );

  PizzaRound next() {
    if (_deck.isEmpty) _deck.addAll([..._phrases]..shuffle(_random));
    final phrase = _deck.removeLast();
    final wrong = phrase.wrong[_random.nextInt(phrase.wrong.length)];
    round = PizzaRound(phrase, [phrase.answer, wrong]..shuffle(_random));
    return round;
  }

  /// [choice] e' null se il tempo e' scaduto.
  bool answer(String? choice) {
    if (choice == round.phrase.answer) {
      score += 10 * multiplier;
      streak++;
      bestStreak = max(bestStreak, streak);
      return true;
    }
    streak = 0;
    lives--;
    if (!mistakes.contains(round.phrase)) mistakes.add(round.phrase);
    return false;
  }
}
