import 'dart:math';

import '../../core/phrase.dart';

/// Una parola che cade. [y] va da 0 (in cima) a 1 (a terra).
class Drop {
  Drop({required this.id, required this.word, required this.column});

  final int id;
  final String word;
  final int column;
  double y = 0;

  /// Altezza da cui la parola e' diventata quella da prendere.
  double? neededFrom;
}

enum Catch { right, wrong, phraseDone }

/// Regole della pioggia di parole, senza grafica.
class FallingEngine {
  FallingEngine(
      {required List<Phrase> phrases, required this.level, Random? random})
      : assert(phrases.isNotEmpty),
        _phrases = phrases,
        _random = random ?? Random();

  static const columnCount = 3;
  static const startingLives = 3;
  static const wordPoints = 5;
  static const phrasePoints = 10;

  /// Spazio libero in cima a una colonna prima di farci cadere altro.
  static const _minGap = 0.2;

  final Level level;
  final List<Phrase> _phrases;
  final Random _random;
  final List<Phrase> _deck = [];

  int score = 0;
  int streak = 0;
  int bestStreak = 0;
  int phrasesDone = 0;
  int lives = startingLives;
  final List<Phrase> mistakes = [];

  late Phrase phrase;
  List<String> words = const [];
  List<String> _intruders = const [];
  int taken = 0;
  final List<Drop> drops = [];

  int _nextId = 0;
  double _untilSpawn = 0;
  int _othersInARow = 0;

  bool get isOver => lives == 0;
  bool get phraseComplete => taken == words.length;
  int get multiplier => min(4, 1 + streak ~/ 6);
  String get needed => words[taken];

  /// Secondi per arrivare a terra: sempre meno, fino a un limite.
  double get fallSeconds {
    final (start, fastest) = level == Level.easy ? (7.0, 4.5) : (5.5, 3.5);
    return max(fastest, start - 0.15 * phrasesDone);
  }

  double get _spawnSeconds => fallSeconds / 6;

  /// Le parole da comporre, senza la punteggiatura attorno.
  static List<String> split(String sentence) => sentence
      .split(' ')
      .map((w) => w.replaceAll(RegExp(r'^[.,!?;:"]+|[.,!?;:"]+$'), ''))
      .where((w) => w.isNotEmpty)
      .toList();

  static bool _same(String a, String b) => a.toLowerCase() == b.toLowerCase();

  void next() {
    if (_deck.isEmpty) _deck.addAll([..._phrases]..shuffle(_random));
    phrase = _deck.removeLast();
    words = split(phrase.full);
    _intruders = phrase.wrong
        .where((w) => !w.contains(' ') && !words.any((x) => _same(x, w)))
        .toList();
    taken = 0;
    drops.clear();
    _untilSpawn = 0;
    _othersInARow = 0;
  }

  /// Fa cadere le parole per [seconds]. Restituisce true se quella da
  /// prendere e' finita a terra, e quindi si perde una vita.
  bool advance(double seconds) {
    if (isOver || phraseComplete) return false;
    for (final d in drops) {
      d.y += seconds / fallSeconds;
    }
    // Se e' diventata quella giusta quando era gia' in basso non vale:
    // non c'era il tempo di prenderla.
    final lost = drops.any((d) => d.y >= 1 && (d.neededFrom ?? 1) <= 0.5);
    drops.removeWhere((d) => d.y >= 1);
    if (lost) _mistake();

    _untilSpawn -= seconds;
    if (_untilSpawn <= 0 && !isOver) _spawn();
    return lost;
  }

  Catch tap(Drop drop) {
    if (!drops.remove(drop)) return Catch.wrong;
    if (!_same(drop.word, needed)) {
      _mistake();
      return Catch.wrong;
    }
    score += wordPoints * multiplier;
    streak++;
    bestStreak = max(bestStreak, streak);
    taken++;
    if (phraseComplete) {
      score += phrasePoints;
      phrasesDone++;
      drops.clear();
      return Catch.phraseDone;
    }
    for (final d in drops) {
      d.neededFrom = _same(d.word, needed) ? d.y : null;
    }
    return Catch.right;
  }

  void _mistake() {
    lives--;
    streak = 0;
    if (!mistakes.contains(phrase)) mistakes.add(phrase);
  }

  void _spawn() {
    final columns = [
      for (var c = 0; c < columnCount; c++)
        if (drops.every((d) => d.column != c || d.y >= _minGap)) c,
    ];
    if (columns.isEmpty) return;

    // Quelle che mancano e non stanno gia' cadendo, piu' gli intrusi.
    final others = words.sublist(taken + 1);
    final intruders = [..._intruders];
    var neededFalling = false;
    for (final d in drops) {
      if (!neededFalling && _same(d.word, needed)) {
        neededFalling = true;
        continue;
      }
      final i = others.indexWhere((w) => _same(w, d.word));
      if (i >= 0) others.removeAt(i);
      intruders.remove(d.word);
    }
    // Un intruso alla volta nel facile, due nel tosto.
    final intrudersFalling = _intruders.length - intruders.length;
    if (intrudersFalling < (level == Level.easy ? 1 : 2)) {
      others.addAll(intruders);
    }

    // Quella giusta non si fa mai aspettare piu' di due parole.
    final String word;
    if (!neededFalling &&
        (others.isEmpty || _othersInARow >= 2 || _random.nextInt(5) < 2)) {
      word = needed;
      _othersInARow = 0;
    } else {
      if (others.isEmpty) return;
      word = others[_random.nextInt(others.length)];
      if (!neededFalling) _othersInARow++;
    }
    final drop = Drop(
      id: _nextId++,
      word: word,
      column: columns[_random.nextInt(columns.length)],
    );
    if (_same(word, needed)) drop.neededFrom = 0;
    drops.add(drop);
    _untilSpawn = _spawnSeconds;
  }
}
