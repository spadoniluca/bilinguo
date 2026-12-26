import 'dart:math';

import '../../core/phrase.dart';

/// Un tratto di strada: due monete e poi il cancello con tre parole.
class RunnerSegment {
  const RunnerSegment(
      {required this.word, required this.lanes, required this.coinLanes});

  final Word word;
  final List<String> lanes;
  final List<int> coinLanes;
}

/// Regole della corsa, senza grafica.
class RunnerEngine {
  RunnerEngine({required List<Word> words, required this.level, Random? random})
      : assert(words.isNotEmpty),
        _words = words,
        _random = random ?? Random();

  static const laneCount = 3;
  static const startingLives = 3;
  static const coinPoints = 2;

  final Level level;
  final List<Word> _words;
  final Random _random;
  final List<Word> _deck = [];

  int lane = 1;
  int score = 0;
  int streak = 0;
  int bestStreak = 0;
  int gatesPassed = 0;
  int lives = startingLives;
  final List<Word> mistakes = [];
  late RunnerSegment segment;

  bool get isOver => lives == 0;
  int get multiplier => min(4, 1 + streak ~/ 3);

  /// Si corre sempre piu' forte, fino a un limite.
  Duration get segmentTime {
    final (start, fastest) =
        level == Level.easy ? (4500, 2800) : (3800, 2200);
    return Duration(milliseconds: max(fastest, start - 80 * gatesPassed));
  }

  RunnerSegment next() {
    if (_deck.isEmpty) _deck.addAll([..._words]..shuffle(_random));
    final word = _deck.removeLast();
    segment = RunnerSegment(
      word: word,
      lanes: [word.english, ..._wrongFor(word)]..shuffle(_random),
      coinLanes: [for (var i = 0; i < 2; i++) _random.nextInt(laneCount)],
    );
    return segment;
  }

  /// Parole sbagliate scritte nel JSON, o altre dello stesso argomento.
  List<String> _wrongFor(Word word) {
    if (word.wrong.length >= 2) return word.wrong.take(2).toList();
    final others = _words
        .where((w) => w.topic == word.topic && w.english != word.english)
        .map((w) => w.english)
        .toSet()
        .toList()
      ..shuffle(_random);
    return others.take(2).toList();
  }

  void moveTo(int newLane) => lane = newLane.clamp(0, laneCount - 1).toInt();

  /// True se la moneta [index] e' stata presa.
  bool passCoin(int index) {
    if (segment.coinLanes[index] != lane) return false;
    score += coinPoints;
    return true;
  }

  bool passGate() {
    gatesPassed++;
    if (segment.lanes[lane] == segment.word.english) {
      score += 10 * multiplier;
      streak++;
      bestStreak = max(bestStreak, streak);
      return true;
    }
    streak = 0;
    lives--;
    if (!mistakes.contains(segment.word)) mistakes.add(segment.word);
    return false;
  }
}
